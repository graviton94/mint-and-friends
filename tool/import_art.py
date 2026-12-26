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


def clear_water(src, clear, box):
    """외곽선 없이 흰 바탕에 그린 물보라: 흰색을 섞인 만큼 빼고 고르게 반투명한 물로 되살린다.
    box = 물보라가 있는 칸 [x0, y0, x1, y1]. 파란 테가 닫힌 물방울은 불투명하게, 노즐과 외곽선은 그대로 둔다."""
    import numpy as np
    from scipy import ndimage as nd
    x0, y0, x1, y1 = box
    c = np.asarray(src.convert("RGB").crop(box)).astype(float)
    out = np.asarray(clear.convert("RGBA")).copy()
    old = out[y0:y1, x0:x1].copy()
    tint = 1 - c.min(-1) / 253
    core = nd.binary_opening(nd.binary_fill_holes(tint > .3), iterations=3)
    drop = nd.binary_dilation(core, iterations=2)
    lab, n = nd.label(nd.binary_closing(np.pad(tint > .1, 12), nd.generate_binary_structure(2, 1), iterations=6)[12:-12, 12:-12])
    fan = lab == 1 + int(np.argmax(nd.sum(np.ones_like(lab), lab, range(1, n + 1))))
    veil = nd.gaussian_filter(nd.binary_erosion(fan, iterations=1).astype(float), 1.6) * .9
    edge = np.where(core, 1.0, np.where(drop, np.clip(tint / .35, 0, 1), 0))  # 물방울 테두리의 흰 점은 섞인 만큼 투명하게
    a = np.maximum(edge, veil)
    u = np.where(core, 0, np.where(edge > veil, 1 - edge, .1))[..., None]
    f = np.clip((c - u * 253) / np.maximum(1 - u, .2), 0, 255)
    part = np.dstack([f, a * 255]).round().astype("uint8")
    # 구리 노즐 · 짙은 외곽선
    lab, n = nd.label((c[..., 2] < 150) & (c[..., 2] < c[..., 0] + 25))
    solid = np.isin(lab, 1 + np.nonzero(nd.sum(np.ones_like(lab), lab, range(1, n + 1)) > 200)[0])
    low = np.cumsum(solid, 0) > 0  # 노즐 윗선부터 아래는 원래대로
    part[low] = old[low]
    out[y0:y1, x0:x1] = part
    return Image.fromarray(out, "RGBA")


def clear_fade(src, clear, spec):
    """끝이 흰 바탕으로 옅어지는 빛 꼬리: 끝선에서 멀어질수록 서서히 진해지게.
    spec = 꼬리 끝 둘레 칸 [x0, y0, x1, y1] + 끝선의 두 점 [ax, ay, bx, by] (빛은 끝선의 위쪽)."""
    import numpy as np
    x0, y0, x1, y1, ax, ay, bx, by = spec
    c = np.asarray(src.convert("RGB").crop((x0, y0, x1, y1))).astype(float)
    out = np.asarray(clear.convert("RGBA")).copy()
    yy, xx = np.mgrid[y0:y1, x0:x1]
    n = ((bx - ax) ** 2 + (by - ay) ** 2) ** .5
    d = ((xx - ax) * (by - ay) - (yy - ay) * (bx - ax)) / n
    light = (c[..., 0] > 225) & (c[..., 1] > 190) & (d > -6)  # 노란 빛만 (외곽선 · 지붕은 그대로)
    t = np.clip((d - 2) / 20, 0, 1)
    al = out[y0:y1, x0:x1, 3]
    al[light] = np.minimum(al, 255 * t * t * (3 - 2 * t))[light].astype("uint8")
    out[y0:y1, x0:x1, 3] = al
    return Image.fromarray(out, "RGBA")


