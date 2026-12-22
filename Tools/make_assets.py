#!/usr/bin/env python3
"""Cuts the drawings in drawings/ into asset catalogs. Nothing is redrawn.

Each pixel keeps its brightness: it becomes white at that opacity, so over black
it is the same pixel. Paper (brightness 14 of 255 or less) becomes clear, and
empty margins are trimmed. Frames and stills keep their original resolution;
only Small/ (Dynamic Island, 32 pt) is scaled down, because iOS refuses
Live Activity images larger than the space they are shown in.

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
SMALL = 96  # 32 pt at 3x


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


def imageset(catalog, name, im):
    d = catalog / f"{name}.imageset"
    d.mkdir(parents=True)
    im.save(d / f"{name}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "scale": "3x", "filename": f"{name}.png"}], "info": INFO}))


def convert(state):
    still = light(Image.open(SRC / f"{state}-still.png"))
    l, t, r, b = box(still, 6)
    imageset(ROOT / "Widgets/Stills.xcassets", f"{state}-still", chalk(still[t:b, l:r]))

    gif = Image.open(SRC / f"{state}-loop.gif")
    frames = []
    for i in range(gif.n_frames):
        gif.seek(i)
        frames.append(light(gif))
    hold = gif.info["duration"]
    l, t, r, b = box(np.max(frames, axis=0), 2)
    for i, f in enumerate(frames):
        im = chalk(f[t:b, l:r])
        imageset(ROOT / "Shared/Frames.xcassets", f"{state}-{i}", im)
        k = SMALL / max(im.size)
        size = (max(1, round(im.width * k)), max(1, round(im.height * k)))
        a = im.getchannel("A").resize(size, Image.LANCZOS)
        imageset(ROOT / "Widgets/Small.xcassets", f"{state}-{i}-small",
                 Image.merge("LA", (Image.new("L", size, 255), a)))
    return state, len(frames), hold


if __name__ == "__main__":
    cats = [ROOT / p for p in ("Widgets/Stills.xcassets", "Widgets/Small.xcassets", "Shared/Frames.xcassets")]
    for c in cats:
        shutil.rmtree(c, ignore_errors=True)
        c.mkdir(parents=True)
        (c / "Contents.json").write_text(json.dumps({"info": INFO}))
    states = sorted(p.name[:-10] for p in SRC.glob("*-still.png"))
    with ProcessPoolExecutor(8) as pool:
        for row in pool.map(convert, states):
            print(*row)
