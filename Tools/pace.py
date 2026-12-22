#!/usr/bin/env python3
"""Reads a Lock Screen recording and says which drawn frame is showing, and for how long.

    python3 Tools/pace.py lock.mp4 searching x,y,w,h      needs ffmpeg, Pillow, numpy
"""
import subprocess, sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
video, state, crop = sys.argv[1], sys.argv[2], [int(v) for v in sys.argv[3].split(",")]
x, y, w, h = crop
FPS = 30
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", video, "-vf", f"fps={FPS},crop={w}:{h}:{x}:{y},format=gray",
                      "-f", "rawvideo", "-"], capture_output=True, check=True).stdout
shots = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(float)
n = len(list((ROOT / "Shared/Frames.xcassets").glob(f"{state}-*.imageset")))
drawn = [Image.open(ROOT / f"Shared/Frames.xcassets/{state}-{i}.imageset/{state}-{i}.png").getchannel("A") for i in range(n)]
k = min(w / drawn[0].width, h / drawn[0].height)
size = (round(drawn[0].width * k), round(drawn[0].height * k))
frames = []
for d in drawn:
    page = Image.new("L", (w, h)); page.paste(d.resize(size, Image.LANCZOS), ((w - size[0]) // 2, (h - size[1]) // 2))
    frames.append(np.asarray(page).astype(float))
frames = np.stack(frames)
score = np.array([np.abs(frames - s).mean((1, 2)) for s in shots])
seen = score.argmin(1)
runs = []
for i in seen:
    if runs and runs[-1][0] == i: runs[-1][1] += 1
    else: runs.append([int(i), 1])
print(f"{len(shots) / FPS:.1f} s; mean error of best match {score.min(1).mean():.1f}/255")
print("  ".join(f"{i}:{c / FPS:.2f}s" for i, c in runs))
steps = sum((b[0] - a[0]) % n == 1 for a, b in zip(runs, runs[1:]))
print(f"{steps} of {len(runs) - 1} changes go to the next frame in the drawing")
