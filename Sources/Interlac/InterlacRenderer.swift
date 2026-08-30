import AppKit
import CoreGraphics
import Foundation

struct InterlacRenderOptions: Equatable {
    var glyphSize: CGFloat = 44
    var showLatin: Bool = true
    var ink: NSColor = NSColor(calibratedRed: 0.93, green: 0.84, blue: 0.48, alpha: 1)
    var paper: NSColor = NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.14, alpha: 1)
    var muted: NSColor = NSColor(calibratedRed: 0.55, green: 0.62, blue: 0.72, alpha: 1)
    var padding: CGFloat = 24
    var lineSpacing: CGFloat = 1.35

    var cellHeight: CGFloat {
        glyphSize * (showLatin ? 1.38 : 1.05)
    }
}

enum InterlacRenderer {

    static func measuredSize(document: InterlacDocument, options: InterlacRenderOptions, maxWidth: CGFloat) -> CGSize {
        let layout = layout(document: document, options: options, maxWidth: max(maxWidth, 40))
        return CGSize(
            width: max(layout.contentWidth + options.padding * 2, 80),
            height: max(layout.contentHeight + options.padding * 2, 80)
        )
    }

    static func draw(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        in ctx: CGContext,
        bounds: CGRect
    ) {
        ctx.saveGState()
        ctx.setFillColor(options.paper.cgColor)
        ctx.fill(bounds)

        let maxWidth = max(bounds.width - options.padding * 2, 40)
        let placed = layout(document: document, options: options, maxWidth: maxWidth)

        ctx.translateBy(x: bounds.minX + options.padding, y: bounds.minY + options.padding)
        ctx.setStrokeColor(options.ink.cgColor)
        ctx.setFillColor(options.ink.cgColor)

        for item in placed.items {
            switch item.token.kind {
            case .glyph(let ch):
                InterlacAlphabet.addGlyph(for: ch, in: item.glyphRect, to: ctx)
                if options.showLatin {
                    drawLatin(
                        String(ch),
                        in: item.labelRect,
                        color: options.muted,
                        ctx: ctx
                    )
                }
            case .punctuation(let ch):
                drawLatin(
                    String(ch),
                    in: item.glyphRect,
                    color: options.ink,
                    ctx: ctx,
                    size: options.glyphSize * 0.55,
                    centered: true
                )
            case .space, .newline:
                break
            }
        }
        ctx.restoreGState()
    }

