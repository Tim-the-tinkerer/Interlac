import AppKit
import CoreText
import Foundation

/// The Plain Text export, as outlines.
///
/// Encodes the Latin key the same way `InterlacText` does, then traces the
/// resulting string the way a `.txt` looks in Menlo (plus the system fallback
/// cascade: Apple Symbols, Noto Sans Vai, Euphemia, …). Native advances and
/// baselines are kept — capitals are a real `│` plus the letter sign, not a
/// fused, stretched comic glyph.
enum InterlacUnicodeOutlines {
    static let emSize: CGFloat = 1000

    struct LaidOut {
        var path: CGPath
        var advance: CGFloat
        var ascent: CGFloat
        var descent: CGFloat
    }

    struct Metrics {
        var ascent: Int
        var descent: Int
        var lineGap: Int
        var capHeight: Int
        var xHeight: Int
    }

    static func baseFont() -> CTFont {
        CTFontCreateWithName("Menlo-Regular" as CFString, emSize, nil)
    }

    static func metrics() -> Metrics {
        let font = baseFont()
        return Metrics(
            ascent: Int(CTFontGetAscent(font).rounded()),
            descent: Int((-CTFontGetDescent(font)).rounded()),
            lineGap: max(Int(CTFontGetLeading(font).rounded()), 80),
            capHeight: Int(CTFontGetCapHeight(font).rounded()),
            xHeight: Int(CTFontGetXHeight(font).rounded())
        )
    }

    static func layout(_ string: String) -> LaidOut {
        let font = baseFont()
        let attr = NSAttributedString(string: string, attributes: [
            .font: font as NSFont,
        ])
        let line = CTLineCreateWithAttributedString(attr)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)

        let out = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as! [CTRun]
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            let attrs = CTRunGetAttributes(run) as NSDictionary
            let runFont = (attrs[kCTFontAttributeName] as! CTFont)
            let ps = (CTFontCopyPostScriptName(runFont) as String)
            if ps.contains("LastResort") { continue }
            for i in 0..<count {
                guard let gp = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) else { continue }
                let t = CGAffineTransform(translationX: positions[i].x, y: positions[i].y)
                out.addPath(gp, transform: t)
            }
        }
        return LaidOut(path: out, advance: width, ascent: ascent, descent: descent)
    }

    static func layout(forLatin ch: Character) -> LaidOut {
        layout(InterlacText.encode(String(ch)))
    }

    static func layout(sign: Character) -> LaidOut {
        layout(String(sign))
    }
}
