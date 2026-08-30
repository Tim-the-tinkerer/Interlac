#!/usr/bin/env python3
"""Build Interlac.ttf and Interlac.otf from outline JSON produced by the app."""

from __future__ import annotations

import json
import os
import sys

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.t2CharStringPen import T2CharStringPen
from fontTools.pens.ttGlyphPen import TTGlyphPen


def draw_glyph(pen, contours) -> None:
    for contour in contours:
        for cmd in contour:
            op = cmd["op"]
            if op == "M":
                pen.moveTo((cmd["x"], cmd["y"]))
            elif op == "L":
                pen.lineTo((cmd["x"], cmd["y"]))
            elif op == "Q":
                pen.qCurveTo((cmd["cx"], cmd["cy"]), (cmd["x"], cmd["y"]))
            elif op == "C":
                pen.curveTo(
                    (cmd["cx"], cmd["cy"]),
                    (cmd["c2x"], cmd["c2y"]),
                    (cmd["x"], cmd["y"]),
                )
            elif op == "Z":
                pen.closePath()


def unique_names(glyphs):
    seen = set()
    out = []
    for g in glyphs:
        name = g["name"]
        if name in seen:
            continue
        seen.add(name)
        out.append(g)
    return out


def build_cmap(glyphs):
    cmap = {}
    for g in glyphs:
        u = int(g["unicode"])
        if u > 0:
            cmap[u] = g["name"]
        for extra in g.get("also") or []:
            eu = int(extra)
            if eu > 0:
                cmap[eu] = g["name"]
    return cmap


def build_ttf(meta, glyphs, dest):
    upm = int(meta["upm"])
    order = [g["name"] for g in glyphs]
    cmap = build_cmap(glyphs)

    glyf = {}
    metrics = {}
    for g in glyphs:
        ttpen = TTGlyphPen(None)
        pen = Cu2QuPen(ttpen, max_err=1.0, reverse_direction=False)
        draw_glyph(pen, g["contours"])
        glyf[g["name"]] = ttpen.glyph()
        # LSB from glyf xMin when available
        glyph = glyf[g["name"]]
        lsb = int(getattr(glyph, "xMin", 0) or 0)
        metrics[g["name"]] = (int(g["advance"]), lsb)

    fb = FontBuilder(upm, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyf)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(
        ascent=int(meta["ascent"]),
        descent=int(meta["descent"]),
        lineGap=int(meta["lineGap"]),
    )
    fb.setupNameTable(name_table(meta, "TrueType"))
    set_preferred_names(fb.font, meta)
    fb.setupOS2(
        sTypoAscender=int(meta["ascent"]),
        sTypoDescender=int(meta["descent"]),
        sTypoLineGap=int(meta["lineGap"]),
        usWinAscent=int(meta["ascent"]),
        usWinDescent=abs(int(meta["descent"])),
        sCapHeight=int(meta.get("capHeight", 780)),
        sxHeight=int(meta.get("xHeight", 780)),
        usWeightClass=400,
        fsSelection=64,  # REGULAR — iWork hides fonts with fsSelection 0
        achVendID="UP30",
    )
    fb.setupPost()
    finalize_font(fb.font, cmap)
    fb.save(dest)


def build_otf(meta, glyphs, dest):
    upm = int(meta["upm"])
    order = [g["name"] for g in glyphs]
    cmap = build_cmap(glyphs)

    charstrings = {}
    metrics = {}
    for g in glyphs:
        adv = int(g["advance"])
        pen = T2CharStringPen(adv, None)
        draw_glyph(pen, g["contours"])
        charstrings[g["name"]] = pen.getCharString()
        xs = [c["x"] for contour in g["contours"] for c in contour if c["op"] != "Z"]
        lsb = min(xs) if xs else 0
        metrics[g["name"]] = (adv, lsb)

    ps_name = meta.get("psName", "Interlac-Regular")
    fb = FontBuilder(upm, isTTF=False)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupCFF(
        ps_name,
        {"FullName": meta["fullName"], "FamilyName": meta["family"], "Weight": "Regular"},
        charstrings,
        {},
    )
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(
        ascent=int(meta["ascent"]),
        descent=int(meta["descent"]),
        lineGap=int(meta["lineGap"]),
    )
    fb.setupNameTable(name_table(meta, "CFF"))
    set_preferred_names(fb.font, meta)
    fb.setupOS2(
        sTypoAscender=int(meta["ascent"]),
        sTypoDescender=int(meta["descent"]),
        sTypoLineGap=int(meta["lineGap"]),
        usWinAscent=int(meta["ascent"]),
        usWinDescent=abs(int(meta["descent"])),
        sCapHeight=int(meta.get("capHeight", 780)),
        sxHeight=int(meta.get("xHeight", 780)),
        usWeightClass=400,
        fsSelection=64,
        achVendID="UP30",
    )
    fb.setupPost()
    finalize_font(fb.font, cmap)
    fb.save(dest)


