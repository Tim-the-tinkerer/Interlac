# Changelog

## 1.3.1

- Drop a text file anywhere in the window (the English editor no longer swallows Finder files)
- Overlay shows **Drop to import** while a file is held over the app

## 1.3.0

- Two desktop fonts, generated from the same converter:
  - **Interlac** — official comic glyphs from the chart. Type English.
  - **Interlac Unicode** — the Plain Text export as a font. Type English, get ʔ ⊤ Ǝ │ … at the same sizes as **Copy Text** (Menlo plus system fallbacks). Capitals are a leading `│` plus the letter sign.
- Official outlines fitted to a normal cap height (readable around 12 pt)
- **File → Install Interlac Fonts** — TTF into Font Book, copies on the Desktop, preview RTF, opens Font Book. TTF only (TTF+OTF of the same face makes Pages hide the family)
- **File → Export Fonts…** and CLI `--build-font`
- **Edit → Copy Formatted for Pages** / **Paste Unicode Font** — RTF with the face already applied
- Fonts declare Latin-1 so Pages and Keynote list them
- Sidebar shows which Interlac families Font Book actually sees

## 1.2.0

- Export Interlac as a plain-text `.txt` file (Unicode stand-ins, reversible)
- Copy Interlac Text (⌘⇧T)
- Importing an exported Interlac `.txt` decodes it back to English

## 1.1.0

- Import text files: File → Import… (⌘O), sidebar, footer, drag-and-drop, Finder drop on the app
- Reads UTF-8 (and Latin-1 / UTF-16 fallbacks), RTF, and HTML; rejects binary
- CLI `--in PATH` (or a bare existing file path)

## 1.0.0

- First release: English → Interlac live converter
- Official A–Z / a–z / 0–9 glyphs from the DC Database Interlac Alphabet chart
- Capital bar, documented 6/41 and 7/42 number forms
- PNG / PDF / SVG / paired-text export, copy as image
- CLI + alphabet contact sheet
