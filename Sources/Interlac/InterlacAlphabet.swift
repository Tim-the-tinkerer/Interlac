import CoreGraphics
import Foundation

/// Canonical Interlac substitution cipher.
///
/// Source of shapes: the DC Database *Interlac Alphabet* chart
/// (`Interlac_Alphabet.jpg`), which reproduces the United Planets script
/// introduced in *Legion of Super-Heroes* vol. 2 #311 (May 1984; Levitz /
/// Giffen / Costanza) and reprinted in *Who's Who in the Legion of Super-Heroes* #1
/// (April 1988).
///
/// Interlac is a 1:1 cipher:
/// - 26 letters map onto Latin A–Z
/// - digits are Earth base-10
/// - capitals are the lowercase form with a leading vertical bar
/// - 6 is drawn as 4+1 and 7 as 4+2 (the well-known 41 / 42 ambiguity)
///
/// Coordinates are in a 1×1 em square, origin top-left, y-down.
enum InterlacAlphabet {

    static let letters = Array("abcdefghijklmnopqrstuvwxyz")
    static let digits = Array("1234567890")

    static func mapsLetter(_ ch: Character) -> Bool {
        ch.isASCII && ch.isLetter
    }

    static func mapsDigit(_ ch: Character) -> Bool {
        ch.isASCII && ch.isNumber
    }

    static func isMapped(_ ch: Character) -> Bool {
        guard let a = ch.asciiValue else { return false }
        return (a >= 65 && a <= 90) || (a >= 97 && a <= 122) || (a >= 48 && a <= 57)
    }

    /// Capitals are wider because of the leading bar.
    static func advance(for ch: Character) -> CGFloat {
        if ch.isASCII && ch.isLetter && ch.isUppercase { return 1.38 }
        if isMapped(ch) { return 1.0 }
        return 0.55
    }

    /// Filled ink outline in the 1×1 em square (y-down). Used to build the font.
    static func inkPath(for ch: Character) -> CGPath {
        let sink = CGMutablePath()
        recordSink = sink
        recordTransform = .identity
        let ctx = scratchContext()
        addGlyph(for: ch, in: CGRect(x: 0, y: 0, width: 1, height: 1), to: ctx)
        recordSink = nil
        recordTransform = .identity
        return sink
    }

    // MARK: - Path construction

    private static var recordSink: CGMutablePath?
    private static var recordTransform = CGAffineTransform.identity

    private static func scratchContext() -> CGContext {
        let space = CGColorSpaceCreateDeviceRGB()
        return CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
    }

    static func addGlyph(for ch: Character, in rect: CGRect, to ctx: CGContext) {
        guard isMapped(ch) else { return }
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.minY)
        ctx.scaleBy(x: rect.width, y: rect.height)
        let saved = recordTransform
        recordTransform = recordTransform
            .translatedBy(x: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width, y: rect.height)

