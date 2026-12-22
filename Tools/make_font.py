#!/usr/bin/env python3
"""Builds the three fonts that let a Live Activity animate with the app closed.

iOS keeps timer text ticking on the Lock Screen by itself. In TickN a timer
draws one solid block during every Nth second and nothing otherwise, which makes
it a mask that opens by the clock. ChalkLoop.swift stacks the drawing's own
frames behind such masks. No drawing is in the font.

    python3 Tools/make_font.py          needs fonttools
"""
from pathlib import Path

from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

OUT = Path(__file__).resolve().parent.parent / "Fonts"
DIGITS = [f"d{i}" for i in range(10)]
EM = 1000


def block():
    p = TTGlyphPen(None)
    p.moveTo((-EM, -EM)); p.lineTo((-EM, 2 * EM)); p.lineTo((2 * EM, 2 * EM)); p.lineTo((2 * EM, -EM))
    p.closePath()
    return p.glyph()


def build(n):
    order = [".notdef", "space", "colon", "gone", "on", "off"] + DIGITS
    empty = TTGlyphPen(None).glyph()
    fb = FontBuilder(EM, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({0x20: "space", 0x3A: "colon", **{0x30 + i: d for i, d in enumerate(DIGITS)}})
    fb.setupGlyf({g: block() if g == "on" else empty for g in order})
    wide = {"on", "off"}
    fb.setupHorizontalMetrics({g: (EM if g in wide else 0, -EM if g == "on" else 0) for g in order})
    fb.setupHorizontalHeader(ascent=EM, descent=0)
    name = f"InstinctTick{n}"
    fb.setupNameTable({"familyName": name, "styleName": "Regular", "psName": name, "fullName": name,
                       "uniqueFontIdentifier": name, "version": "1.0"})
    fb.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0, usWinAscent=EM, usWinDescent=0)
    fb.setupPost()
    # The seconds are the last two digits. Pair digits, then drop every glyph that
    # still has something after it, so only the seconds decide. The feature is ccmp
    # because text layout may switch ligatures off, but never that.
    pairs = "\n".join(f"  sub d{a} d{b} by {'on' if (a * 10 + b) % n == 0 else 'off'};"
                      for a in range(10) for b in range(10))
    addOpenTypeFeaturesFromString(fb.font, f"""
languagesystem DFLT dflt;
languagesystem latn dflt;
@any = [on off colon {' '.join(DIGITS)}];
lookup PAIR {{
{pairs}
}} PAIR;
lookup LAST {{
  sub @any' @any by gone;
}} LAST;
feature ccmp {{ lookup PAIR; lookup LAST; }} ccmp;
""")
    OUT.mkdir(exist_ok=True)
    fb.save(OUT / f"{name}.ttf")
    print(name)


for n in (2, 3, 5):
    build(n)