def clear_wipe(src, clear, box):
    """가지 사이에 끼인 크림색 부스러기를 칸 안에서만 지운다 (잎 · 나무 · 외곽선은 그대로)."""
    import numpy as np
    from scipy import ndimage as nd
    x0, y0, x1, y1 = box
    c = np.asarray(src.convert("RGB").crop(box)).astype(int)
    out = np.asarray(clear.convert("RGBA")).copy()
    al = out[y0:y1, x0:x1, 3]
    pale = (c[..., 0] >= 190) & (c[..., 2] >= 95) & (c[..., 1] - c[..., 0] < 5)
    al[nd.binary_dilation(pale) & (c[..., 0] >= 120) & (c[..., 1] <= c[..., 0] + 5)] = 0
    al[~nd.binary_opening(np.pad(al > 0, 2, mode="edge"), np.ones((3, 3)))[2:-2, 2:-2]] = 0
    lab, n = nd.label(al > 0, np.ones((3, 3)))
    if n:
        size = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
        edge = set(np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
        for i, s in enumerate(size, 1):
            if s < 30 and i not in edge:
                al[lab == i] = 0
    out[y0:y1, x0:x1, 3] = al
    return Image.fromarray(out, "RGBA")


def clear_thin(src, clear, box):
    """외곽선 없는 가는 줄(하프 줄) 옆에 남은 흰 테: 줄 가운데 색을 기준으로 흰색이 섞인 만큼 투명하게."""
    import numpy as np
    from scipy import ndimage as nd
    x0, y0, x1, y1 = box
    c = np.asarray(src.convert("RGB").crop(box)).astype(float)
    out = np.asarray(clear.convert("RGBA")).copy()
    al = out[y0:y1, x0:x1, 3]
    d = nd.distance_transform_edt(al > 0)
    _, idx = nd.distance_transform_edt(d < 3, return_indices=True)
    f = c[idx[0], idx[1]]
    w = 253 - f
    t = np.clip(((253 - c) * w).sum(-1) / np.maximum((w * w).sum(-1), 1), 0, 1)
    edge = (al > 0) & (d < 3) & (t < .97)
    part = out[y0:y1, x0:x1]
    part[edge] = np.dstack([f, t * 255])[edge].round().astype("uint8")
    out[y0:y1, x0:x1] = part
    return Image.fromarray(out, "RGBA")


def clear_sand(src, clear, spec):
    """외곽선 없이 흰 바탕으로 이어지는 옅은 모래 · 눈 끝: 그 색이 섞인 만큼만 남겨 울퉁불퉁하지 않게.
    spec = 칸 [x0, y0, x1, y1] + 모래색 · 눈색 [r, g, b]."""
    import numpy as np
    from scipy import ndimage as nd
    x0, y0, x1, y1, *sand = spec
    c = np.asarray(src.convert("RGB").crop((x0, y0, x1, y1))).astype(float)
    out = np.asarray(clear.convert("RGBA")).copy()
    part = out[y0:y1, x0:x1]
    f = np.array(sand, float)
    w = 253 - f
    t = nd.gaussian_filter(np.clip(((253 - c) * w).sum(-1) / (w * w).sum(), 0, 1), .7)
    pale = c.min(-1) >= f.min() - 6  # 외곽선 · 풀 · 나무는 그대로
    # 외곽선에 닿은 흰 테는 defringe 가 맡는다
    pale &= ~nd.binary_dilation(c.min(-1) < 150, iterations=2)
    part[pale] = np.dstack([np.broadcast_to(f, c.shape), t * t * (3 - 2 * t) * 255])[pale].round().astype("uint8")
    out[y0:y1, x0:x1] = part
    return Image.fromarray(out, "RGBA")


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
    clear = remove_white_bg(img, holes=spec.get("holes", ()), crumbs=spec.get("crumbs", ()))
    for key, fix in (("water", clear_water), ("fade", clear_fade), ("thin", clear_thin), ("wipe", clear_wipe), ("sand", clear_sand)):
        for box in spec.get(key, ()):
            clear = fix(img, clear, box)
    if spec.get("frame"):
        return import_frames(clear, spec)
    if spec.get("same"):
        return import_same(clear, spec)
    if spec.get("ring"):
        return import_ring(clear, spec)
    cols, rows, size = spec["cols"], spec["rows"], spec["size"]
    cells = cells_by_blobs(clear, cols, rows)
    done = []
    for f, cell in zip(spec["files"], cells):
        if f is None:
            continue
        save(fit_square(cell, size, clean=False), f)
        done.append(f)
    return done


def import_same(clear, spec):
    """같은 자리에 번갈아 서는 그림(달마다 바뀌는 등불): 모두 같은 배율로, 받침 가운데와 바닥을 맞춘다."""
    import numpy as np
    size = spec["size"]
    cells = cells_by_blobs(clear, spec["cols"], spec["rows"])
    foot = []
    for c in cells:
        a = np.asarray(c)[..., 3] > 8
        xs = np.nonzero(a[-max(1, c.height // 12):].any(0))[0]
        foot.append((xs.min() + xs.max() + 1) / 2)
    pad = int(size * .06)
    half = max(max(f, c.width - f) for f, c in zip(foot, cells))
    k = min((size - 2 * pad) / max(c.height for c in cells), (size / 2 - pad / 2) / half)
    for f, c, fx in zip(spec["files"], cells, foot):
        im = c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS)
        o = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        o.paste(im, (round(size / 2 - fx * k), size - pad - im.height), im)
        save(o, f)
    return list(spec["files"])


def import_ring(clear, spec):
    """장식 발밑을 감싸는 고리: 가운데 빈 타원에 맞춰 모두 같은 크기로 놓고, 뒤쪽 반과 앞쪽 반으로 가른다.
    두 장은 크기가 같아 그대로 겹치면 원래 고리가 된다. 이음매가 뜨지 않게 뒤쪽을 2px 더 남긴다."""
    import numpy as np
    from scipy import ndimage as nd
    from defringe import defringe  # 가른 뒤에 하면 자른 선까지 흰 테로 본다
    w, h = spec["size"]
    cells = cells_by_blobs(clear, 1, spec["rows"])
    done = []
    for f, c in zip(spec["files"], cells):
        a = np.asarray(c)[..., 3] > 8
        hole = nd.binary_fill_holes(nd.binary_closing(a, iterations=3)) & ~a
        lab, n = nd.label(hole)
        ys, xs = np.nonzero(lab == 1 + int(np.argmax(nd.sum(hole, lab, range(1, n + 1)))))
        cx, cy = (xs.min() + xs.max() + 1) / 2, (ys.min() + ys.max() + 1) / 2
        k = w * spec["hole"] / (xs.max() - xs.min() + 1)
        im = c.resize((round(c.width * k), round(c.height * k)), Image.LANCZOS)
        o = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        o.paste(im, (round(w / 2 - cx * k), round(h * spec["mid"] - cy * k)), im)
        o = defringe(o)
        cut = round(h * spec["mid"])
        for side, box in (("back", (0, 0, w, cut + 2)), ("front", (0, cut, w, h))):
            half = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            half.paste(o.crop(box), box[:2])
            save(half, f.replace("{back,front}", side))
            done.append(f.replace("{back,front}", side))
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