        let capital = ch.isASCII && ch.isLetter && ch.isUppercase
        if capital {
            drawCapitalBar(in: ctx)
            ctx.saveGState()
            ctx.translateBy(x: 0.34, y: 0)
            ctx.scaleBy(x: 0.66, y: 1)
            let inner = recordTransform
            recordTransform = recordTransform.translatedBy(x: 0.34, y: 0).scaledBy(x: 0.66, y: 1)
            drawBase(Character(ch.lowercased()), in: ctx)
            recordTransform = inner
            ctx.restoreGState()
        } else if ch.isASCII && ch.isLetter {
            drawBase(Character(ch.lowercased()), in: ctx)
        } else {
            drawDigit(ch, in: ctx)
        }
        recordTransform = saved
        ctx.restoreGState()
    }

    // MARK: Capitals

    private static func drawCapitalBar(in ctx: CGContext) {
        // Hollow vertical bar — the Interlac capital mark.
        outlineStroke(ctx, thickness: 0.16) { p in
            p.move(to: CGPoint(x: 0.16, y: 0.18))
            p.addLine(to: CGPoint(x: 0.16, y: 0.82))
        }
    }

    // MARK: Letters (lowercase / base)

    private static func drawBase(_ ch: Character, in ctx: CGContext) {
        switch ch {
        case "a": letterA(ctx)
        case "b": letterB(ctx)
        case "c": letterC(ctx)
        case "d": letterD(ctx)
        case "e": letterE(ctx)
        case "f": letterF(ctx)
        case "g": letterG(ctx)
        case "h": letterH(ctx)
        case "i": letterI(ctx)
        case "j": letterJ(ctx)
        case "k": letterK(ctx)
        case "l": letterL(ctx)
        case "m": letterM(ctx)
        case "n": letterN(ctx)
        case "o": letterO(ctx)
        case "p": letterP(ctx)
        case "q": letterQ(ctx)
        case "r": letterR(ctx)
        case "s": letterS(ctx)
        case "t": letterT(ctx)
        case "u": letterU(ctx)
        case "v": letterV(ctx)
        case "w": letterW(ctx)
        case "x": letterX(ctx)
        case "y": letterY(ctx)
        case "z": letterZ(ctx)
        default: break
        }
    }

    /// a — hollow 7-hook / closing quote (single closed ribbon).
    private static func letterA(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.26, y: 0.30))
            p.addLine(to: CGPoint(x: 0.66, y: 0.30))
            p.addLine(to: CGPoint(x: 0.66, y: 0.46))
            p.addQuadCurve(to: CGPoint(x: 0.36, y: 0.76), control: CGPoint(x: 0.70, y: 0.64))
            p.addLine(to: CGPoint(x: 0.24, y: 0.64))
            p.addQuadCurve(to: CGPoint(x: 0.50, y: 0.46), control: CGPoint(x: 0.54, y: 0.58))
            p.addLine(to: CGPoint(x: 0.50, y: 0.44))
            p.addLine(to: CGPoint(x: 0.40, y: 0.44))
            p.addLine(to: CGPoint(x: 0.40, y: 0.42))
            p.addLine(to: CGPoint(x: 0.26, y: 0.42))
            p.closeSubpath()
        }
    }

    /// b — hollow T, slight bottom flare.
    private static func letterB(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.17, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.26, y: 0.28))
            p.addLine(to: CGPoint(x: 0.74, y: 0.28))
            p.move(to: CGPoint(x: 0.50, y: 0.28))
            p.addLine(to: CGPoint(x: 0.50, y: 0.74))
        }
    }

    /// c — hollow backwards-E, open left, rounded lower-right.
    private static func letterC(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.11, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.32, y: 0.30))
            p.addLine(to: CGPoint(x: 0.70, y: 0.30))
            p.addLine(to: CGPoint(x: 0.70, y: 0.62))
            p.addQuadCurve(to: CGPoint(x: 0.32, y: 0.72), control: CGPoint(x: 0.70, y: 0.74))
            p.move(to: CGPoint(x: 0.70, y: 0.50))
            p.addLine(to: CGPoint(x: 0.48, y: 0.50))
        }
    }

    /// d — bowl opening left (D without the spine).
    private static func letterD(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.addArc(
                center: CGPoint(x: 0.52, y: 0.50),
                radius: 0.22,
                startAngle: CGFloat.pi * 0.28,
                endAngle: CGFloat.pi * 1.72,
                clockwise: false
            )
        }
    }

    /// e — hollow 7 / gamma with a small J-foot.
    private static func letterE(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.14, cap: .butt, join: .round) { p in
            p.move(to: CGPoint(x: 0.72, y: 0.32))
            p.addLine(to: CGPoint(x: 0.36, y: 0.32))
            p.addLine(to: CGPoint(x: 0.36, y: 0.66))
            p.addQuadCurve(to: CGPoint(x: 0.28, y: 0.74), control: CGPoint(x: 0.28, y: 0.70))
        }
    }

    /// f — e with a broken top bar and a detached rectangle.
    private static func letterF(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.14, cap: .butt, join: .round) { p in
            p.move(to: CGPoint(x: 0.50, y: 0.32))
            p.addLine(to: CGPoint(x: 0.36, y: 0.32))
            p.addLine(to: CGPoint(x: 0.36, y: 0.66))
            p.addQuadCurve(to: CGPoint(x: 0.28, y: 0.74), control: CGPoint(x: 0.28, y: 0.70))
        }
        directStroke(ctx, width: 0.065) { p in
            p.addRect(CGRect(x: 0.60, y: 0.26, width: 0.20, height: 0.14))
        }
    }

    /// g — oval with a vertical diameter.
    private static func letterG(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.addEllipse(in: CGRect(x: 0.28, y: 0.24, width: 0.44, height: 0.52))
            p.move(to: CGPoint(x: 0.50, y: 0.24))
            p.addLine(to: CGPoint(x: 0.50, y: 0.76))
        }
    }

    /// h — hollow L, top-right serif, bottom uptick.
    private static func letterH(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.14, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.38, y: 0.26))
            p.addLine(to: CGPoint(x: 0.54, y: 0.26))
            p.move(to: CGPoint(x: 0.38, y: 0.26))
            p.addLine(to: CGPoint(x: 0.38, y: 0.74))
            p.addLine(to: CGPoint(x: 0.66, y: 0.74))
            p.addLine(to: CGPoint(x: 0.66, y: 0.62))
        }
    }

    /// i — hollow column with a small top-right step.
    private static func letterI(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.40, y: 0.24))
            p.addLine(to: CGPoint(x: 0.58, y: 0.24))
            p.addLine(to: CGPoint(x: 0.66, y: 0.24))
            p.addLine(to: CGPoint(x: 0.66, y: 0.36))
            p.addLine(to: CGPoint(x: 0.58, y: 0.36))
            p.addLine(to: CGPoint(x: 0.58, y: 0.76))
            p.addLine(to: CGPoint(x: 0.40, y: 0.76))
            p.closeSubpath()
        }
    }

    /// j — left-pointing arrowhead.
    private static func letterJ(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.24, y: 0.48))
            p.addLine(to: CGPoint(x: 0.58, y: 0.26))
            p.addLine(to: CGPoint(x: 0.70, y: 0.42))
            p.addLine(to: CGPoint(x: 0.56, y: 0.50))
            p.addLine(to: CGPoint(x: 0.72, y: 0.62))
            p.addLine(to: CGPoint(x: 0.50, y: 0.70))
            p.closeSubpath()
        }
    }

    /// k — hollow I with a left-side notch.
    private static func letterK(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.46, y: 0.24))
            p.addLine(to: CGPoint(x: 0.62, y: 0.24))
            p.addLine(to: CGPoint(x: 0.62, y: 0.76))
            p.addLine(to: CGPoint(x: 0.40, y: 0.76))
            p.addLine(to: CGPoint(x: 0.40, y: 0.58))
            p.addLine(to: CGPoint(x: 0.46, y: 0.58))
            p.addLine(to: CGPoint(x: 0.46, y: 0.42))
            p.addLine(to: CGPoint(x: 0.40, y: 0.42))
            p.addLine(to: CGPoint(x: 0.40, y: 0.24))
            p.closeSubpath()
        }
    }

    /// l — hollow L with a T-serif on top.
    private static func letterL(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.14, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.30, y: 0.26))
            p.addLine(to: CGPoint(x: 0.54, y: 0.26))
            p.move(to: CGPoint(x: 0.40, y: 0.26))
            p.addLine(to: CGPoint(x: 0.40, y: 0.74))
            p.addLine(to: CGPoint(x: 0.70, y: 0.74))
            p.addLine(to: CGPoint(x: 0.70, y: 0.60))
        }
    }

    /// m — hollow pi / table.
    private static func letterM(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.14, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.24, y: 0.34))
            p.addLine(to: CGPoint(x: 0.76, y: 0.34))
            p.move(to: CGPoint(x: 0.34, y: 0.34))
            p.addLine(to: CGPoint(x: 0.34, y: 0.72))
            p.move(to: CGPoint(x: 0.66, y: 0.34))
            p.addLine(to: CGPoint(x: 0.66, y: 0.72))
        }
    }

    /// n — hollow T, stem left of centre.
    private static func letterN(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.16, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.22, y: 0.38))
            p.addLine(to: CGPoint(x: 0.78, y: 0.38))
            p.move(to: CGPoint(x: 0.38, y: 0.38))
            p.addLine(to: CGPoint(x: 0.38, y: 0.70))
        }
    }

    /// o — circle with a 12-o'clock radius.
    private static func letterO(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.addEllipse(in: CGRect(x: 0.24, y: 0.24, width: 0.52, height: 0.52))
            p.move(to: CGPoint(x: 0.50, y: 0.50))
            p.addLine(to: CGPoint(x: 0.50, y: 0.24))
        }
    }

    /// p — closed D / half-oval, flat on the right.
    private static func letterP(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.62, y: 0.26))
            p.addLine(to: CGPoint(x: 0.62, y: 0.74))
            p.addArc(
                center: CGPoint(x: 0.62, y: 0.50),
                radius: 0.24,
                startAngle: .pi / 2,
                endAngle: .pi * 1.5,
                clockwise: false
            )
        }
    }

    /// q — left bowl + square tail in the opening.
    private static func letterQ(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.56, y: 0.28))
            p.addArc(
                center: CGPoint(x: 0.52, y: 0.50),
                radius: 0.22,
                startAngle: -.pi * 0.5,
                endAngle: .pi * 0.5,
                clockwise: true
            )
            p.addLine(to: CGPoint(x: 0.56, y: 0.40))
            p.addLine(to: CGPoint(x: 0.74, y: 0.40))
            p.addLine(to: CGPoint(x: 0.74, y: 0.60))
            p.addLine(to: CGPoint(x: 0.56, y: 0.60))
            p.closeSubpath()
        }
    }

    /// r — closed outline: top bar, right stem with a foot, curved inner hook.
    private static func letterR(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.28, y: 0.28))
            p.addLine(to: CGPoint(x: 0.72, y: 0.28))
            p.addLine(to: CGPoint(x: 0.72, y: 0.74))
            p.addLine(to: CGPoint(x: 0.56, y: 0.74))
            p.addLine(to: CGPoint(x: 0.56, y: 0.60))
            p.addLine(to: CGPoint(x: 0.48, y: 0.60))
            p.addQuadCurve(to: CGPoint(x: 0.28, y: 0.40), control: CGPoint(x: 0.28, y: 0.60))
            p.closeSubpath()
        }
    }

    /// s — closed two-step stair.
    private static func letterS(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.28, y: 0.74))
            p.addLine(to: CGPoint(x: 0.50, y: 0.74))
            p.addLine(to: CGPoint(x: 0.50, y: 0.56))
            p.addLine(to: CGPoint(x: 0.74, y: 0.56))
            p.addLine(to: CGPoint(x: 0.74, y: 0.26))
            p.addLine(to: CGPoint(x: 0.52, y: 0.26))
            p.addLine(to: CGPoint(x: 0.52, y: 0.42))
            p.addLine(to: CGPoint(x: 0.28, y: 0.42))
            p.closeSubpath()
        }
    }

    /// t — hollow T with a U-notch in the top bar.
    private static func letterT(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.30, y: 0.28))
            p.addLine(to: CGPoint(x: 0.42, y: 0.28))
            p.addLine(to: CGPoint(x: 0.44, y: 0.38))
            p.addLine(to: CGPoint(x: 0.56, y: 0.38))
            p.addLine(to: CGPoint(x: 0.58, y: 0.28))
            p.addLine(to: CGPoint(x: 0.70, y: 0.28))
            p.addLine(to: CGPoint(x: 0.70, y: 0.44))
            p.addLine(to: CGPoint(x: 0.60, y: 0.44))
            p.addLine(to: CGPoint(x: 0.60, y: 0.74))
            p.addLine(to: CGPoint(x: 0.40, y: 0.74))
            p.addLine(to: CGPoint(x: 0.40, y: 0.44))
            p.addLine(to: CGPoint(x: 0.30, y: 0.44))
            p.closeSubpath()
        }
    }

    /// u — inverted triangle with a top-right step.
    private static func letterU(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.26, y: 0.32))
            p.addLine(to: CGPoint(x: 0.62, y: 0.32))
            p.addLine(to: CGPoint(x: 0.62, y: 0.24))
            p.addLine(to: CGPoint(x: 0.76, y: 0.24))
            p.addLine(to: CGPoint(x: 0.76, y: 0.36))
            p.addLine(to: CGPoint(x: 0.50, y: 0.76))
            p.closeSubpath()
        }
    }

    /// v — inverted triangle.
    private static func letterV(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.26, y: 0.30))
            p.addLine(to: CGPoint(x: 0.74, y: 0.30))
            p.addLine(to: CGPoint(x: 0.50, y: 0.74))
            p.closeSubpath()
        }
    }

    /// w — two inverted triangles.
    private static func letterW(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.14, y: 0.32))
            p.addLine(to: CGPoint(x: 0.48, y: 0.32))
            p.addLine(to: CGPoint(x: 0.31, y: 0.72))
            p.closeSubpath()
            p.move(to: CGPoint(x: 0.52, y: 0.32))
            p.addLine(to: CGPoint(x: 0.86, y: 0.32))
            p.addLine(to: CGPoint(x: 0.69, y: 0.72))
            p.closeSubpath()
        }
    }

    /// x — hourglass.
    private static func letterX(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.28, y: 0.24))
            p.addLine(to: CGPoint(x: 0.72, y: 0.24))
            p.addLine(to: CGPoint(x: 0.50, y: 0.50))
            p.closeSubpath()
            p.move(to: CGPoint(x: 0.28, y: 0.76))
            p.addLine(to: CGPoint(x: 0.72, y: 0.76))
            p.addLine(to: CGPoint(x: 0.50, y: 0.50))
            p.closeSubpath()
        }
    }

    /// y — hollow H / castle with a rectangular peak and inward feet.
    private static func letterY(_ ctx: CGContext) {
        directStroke(ctx, width: 0.065) { p in
            p.move(to: CGPoint(x: 0.28, y: 0.40))
            p.addLine(to: CGPoint(x: 0.28, y: 0.74))
            p.addLine(to: CGPoint(x: 0.42, y: 0.74))
            p.addLine(to: CGPoint(x: 0.42, y: 0.64))
            p.addLine(to: CGPoint(x: 0.58, y: 0.64))
            p.addLine(to: CGPoint(x: 0.58, y: 0.74))
            p.addLine(to: CGPoint(x: 0.72, y: 0.74))
            p.addLine(to: CGPoint(x: 0.72, y: 0.40))
            p.addLine(to: CGPoint(x: 0.60, y: 0.40))
            p.addLine(to: CGPoint(x: 0.60, y: 0.28))
            p.addLine(to: CGPoint(x: 0.40, y: 0.28))
            p.addLine(to: CGPoint(x: 0.40, y: 0.40))
            p.closeSubpath()
            // inner crossbar as a hole-like stroke (a small rectangle)
            p.addRect(CGRect(x: 0.40, y: 0.48, width: 0.20, height: 0.08))
        }
    }

    /// z — thick diagonal slash.
    private static func letterZ(_ ctx: CGContext) {
        outlineStroke(ctx, thickness: 0.13, cap: .butt, join: .miter) { p in
            p.move(to: CGPoint(x: 0.30, y: 0.74))
            p.addLine(to: CGPoint(x: 0.70, y: 0.26))
        }
    }

    // MARK: Digits

    private static func drawDigit(_ ch: Character, in ctx: CGContext) {
        switch ch {
        case "1": digit1(ctx)
        case "2": digit2(ctx)
        case "3": digit3(ctx)
        case "4": digit4(ctx)
        case "5": digit5(ctx)
        case "6": digit6(ctx)
        case "7": digit7(ctx)
        case "8": digit8(ctx)
        case "9": digit9(ctx)
        case "0": digit0(ctx)
        default: break
        }
    }

    private static func ring(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat) {
        directStroke(ctx, width: 0.075) { p in
            p.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        }
    }

    /// 4-triangle: right angle at the bottom-right, pointing left.
    private static func fourTriangle(_ ctx: CGContext, origin: CGPoint, w: CGFloat, h: CGFloat) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: origin.x + w, y: origin.y))
            p.addLine(to: CGPoint(x: origin.x + w, y: origin.y + h))
            p.addLine(to: CGPoint(x: origin.x, y: origin.y + h))
            p.closeSubpath()
        }
    }

    private static func capsule(_ ctx: CGContext, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) {
        directStroke(ctx, width: 0.07) { p in
            p.addRoundedRect(
                in: CGRect(x: x, y: y, width: w, height: h),
                cornerWidth: w * 0.45, cornerHeight: w * 0.45
            )
        }
    }

    private static func digit1(_ ctx: CGContext) {
        ring(ctx, cx: 0.50, cy: 0.50, r: 0.16)
    }

    private static func digit2(_ ctx: CGContext) {
        ring(ctx, cx: 0.50, cy: 0.36, r: 0.13)
        ring(ctx, cx: 0.50, cy: 0.64, r: 0.13)
    }

    private static func digit3(_ ctx: CGContext) {
        ring(ctx, cx: 0.40, cy: 0.36, r: 0.12)
        ring(ctx, cx: 0.40, cy: 0.64, r: 0.12)
        ring(ctx, cx: 0.66, cy: 0.50, r: 0.12)
    }

    private static func digit4(_ ctx: CGContext) {
        fourTriangle(ctx, origin: CGPoint(x: 0.30, y: 0.30), w: 0.40, h: 0.40)
    }

    private static func digit5(_ ctx: CGContext) {
        fourTriangle(ctx, origin: CGPoint(x: 0.16, y: 0.28), w: 0.36, h: 0.44)
        capsule(ctx, x: 0.58, y: 0.26, w: 0.18, h: 0.48)
    }

    private static func digit6(_ ctx: CGContext) {
        fourTriangle(ctx, origin: CGPoint(x: 0.14, y: 0.30), w: 0.38, h: 0.42)
        ring(ctx, cx: 0.72, cy: 0.50, r: 0.14)
    }

    private static func digit7(_ ctx: CGContext) {
        fourTriangle(ctx, origin: CGPoint(x: 0.10, y: 0.28), w: 0.36, h: 0.44)
        ring(ctx, cx: 0.68, cy: 0.36, r: 0.12)
        ring(ctx, cx: 0.68, cy: 0.64, r: 0.12)
    }

    private static func digit8(_ ctx: CGContext) {
        fourTriangle(ctx, origin: CGPoint(x: 0.10, y: 0.28), w: 0.34, h: 0.44)
        capsule(ctx, x: 0.50, y: 0.26, w: 0.16, h: 0.48)
        capsule(ctx, x: 0.72, y: 0.26, w: 0.16, h: 0.48)
    }

    private static func digit9(_ ctx: CGContext) {
        directStroke(ctx, width: 0.07) { p in
            p.move(to: CGPoint(x: 0.50, y: 0.24))
            p.addLine(to: CGPoint(x: 0.76, y: 0.74))
            p.addLine(to: CGPoint(x: 0.24, y: 0.74))
            p.closeSubpath()
        }
    }

    private static func digit0(_ ctx: CGContext) {
        digit9(ctx)
        ring(ctx, cx: 0.80, cy: 0.30, r: 0.10)
    }

    // MARK: - Stroke helpers

    private static let pen: CGFloat = 0.062

    private static func directStroke(
        _ ctx: CGContext,
        width: CGFloat,
        _ build: (CGMutablePath) -> Void
    ) {
        let path = CGMutablePath()
        build(path)
        ctx.addPath(path)
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setMiterLimit(4)
        ctx.strokePath()
        if let sink = recordSink {
            let ink = path.copy(
                strokingWithWidth: width,
                lineCap: .round,
                lineJoin: .round,
                miterLimit: 4
            )
            sink.addPath(ink, transform: recordTransform)
        }
    }

    /// Stroke the *outline* of a thickened centerline — hollow Interlac letterforms.
    private static func outlineStroke(
        _ ctx: CGContext,
        thickness: CGFloat,
        cap: CGLineCap = .butt,
        join: CGLineJoin = .miter,
        _ build: (CGMutablePath) -> Void
    ) {
        let center = CGMutablePath()
        build(center)
        let outline = center.copy(
            strokingWithWidth: thickness,
            lineCap: cap,
            lineJoin: join,
            miterLimit: 6
        )
        ctx.addPath(outline)
        ctx.setLineWidth(pen)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        if let sink = recordSink {
            let ink = outline.copy(
                strokingWithWidth: pen,
                lineCap: .round,
                lineJoin: .round,
                miterLimit: 4
            )
            sink.addPath(ink, transform: recordTransform)
        }
    }
}


