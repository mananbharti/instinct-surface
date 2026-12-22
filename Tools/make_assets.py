#!/usr/bin/env python3
"""Cuts the drawings in drawings/ into asset catalogs. Nothing is redrawn.

Each pixel keeps its brightness: it becomes white at that opacity, so over black
it is the same pixel. Paper (brightness 14 of 255 or less) becomes clear, and
empty margins are trimmed. Frames and stills keep their original resolution.
Where a drawing is shown small there is also a copy at that size, because iOS
refuses to draw a widget whose image is much larger than the widget: the Dynamic
Island (32 pt), the Live Activity card, the Lock Screen widgets and the two
smaller Home Screen sizes.

    python3 Tools/make_assets.py        needs Pillow and numpy
"""
import json, shutil
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "drawings"
PAPER = 14
INFO = {"author": "xcode", "version": 1}
# Longest side, in points.
STILLS = {"lock": 72, "mid": 160}
FRAMES = {"small": 32, "card": 104}


def light(im):
    a = np.asarray(im.convert("RGB")).max(axis=2)
    return np.where(a > PAPER, a, 0).astype(np.uint8)


def box(a, pad):
    ys, xs = np.where(a > 0)
    h, w = a.shape
    return (max(0, xs.min() - pad), max(0, ys.min() - pad),
            min(w, xs.max() + 1 + pad), min(h, ys.max() + 1 + pad))


def chalk(a):
    return Image.merge("LA", (Image.new("L", (a.shape[1], a.shape[0]), 255), Image.fromarray(a)))


def scaled(im, side):
    k = side / max(im.size)
    size = (max(1, round(im.width * k)), max(1, round(im.height * k)))
    return Image.merge("LA", (Image.new("L", size, 255), im.getchannel("A").resize(size, Image.LANCZOS)))


def imageset(catalog, name, im, points=None):
    """As it is, or at `points` on its longest side for 2x and 3x screens."""
    d = catalog / f"{name}.imageset"
    d.mkdir(parents=True)
    files = {"3x": im} if points is None else {f"{n}x": scaled(im, points * n) for n in (2, 3)}
    for scale, picture in files.items():
        picture.save(d / f"{name}@{scale}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "scale": s, "filename": f"{name}@{s}.png"} for s in files], "info": INFO}))


def convert(state):
    still = light(Image.open(SRC / f"{state}-still.png"))
    l, t, r, b = box(still, 6)
    still = chalk(still[t:b, l:r])
    imageset(ROOT / "Widgets/Stills.xcassets", f"{state}-still", still)
    for name, points in STILLS.items():
        imageset(ROOT / "Widgets/Small.xcassets", f"{state}-still-{name}", still, points)

    gif = Image.open(SRC / f"{state}-loop.gif")
    frames = []
    for i in range(gif.n_frames):
        gif.seek(i)
        frames.append(light(gif))
    hold = gif.info["duration"]
    l, t, r, b = box(np.max(frames, axis=0), 2)
    for i, f in enumerate(frames):
        im = chalk(f[t:b, l:r])
        imageset(ROOT / "App/Frames.xcassets", f"{state}-{i}", im)
        for name, points in FRAMES.items():
            imageset(ROOT / "Widgets/Small.xcassets", f"{state}-{i}-{name}", im, points)
    return state, len(frames), hold


if __name__ == "__main__":
    cats = [ROOT / p for p in ("Widgets/Stills.xcassets", "Widgets/Small.xcassets", "App/Frames.xcassets")]
    for c in cats:
        shutil.rmtree(c, ignore_errors=True)
        c.mkdir(parents=True)
        (c / "Contents.json").write_text(json.dumps({"info": INFO}))
    states = sorted(p.name[:-10] for p in SRC.glob("*-still.png"))
    with ProcessPoolExecutor(8) as pool:
        for row in pool.map(convert, states):
            print(*row)
