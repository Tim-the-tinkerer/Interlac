# Interlac

A macOS app that turns English into **Interlac**, the United Planets writing system from DC’s *Legion of Super-Heroes*.

**Version:** 1.3.1 — see [CHANGELOG.md](CHANGELOG.md).

Interlac is a 1:1 substitution cipher. Each Latin letter and digit has one official glyph. This app draws those glyphs from the DC Database *Interlac Alphabet* chart, which reproduces the script introduced in *Legion of Super-Heroes* vol. 2 #311 (May 1984; Paul Levitz, Keith Giffen, John Costanza) and reprinted in *Who’s Who in the Legion of Super-Heroes* #1 (April 1988).

## Features

- Live conversion as you type
- Official letterforms, including **capital bar** (uppercase is the lowercase glyph with a leading vertical stroke)
- Digits 0–9, including the canonical 6 = 4+1 and 7 = 4+2 forms
- Punctuation, spaces, and line breaks left as-is
- Optional Latin captions under each glyph
- Dark plate (gold on navy) or light plate
- Clickable alphabet to insert glyphs
- **Import text files** (Open / ⌘O, drop anywhere in the window, or drop on the app icon)
- Copy as an image or as Interlac plain text
- **Interlac** and **Interlac Unicode** fonts (TTF + OTF) — type English in Pages, Keynote, or any lettering app
- Export PNG, PDF, SVG, **plain text**, or paired text
- CLI for scripts and a `--render-chart` contact sheet

## Requirements

- macOS 13 or later
- Swift toolchain (`xcode-select` / Command Line Tools or Xcode)

## Build & run

```bash
cd ~/Interlac
chmod +x build-app.sh
./build-app.sh
```

This builds a release binary, runs the mapping self-test, packages `Interlac.app`, ad-hoc signs it, and opens it.

Build without launching:

```bash
./build-app.sh --no-launch
```

## Install (optional)

```bash
cp -R Interlac.app /Applications/
```

## CLI

```bash
.build/release/Interlac --to "The United Planets"
.build/release/Interlac --to "The United Planets" --export plain --out ~/Desktop/up.txt
.build/release/Interlac --in ~/Documents/letter.txt
.build/release/Interlac --in letter.txt --export png --out ~/Desktop/letter.png
.build/release/Interlac --to "Earth 2976" --export png --out ~/Desktop/up.png
.build/release/Interlac --render-chart --out ~/Desktop/interlac-alphabet.png
.build/release/Interlac --build-font --out ~/Desktop/InterlacFonts
.build/release/Interlac --self-test
```

In the app: **File → Import…** (⌘O), the sidebar **Text file…** button, **Import** in the footer, or drop a `.txt` / `.md` / `.rtf` / `.html` file **anywhere in the window**. Dropping a text file on `Interlac.app` in Finder also opens it.

**File → Export As → Plain Text…** writes Interlac as a UTF-8 `.txt` file (Unicode stand-ins; capitals keep the leading bar). Importing that file turns it back into English. **Edit → Copy Interlac Text** (⌘⇧T) puts the same text on the clipboard.

## Fonts (1.3.0)

The app builds two different families from the converter:

| Font | Look | Type this |
| --- | --- | --- |
| **Interlac** | Official comic glyphs from the chart | English |
| **Interlac Unicode** | The Plain Text export signs (ʔ ⊤ Ǝ │ …) | English |

They are not the same outlines under two names. **Interlac** is the published alphabet, scaled to a normal cap height so it reads around 12 pt. **Interlac Unicode** is what **File → Export As → Plain Text…** looks like in a text editor (Menlo plus system fallbacks), packaged so you can type it. Capitals are a leading `│` plus the letter sign, at the same sizes as **Edit → Copy Interlac Text**.

**File → Install Interlac Fonts** copies the TTFs into Font Book and `Desktop/Interlac fonts`, writes a preview RTF, and opens Font Book. Only the TTF is installed — shipping TTF and OTF together makes Pages hide the family as a duplicate. Fonts declare Latin-1 so Pages and Keynote will list them.

In Pages the format-bar list is recents only. Use **Format → Font → Show Fonts** (⌘T) → **All Fonts** → search `Interlac`. Or **Edit → Copy Formatted for Pages** / **Paste Unicode Font** and paste (the RTF already has the face applied). Quit and reopen Pages after installing.

```bash
.build/release/Interlac --build-font --out Fonts
```

## How conversion works

1. Every `A–Z` / `a–z` becomes the matching Interlac letter.
2. Uppercase letters add the leading capital bar.
3. `0–9` become the Interlac digits.
4. Everything else (punctuation, spaces, emoji, non-Latin letters) is passed through.
5. The mapping is lossless: the English you typed *is* the Interlac reading.

### Digits

| Latin | Interlac construction |
| --- | --- |
| 1 | circle |
| 2 | two stacked circles |
| 3 | three circles |
| 4 | right triangle (right angle at the lower right) |
| 5 | 4-triangle + vertical capsule |
| 6 | 4-triangle + circle (looks like **41**) |
| 7 | 4-triangle + two stacked circles (looks like **42**) |
| 8 | 4-triangle + two capsules |
| 9 | upward triangle |
| 0 | 9-triangle + circle |

The 6/41 and 7/42 collisions are part of the published numbering system, not a rendering error.

## Accuracy

Glyphs are vector reconstructions of the published chart, not a scanned comic page and not a third-party display font. Line weight, hollow letterforms, and the capital bar follow that chart. Hand-lettered appearances in individual issues vary slightly; this app aims at the reference alphabet, not any one splash-page drawing.