def finalize_font(font, cmap):
    """Make the face look like a normal Latin font so Pages/Keynote list it."""
    from fontTools.ttLib import newTable
    from fontTools.ttLib.tables._c_m_a_p import CmapSubtable

    os2 = font["OS/2"]
    os2.fsType = 0  # installable
    os2.ulCodePageRange1 = 1  # 1252 Latin-1 — iWork hides fonts with 0
    os2.ulCodePageRange2 = 0
    # Basic Latin + Latin-1 + Latin Ext-B + IPA + Greek
    os2.ulUnicodeRange1 = (1 << 0) | (1 << 1) | (1 << 3) | (1 << 4) | (1 << 7)
    os2.ulUnicodeRange2 = 0
    os2.ulUnicodeRange3 = 0
    os2.ulUnicodeRange4 = 0
    ascii_cps = [cp for cp in cmap if 32 <= cp <= 126]
    if ascii_cps:
        os2.usFirstCharIndex = min(32, min(ascii_cps))
        # Keep last as actual max so cmap stays valid, but first is ASCII
        os2.usFirstCharIndex = 32

    # Mac Roman cmap (ASCII overlap) — some Apple pickers still look for it
    if not any(t.platformID == 1 and t.platEncID == 0 for t in font["cmap"].tables):
        sub = CmapSubtable.newSubtable(4)
        sub.platformID = 1
        sub.platEncID = 0
        sub.language = 0
        sub.cmap = {cp: name for cp, name in cmap.items() if cp < 256}
        font["cmap"].tables.append(sub)

    if "gasp" not in font:
        gasp = newTable("gasp")
        gasp.gaspRange = {8: 2, 16: 1, 65535: 3}
        font["gasp"] = gasp


def set_preferred_names(font, meta):
    family = meta["family"]
    style = meta.get("styleName", "Regular")
    name = font["name"]
    for plat, enc, lang in ((3, 1, 1033), (1, 0, 0)):
        name.setName(family, 16, plat, enc, lang)
        name.setName(style, 17, plat, enc, lang)
        name.setName("Personal and fan use.", 13, plat, enc, lang)


def name_table(meta, format_label):
    style = meta.get("styleName", "Regular")
    return {
        "familyName": meta["family"],
        "styleName": style,
        "uniqueFontIdentifier": f"{meta.get('psName', meta['family'])} {meta['version']} {format_label}",
        "fullName": meta["fullName"],
        "version": f"Version {meta['version']}",
        "psName": meta.get("psName", "Interlac-Regular"),
        "copyright": "Interlac typeface reconstructed from the published United Planets alphabet (Legion of Super-Heroes vol. 2 #311 / Who's Who in the Legion #1). For personal and fan use.",
        "description": meta.get(
            "description",
            "1:1 Interlac cipher font.",
        ),
        "manufacturer": "Interlac",
        "designer": "Reconstructed from Levitz / Giffen / Costanza Interlac",
    }


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print("usage: build-font.py outlines.json out-dir", file=sys.stderr)
        return 2
    src, out_dir = argv[1], argv[2]
    with open(src, encoding="utf-8") as f:
        meta = json.load(f)
    glyphs = unique_names(meta["glyphs"])
    os.makedirs(out_dir, exist_ok=True)
    ttf = os.path.join(out_dir, meta.get("ttfName", "Interlac.ttf"))
    otf = os.path.join(out_dir, meta.get("otfName", "Interlac.otf"))
    build_ttf(meta, glyphs, ttf)
    build_otf(meta, glyphs, otf)
    print(f"wrote {ttf}")
    print(f"wrote {otf}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
