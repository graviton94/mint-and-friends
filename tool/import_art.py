#!/usr/bin/env python3
"""받은 시트 이미지를 게임 파일로 가져온다.

  python3 tool/import_art.py <sheet_id>=<이미지경로> [...]
  예) python3 tool/import_art.py items_flower=~/Downloads/flower.png bg_yard=yard.png

시트 정의는 tool/art_sheets.json. 앱 아이콘은 Android 런처 아이콘(mipmap)과 스토어용 512px 도 만든다.
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from slice_sheet import cells_by_blobs, fit_square, remove_white_bg  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIPMAPS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}


def out(path):
    p = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def save(img, path):
    """앱에 들어가는 그림은 WebP(q90, 알파 보존), 그 밖(앱 아이콘 원본·mipmap·스토어)은 PNG."""
    p = out(path)
    if p.endswith(".webp"):
        rgba = img.mode in ("RGBA", "LA", "P")
        img.convert("RGBA" if rgba else "RGB").save(p, "WEBP", quality=90, method=6, alpha_quality=100)
    else:
        img.save(p, optimize=True)


def import_sheet(sid, src, spec):
    img = Image.open(src)
    if spec.get("bg"):
        w, h = spec.get("bgSize", (1536, 1024))
        rgb = img.convert("RGB")
        # 비율이 다르면 가운데를 잘라 맞춘다 (세로 타이틀 배경 1080x2340 등)
        k = max(w / rgb.width, h / rgb.height)
        rgb = rgb.resize((round(rgb.width * k), round(rgb.height * k)), Image.LANCZOS)
        l, t = (rgb.width - w) // 2, (rgb.height - h) // 2
        save(rgb.crop((l, t, l + w, t + h)), spec["files"][0])
        return [spec["files"][0]]
    if spec.get("cutout"):
        # 로고 · 전경처럼 비율을 지키는 투명 그림 한 장: 흰 바탕을 지우고 내용만큼 잘라 긴 변을 size 로
        clear = remove_white_bg(img) if spec.get("whiteBg", True) else img.convert("RGBA")
        box = clear.getbbox()
        if box:
            clear = clear.crop(box)
        k = spec["size"] / max(clear.size)
        save(clear.resize((round(clear.width * k), round(clear.height * k)), Image.LANCZOS), spec["files"][0])
        return [spec["files"][0]]
    if spec.get("icon"):
        sq = img.convert("RGB")
        s = min(sq.size)
        sq = sq.crop(((sq.width - s) // 2, (sq.height - s) // 2, (sq.width + s) // 2, (sq.height + s) // 2))
        sq.resize((1024, 1024), Image.LANCZOS).save(out(spec["files"][0]), optimize=True)
        sq.resize((512, 512), Image.LANCZOS).save(out("docs/store/icon_512.png"), optimize=True)
        for d, px in MIPMAPS.items():
            sq.resize((px, px), Image.LANCZOS).save(out(f"android/app/src/main/res/mipmap-{d}/ic_launcher.png"), optimize=True)
        return [spec["files"][0], "docs/store/icon_512.png", "mipmap-*/ic_launcher.png"]
    clear = remove_white_bg(img, holes=spec.get("holes", ()))
    if spec.get("frame"):
        return import_frames(clear, spec)
    cols, rows, size = spec["cols"], spec["rows"], spec["size"]
    cells = cells_by_blobs(clear, cols, rows)
    done = []
    for f, cell in zip(spec["files"], cells):
        if f is None:
            continue
        save(fit_square(cell, size, clean=False), f)
        done.append(f)
    return done


def import_frames(clear, spec):
    """프레임: 칸마다 내용물 경계로 딱 맞게 자르고 비율을 유지한 채 긴 변 384px 로 맞춘다.
    크기는 assets/art/frames/frames.json 에 기록 → 앱이 프레임마다 9-slice 경계를 계산한다."""
    from slice_sheet import drop_edge_fragments
    cols, rows = spec["cols"], spec["rows"]
    cw, ch = clear.width / cols, clear.height / rows
    manifest_path = out("assets/art/frames/frames.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    done = []
    for i, f in enumerate(spec["files"]):
        if f is None:  # 시트에 남아 있지만 더 이상 쓰지 않는 칸(옛 띠 등)
            continue
        r, c = divmod(i, cols)
        cell = drop_edge_fragments(clear.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch))))
        box = cell.getbbox()
        if box:
            cell = cell.crop(box)
        k = 384 / max(cell.size)
        cell = cell.resize((max(1, round(cell.width * k)), max(1, round(cell.height * k))), Image.LANCZOS)
        save(cell, f)
        manifest[os.path.splitext(os.path.basename(f))[0]] = [cell.width, cell.height]
        done.append(f)
    json.dump(manifest, open(manifest_path, "w"), indent=1, sort_keys=True)
    return done


def main():
    sheets = json.load(open(os.path.join(ROOT, "tool/art_sheets.json")))
    for arg in sys.argv[1:]:
        sid, src = arg.split("=", 1)
        files = import_sheet(sid, os.path.expanduser(src), sheets[sid])
        print(f"{sid}: {len(files)} files")


if __name__ == "__main__":
    main()
