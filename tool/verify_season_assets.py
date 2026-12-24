"""Offline validation for the exact Mint & Friends season-release inputs."""
import argparse
from datetime import datetime, timedelta, timezone
from pathlib import Path
import struct

SEASONS = ('spring', 'summer', 'autumn', 'winter')
LOCALES = {
    'ko': ('ko-KR',),
    'en': ('en-US', 'en-GB'),
    'ja': ('ja-JP',),
    'es': ('es-419', 'es-ES', 'es-US'),
    'id': ('id',),
    'vi': ('vi',),
    'de': ('de-DE',),
    'tr': ('tr-TR',),
}
REQUIRED_LOCALES = frozenset(code for variants in LOCALES.values() for code in variants) - {'en-GB'}  # 이 언어들이 스토어에 없으면 아무것도 올리지 않고 멈춘다 (de · tr 은 12-25 에 추가)
PNG_SIGNATURE = b'\x89PNG\r\n\x1a\n'
SOF = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF}


def jpeg_size(data):
    if not data.startswith(b'\xff\xd8') or not data.endswith(b'\xff\xd9'):
        raise ValueError('not a complete JPEG')
    at = 2
    while at + 4 < len(data) and data[at] == 255:
        while at < len(data) and data[at] == 255:
            at += 1
        marker = data[at]
        at += 1
        if marker == 0xDA:
            break
        count = int.from_bytes(data[at:at+2], 'big')
        if count < 2 or at + count > len(data):
            raise ValueError('invalid JPEG segment')
        if marker in SOF:
            if count < 8 or data[at+2] != 8 or data[at+7] != 3:
                raise ValueError('expect 8-bit, 3-channel JPEG')
            h, w = struct.unpack('>HH', data[at+3:at+7])
            return w, h
        at += count
    raise ValueError('missing JPEG size')


def verify_file(path, size, max_bytes):
    try:
        data = path.read_bytes()
        if not data or len(data) > max_bytes:
            raise ValueError(f'file size must be between 1 and {max_bytes} bytes')
        if path.suffix == '.jpg':
            actual = jpeg_size(data)
        elif path.suffix == '.png':
            if not data.startswith(PNG_SIGNATURE) or data[12:16] != b'IHDR' or len(data) < 33:
                raise ValueError('not a valid PNG header')
            actual = struct.unpack('>II', data[16:24])
            if data[24] != 8 or data[25] not in (2, 6):
                raise ValueError('expect RGB or RGBA PNG')
        else:
            raise ValueError('unknown asset format')
        if actual != size:
            raise ValueError(f'expected {size}, got {actual}')
    except (OSError, ValueError) as exc:
        raise ValueError(f'{path}: {exc}') from exc


EVENT_LEAD = timedelta(days=2)  # 월말 이틀 전부터 다음 달 이벤트 그림을 쓴다


def event_month(now=None):
    """마지막 장(이달의 이벤트)에 쓸 달 'YYYY-MM' (한국 날짜 + 이틀)."""
    now = now or datetime.now(timezone.utc)
    return f'{now.astimezone(timezone(timedelta(hours=9))) + EVENT_LEAD:%Y-%m}'


def event_folder(root, month):
    """docs/store/event/<YYYY-MM>. 그 달 것이 없으면 바로 다음 달 것(미리 알리기), 그것도 없으면 None (D-382)."""
    y, m = map(int, month.split('-'))
    after = f'{y + m // 12}-{m % 12 + 1:02d}'
    for name in (month, after):
        folder = Path(root).parent / 'event' / name
        if folder.is_dir():
            return folder
    return None


def verify_season(season, root=Path('docs/store/season'), month=None):
    if season not in SEASONS:
        raise ValueError(f'unknown season {season!r}')
    base = Path(root) / season
    verify_file(base/'app_icon.png', (1024, 1024), 8_000_000)
    verify_file(base/'icon_512.png', (512, 512), 1_000_000)
    event = event_folder(root, month or event_month())
    if event is None:  # 지난 이벤트를 다시 걸지 않는다
        print('::warning::이달의 이벤트 그림이 없어 마지막 장을 빼고 7장만 씁니다 (docs/store/event/<YYYY-MM>)')
    bundle = {}
    for lang in LOCALES:
        feature = base/f'{lang}.png'
        verify_file(feature, (1024, 500), 15_000_000)
        shots = [base/f'shot_{lang}.jpg'] + [base/f'{lang}_{n}.jpg' for n in range(1, 7)]
        if event:
            shots.append(event/f'{lang}.jpg')
        for shot in shots:
            verify_file(shot, (1080, 1920), 8_000_000)
        bundle[lang] = {'featureGraphic': [feature], 'icon': [base/'icon_512.png'], 'phoneScreenshots': shots}
    return bundle


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('season', choices=(*SEASONS, 'all'))
    parser.add_argument('--root', type=Path, default=Path('docs/store/season'))
    args = parser.parse_args()
    try:
        for season in SEASONS if args.season == 'all' else (args.season,):
            bundle = verify_season(season, args.root)
            shot_count = sum(len(x['phoneScreenshots']) for x in bundle.values())
            event = event_folder(args.root, event_month())
            print(f'{season} (event {event.name if event else "none"}): {len(bundle)} locales, {shot_count} phone screenshots, {len(bundle)} feature graphics, 2 icon sources; pass')
        if args.season == 'all':  # 미리 만들어 둔 달도 모두 검사
            for folder in sorted((args.root.parent/'event').iterdir()):
                for lang in LOCALES:
                    verify_file(folder/f'{lang}.jpg', (1080, 1920), 8_000_000)
                print(f'event {folder.name}: {len(LOCALES)} locales; pass')
    except ValueError as exc:
        parser.exit(1, f'{exc}\n')


if __name__ == '__main__':
    main()
