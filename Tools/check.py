#!/usr/bin/env python3
"""Checks that the catalogs are the drawings, and that the fonts keep time.

    python3 Tools/check.py              needs Pillow, numpy, uharfbuzz
"""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
import uharfbuzz as hb
from PIL import Image

from make_assets import FRAMES, PAPER, ROOT, SRC, STILLS


def over_black(catalog, name):
    im = Image.open(ROOT / catalog / f"{name}.imageset/{name}@3x.png").convert("LA")
    l, a = (np.asarray(c).astype(int) for c in im.split())
    assert (l == 255).all(), name
    return a


def same(original, cut, name):
    """Find the cut inside the original, then compare every pixel, margins included."""
    full = np.asarray(original.convert("RGB")).max(axis=2).astype(int)
    keyed = np.where(full > PAPER, full, 0)
    h, w = cut.shape
    row, col = keyed.max(1), keyed.max(0)
    for y in range(full.shape[0] - h + 1):
        if (keyed[y:y + h].max(1) >= cut.max(1)).all():
            for x in range(full.shape[1] - w + 1):
                if (keyed[y:y + h, x:x + w] == cut).all():
                    rest = keyed.copy(); rest[y:y + h, x:x + w] = 0
                    return np.abs(full - np.where(full > PAPER, full, 0)).max(), int(rest.max())
    raise AssertionError(f"{name} differs from the original")


def check_state(s):
    out = [same(Image.open(SRC / f"{s}-still.png"), over_black("Widgets/Stills.xcassets", f"{s}-still"), s)]
    gif = Image.open(SRC / f"{s}-loop.gif")
    for i in range(gif.n_frames):
        gif.seek(i)
        out.append(same(gif, over_black("App/Frames.xcassets", f"{s}-{i}"), f"{s}-{i}"))
    return out


def check_sizes():
    """No copy is larger than the spot it is shown in, on 2x and 3x screens."""
    for path in (ROOT / "Widgets/Small.xcassets").glob("*/*.png"):
        kind, scale = path.stem.split("@")
        points = {**STILLS, **FRAMES}[kind.split("-")[-1]]
        assert max(Image.open(path).size) == points * int(scale[0]), path.name
    n = len(list((ROOT / "Widgets/Small.xcassets").glob("*.imageset")))
    print(f"{n} small copies: each the size of its spot")


def check_font(k):
    font = hb.Font(hb.Face(hb.Blob.from_file_path(str(ROOT / f"Fonts/InstinctTick{k}.ttf"))))
    for t in range(0, 8 * 3600):
        text = f"{t // 60}:{t % 60:02}" if t < 3600 else f"{t // 3600}:{t // 60 % 60:02}:{t % 60:02}"
        buf = hb.Buffer(); buf.add_str(text); buf.guess_segment_properties(); hb.shape(font, buf)
        drawn = [font.glyph_to_string(i.codepoint) for i in buf.glyph_infos]
        shown = [g for g in drawn if g != "gone"]
        assert shown == ["on" if t % k == 0 else "off"], (k, text, drawn)
    print(f"InstinctTick{k}: right for every second of 8 hours")


if __name__ == "__main__":
    check_sizes()
    with ProcessPoolExecutor(8) as pool:
        fonts = [pool.submit(check_font, k) for k in (2, 3, 5)]
        rows = [r for rs in pool.map(check_state, sorted(p.name[:-10] for p in SRC.glob("*-still.png"))) for r in rs]
        [f.result() for f in fonts]
    print(f"{len(rows)} images: every chalk pixel identical; paper changed by at most {max(r[0] for r in rows)}/255; "
          f"brightest speck in a trimmed margin {max(r[1] for r in rows)}/255")
