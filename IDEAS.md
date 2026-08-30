# Interlac — ideas

Directions that fit the app, not just sidebar padding.

If picking the next two: a **transparent sign-plate export**, and **decode-from-photo**. The font shipped in 1.3.0.

## Make the output usable outside the app

- ~~Generate a real Interlac **font** (TTF/OTF).~~ Done in 1.3.0 — **Interlac** (official comic glyphs) and **Interlac Unicode** (Plain Text export signs).
- **Transparent PNG** and a “sign plate” export (navy field, gold glyphs, optional United Planets header) for overlays and posters.
- True **vector SVG paths** instead of a PNG wrapped in SVG, so the file scales cleanly in Illustrator or a laser cutter.

## Read Interlac, not just write it

- **Decode a photo** of a comic panel or a sign — the alphabet is 1:1, so a small classifier or template match on the official shapes would be a real decoder.
- Import already works for `.txt`; a “this file is Interlac” badge and a live Unicode → English pane would make the round trip obvious.

## Learn the script

- A **drill mode**: flash a glyph, type the Latin letter; then the reverse. The chart is already in the app.
- Click-to-insert exists; a **typewriter** that only accepts Interlac clicks (no Latin keyboard) would feel like using the language.

## 30th-century presentation

- Presets: Legion oath, United Planets charter line, member names (Cosmic Boy, Saturn Girl, Brainiac 5) with the official capital bar.
- A **nameplate / flight-ring tag** layout — one or two words, large, export-ready.
- Comic-page cream vs current navy, plus a “who’s who” plate that matches the 1984 chart grid.

## Mac-native conveniences

- **Services / Quick Action**: select English in any app → “Convert to Interlac” → image or Unicode text on the clipboard.
- **Print** and a one-page alphabet poster.
- Recent imported files.