    static func image(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        maxWidth: CGFloat,
        scale: CGFloat = 2
    ) -> NSImage {
        let size = measuredSize(document: document, options: options, maxWidth: maxWidth)
        let px = CGSize(width: size.width * scale, height: size.height * scale)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: Int(px.width),
            height: Int(px.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: size)
        }
        ctx.translateBy(x: 0, y: px.height)
        ctx.scaleBy(x: scale, y: -scale)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        draw(document: document, options: options, in: ctx, bounds: CGRect(origin: .zero, size: size))
        guard let cg = ctx.makeImage() else { return NSImage(size: size) }
        return NSImage(cgImage: cg, size: size)
    }

    static func pdfData(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        maxWidth: CGFloat
    ) -> Data? {
        let size = measuredSize(document: document, options: options, maxWidth: maxWidth)
        let data = NSMutableData()
        var media = CGRect(origin: .zero, size: size)
        guard let consumer = CGDataConsumer(data: data),
              let ctx = CGContext(consumer: consumer, mediaBox: &media, nil)
        else { return nil }
        ctx.beginPDFPage(nil)
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setAllowsAntialiasing(true)
        draw(document: document, options: options, in: ctx, bounds: media)
        ctx.endPDFPage()
        ctx.closePDF()
        return data as Data
    }

    static func svgString(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        maxWidth: CGFloat
    ) -> String {
        let size = measuredSize(document: document, options: options, maxWidth: maxWidth)
        // Embed a PNG so the SVG matches the exact stroked geometry.
        let img = image(document: document, options: options, maxWidth: maxWidth, scale: 2)
        let tiff = img.tiffRepresentation
        let png: Data
        if let tiff, let rep = NSBitmapImageRep(data: tiff),
           let data = rep.representation(using: .png, properties: [:]) {
            png = data
        } else {
            png = Data()
        }
        let b64 = png.base64EncodedString()
        let w = Int(size.width.rounded())
        let h = Int(size.height.rounded())
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="\(w)" height="\(h)" viewBox="0 0 \(w) \(h)">
          <title>Interlac</title>
          <image width="\(w)" height="\(h)" href="data:image/png;base64,\(b64)"/>
        </svg>
        """
    }

    /// Official-style A–Z / a–z / 0–9 contact sheet for visual QA.
    static func chartImage(scale: CGFloat = 2) -> NSImage {
        let cols = 13
        let cell: CGFloat = 72
        let rows: CGFloat = 5
        let width = CGFloat(cols) * cell
        let height = rows * cell
        let size = CGSize(width: width, height: height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: Int(width * scale),
            height: Int(height * scale),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return NSImage(size: size)
        }
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: 0, y: height)
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.setStrokeColor(NSColor.black.cgColor)

        let lower = Array("abcdefghijklmnopqrstuvwxyz")
        let upper = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let nums = Array("1234567890")

        func cellRect(_ col: Int, _ row: Int) -> CGRect {
            CGRect(x: CGFloat(col) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
        }

        ctx.setLineWidth(1)
        for r in 0..<5 {
            let count = r == 4 ? 10 : 13
            for c in 0..<count {
                ctx.stroke(cellRect(c, r).insetBy(dx: 0.5, dy: 0.5))
            }
        }

        ctx.setStrokeColor(NSColor.black.cgColor)
        for (i, ch) in lower.enumerated() {
            let row = i < 13 ? 0 : 1
            let col = i < 13 ? i : i - 13
            let box = cellRect(col, row)
            let glyph = CGRect(x: box.minX + 8, y: box.minY + 6, width: 56, height: 44)
            InterlacAlphabet.addGlyph(for: ch, in: glyph, to: ctx)
            drawLatin(String(ch), in: CGRect(x: box.minX, y: box.maxY - 18, width: box.width, height: 16),
                      color: .black, ctx: ctx, size: 12)
        }
        for (i, ch) in upper.enumerated() {
            let row = i < 13 ? 2 : 3
            let col = i < 13 ? i : i - 13
            let box = cellRect(col, row)
            let glyph = CGRect(x: box.minX + 4, y: box.minY + 6, width: 64, height: 44)
            InterlacAlphabet.addGlyph(for: ch, in: glyph, to: ctx)
            drawLatin(String(ch), in: CGRect(x: box.minX, y: box.maxY - 18, width: box.width, height: 16),
                      color: .black, ctx: ctx, size: 12)
        }
        for (i, ch) in nums.enumerated() {
            let box = cellRect(i, 4)
            let glyph = CGRect(x: box.minX + 8, y: box.minY + 6, width: 56, height: 44)
            InterlacAlphabet.addGlyph(for: ch, in: glyph, to: ctx)
            drawLatin(String(ch), in: CGRect(x: box.minX, y: box.maxY - 18, width: box.width, height: 16),
                      color: .black, ctx: ctx, size: 12)
        }

        guard let cg = ctx.makeImage() else { return NSImage(size: size) }
        return NSImage(cgImage: cg, size: size)
    }

    // MARK: Layout

    fileprivate struct Placed {
        var token: InterlacToken
        var glyphRect: CGRect
        var labelRect: CGRect
    }

    fileprivate struct Layout {
        var items: [Placed]
        var contentWidth: CGFloat
        var contentHeight: CGFloat
    }

    fileprivate static func layout(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        maxWidth: CGFloat
    ) -> Layout {
        var items: [Placed] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var maxX: CGFloat = 0
        let glyph = options.glyphSize
        let lineH = options.cellHeight * options.lineSpacing
        let spaceW = glyph * 0.45

        func breakLine() {
            maxX = max(maxX, x)
            x = 0
            y += lineH
        }

        for token in document.tokens {
            switch token.kind {
            case .newline:
                breakLine()
            case .space:
                if x + spaceW > maxWidth, x > 0 { breakLine() }
                x += spaceW
            case .glyph(let ch):
                let adv = InterlacAlphabet.advance(for: ch) * glyph
                if x + adv > maxWidth, x > 0 { breakLine() }
                let gRect = CGRect(x: x, y: y, width: adv, height: glyph)
                let lRect = CGRect(x: x, y: y + glyph * 1.02, width: adv, height: glyph * 0.28)
                items.append(Placed(token: token, glyphRect: gRect, labelRect: lRect))
                x += adv + glyph * 0.08
            case .punctuation:
                let adv = glyph * 0.42
                if x + adv > maxWidth, x > 0 { breakLine() }
                let gRect = CGRect(x: x, y: y, width: adv, height: glyph)
                items.append(Placed(token: token, glyphRect: gRect, labelRect: .zero))
                x += adv + glyph * 0.04
            }
        }
        maxX = max(maxX, x)
        let height = items.isEmpty ? options.cellHeight : (y + options.cellHeight)
        return Layout(items: items, contentWidth: max(maxX, 1), contentHeight: height)
    }

    private static func drawLatin(
        _ text: String,
        in rect: CGRect,
        color: NSColor,
        ctx: CGContext,
        size: CGFloat = 11,
        centered: Bool = true
    ) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: .medium),
            .foregroundColor: color,
        ]
        let ns = NSAttributedString(string: text, attributes: attrs)
        let ts = ns.size()
        let origin = CGPoint(
            x: centered ? rect.midX - ts.width / 2 : rect.minX,
            y: centered ? rect.midY - ts.height / 2 : rect.minY
        )
        ctx.saveGState()
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        ns.draw(at: origin)
        NSGraphicsContext.current = previous
        ctx.restoreGState()
    }
}
