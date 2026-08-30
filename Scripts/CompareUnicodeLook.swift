#!/usr/bin/env swift
import AppKit
import CoreText
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
for name in ["Interlac.ttf", "InterlacUnicode.ttf"] {
    CTFontManagerRegisterFontsForURL(root.appendingPathComponent("Fonts/\(name)") as CFURL, .process, nil)
}

let encodeTable: [Character: Character] = [
    "a": "ʔ", "b": "⊤", "c": "Ǝ", "d": "ɔ", "e": "⌝",
    "f": "⌐", "g": "Φ", "h": "└", "i": "▯", "j": "◀",
    "k": "▮", "l": "⌞", "m": "π", "n": "┬", "o": "⏻",
    "p": "◗", "q": "⊂", "r": "ᒧ", "s": "↯", "t": "┳",
    "u": "∇", "v": "▽", "w": "ꕕ", "x": "⧗", "y": "ꖶ",
    "z": "⧸",
    "1": "○", "2": "⚇", "3": "∴", "4": "◣", "5": "▰",
    "6": "⏣", "7": "⌂", "8": "☰", "9": "△", "0": "☉",
]
let bar: Character = "│"

func encode(_ text: String) -> String {
    var out = ""
    for ch in text {
        if ch.isASCII, ch.isLetter {
            let lower = Character(ch.lowercased())
            guard let sign = encodeTable[lower] else { out.append(ch); continue }
            if ch.isUppercase { out.append(bar) }
            out.append(sign)
        } else if let sign = encodeTable[ch] {
            out.append(sign)
        } else {
            out.append(ch)
        }
    }
    return out
}

func coveringPSName(for ch: Character, base: CTFont) -> String {
    let attr = NSAttributedString(string: String(ch), attributes: [.font: base as NSFont])
    let line = CTLineCreateWithAttributedString(attr)
    let runs = CTLineGetGlyphRuns(line) as! [CTRun]
    guard let run = runs.first else { return "?" }
    let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
    return CTFontCopyPostScriptName(runFont) as String
}

let bases: [(String, CTFont)] = [
    ("system", CTFontCreateUIFontForLanguage(.system, 48, nil)!),
    ("menlo", CTFontCreateWithName("Menlo-Regular" as CFString, 48, nil)),
    ("helvetica", CTFontCreateWithName("Helvetica" as CFString, 48, nil)),
]

print("=== cascade coverage ===")
let signs = encodeTable.values + [bar]
for (label, font) in bases {
    print("-- \(label) --")
    for sign in signs {
        let ps = coveringPSName(for: sign, base: font)
        print("  \(sign)  \(ps)")
    }
}

func paragraph(_ string: String, font: NSFont, color: NSColor = .black) -> NSAttributedString {
    NSAttributedString(string: string, attributes: [
        .font: font,
        .foregroundColor: color,
    ])
}

let sampleEnglish = """
The United Planets
ABCDEFGHIJKLMNOPQRSTUVWXYZ
abcdefghijklmnopqrstuvwxyz
0123456789
"""
let sampleExport = encode(sampleEnglish)

let caption = NSFont.systemFont(ofSize: 16, weight: .semibold)
let bodySystem = NSFont.systemFont(ofSize: 42)
let bodyMenlo = NSFont(name: "Menlo-Regular", size: 36) ?? bodySystem
let bodyHelv = NSFont(name: "Helvetica", size: 42) ?? bodySystem
let bodyUni = NSFont(name: "Interlac Unicode", size: 42) ?? bodySystem

let text = NSMutableAttributedString()
func add(_ title: String, _ body: String, _ font: NSFont) {
    text.append(paragraph(title + "\n", font: caption, color: .darkGray))
    text.append(paragraph(body + "\n\n", font: font))
}

add("1. Unicode export in system UI font (what Copy Text looks like when pasted)", sampleExport, bodySystem)
add("2. Unicode export in Menlo", sampleExport, bodyMenlo)
add("3. Unicode export in Helvetica", sampleExport, bodyHelv)
add("4. Interlac Unicode font — typing ENGLISH (current)", sampleEnglish, bodyUni)

let size = text.boundingRect(
    with: NSSize(width: 1600, height: 4000),
    options: [.usesLineFragmentOrigin, .usesFontLeading]
).integral
let canvas = NSSize(width: max(size.width + 48, 800), height: size.height + 48)
let image = NSImage(size: canvas)
image.lockFocus()
NSColor.white.setFill()
NSBezierPath(rect: NSRect(origin: .zero, size: canvas)).fill()
text.draw(
    with: NSRect(x: 24, y: 24, width: canvas.width - 48, height: canvas.height - 48),
    options: [.usesLineFragmentOrigin, .usesFontLeading]
)
image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:])
else {
    fputs("render failed\n", stderr)
    exit(1)
}
let out = root.appendingPathComponent("Fonts/compare-export-vs-font.png")
try png.write(to: out)
print("wrote \(out.path)")
