import AppKit
import Foundation
import UniformTypeIdentifiers

enum ExportFormat: String, CaseIterable, Identifiable {
    case png = "PNG Image"
    case pdf = "PDF"
    case svg = "SVG"
    case plainText = "Plain Text"
    case rtf = "Formatted RTF"
    case paired = "Paired Text"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .pdf: return "pdf"
        case .svg: return "svg"
        case .plainText, .paired: return "txt"
        case .rtf: return "rtf"
        }
    }

    var contentType: UTType {
        switch self {
        case .png: return .png
        case .pdf: return .pdf
        case .svg: return .svg
        case .plainText, .paired: return .plainText
        case .rtf: return .rtf
        }
    }

    var helpText: String {
        switch self {
        case .png: return "Raster glyphs at 2× (.png)"
        case .pdf: return "Vector page of glyphs (.pdf)"
        case .svg: return "SVG wrapper with embedded glyphs (.svg)"
        case .plainText: return "Interlac as Unicode text (.txt)"
        case .rtf: return "Paste into Pages — font comes along (.rtf)"
        case .paired: return "English + Interlac Latin key (.txt)"
        }
    }

    var iconName: String {
        switch self {
        case .png: return "photo"
        case .pdf: return "doc.richtext"
        case .svg: return "square.on.square"
        case .plainText: return "doc.plaintext"
        case .rtf: return "doc.richtext"
        case .paired: return "doc.text"
        }
    }

    static func parse(_ raw: String) -> ExportFormat? {
        switch raw.lowercased() {
        case "png", "image": return .png
        case "pdf": return .pdf
        case "svg": return .svg
        case "plain", "txt", "text", "plaintext": return .plainText
        case "rtf": return .rtf
        case "paired", "pair": return .paired
        default: return nil
        }
    }
}

enum InterlacExporter {
    static func export(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        format: ExportFormat,
        suggestedName: String = "interlac"
    ) -> String? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.nameFieldStringValue = "\(suggestedName).\(format.fileExtension)"
        panel.canCreateDirectories = true
        panel.title = "Export \(format.rawValue)"
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try write(document: document, options: options, format: format, to: url)
            return "Exported \(format.rawValue) → \(url.lastPathComponent)"
        } catch {
            return "Export failed: \(error.localizedDescription)"
        }
    }

    static func write(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        format: ExportFormat,
        to url: URL
    ) throws {
        let data = try renderData(document: document, options: options, format: format)
        try data.write(to: url)
    }

    static func renderData(
        document: InterlacDocument,
        options: InterlacRenderOptions,
        format: ExportFormat,
        maxWidth: CGFloat = 1100
    ) throws -> Data {
        switch format {
        case .png:
            let img = InterlacRenderer.image(document: document, options: options, maxWidth: maxWidth, scale: 2)
            guard let tiff = img.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:])
            else {
                throw ExportError.renderFailed
            }
            return png
        case .pdf:
            guard let pdf = InterlacRenderer.pdfData(document: document, options: options, maxWidth: maxWidth) else {
                throw ExportError.renderFailed
            }
            return pdf
        case .svg:
            let svg = InterlacRenderer.svgString(document: document, options: options, maxWidth: maxWidth)
            guard let data = svg.data(using: .utf8) else { throw ExportError.renderFailed }
            return data
        case .plainText:
            guard let data = InterlacText.encode(document).data(using: .utf8) else {
                throw ExportError.renderFailed
            }
            return data
        case .rtf:
            guard let data = rtfString(document: document, unicodeLook: true).data(using: .utf8) else {
                throw ExportError.renderFailed
            }
            return data
        case .paired:
            let text = pairedText(document: document)
            guard let data = text.data(using: .utf8) else { throw ExportError.renderFailed }
            return data
        }
    }

    static func copyImage(document: InterlacDocument, options: InterlacRenderOptions) {
        let img = InterlacRenderer.image(document: document, options: options, maxWidth: 1100, scale: 2)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([img])
    }

    static func copyPlainText(document: InterlacDocument) {
        let text = InterlacText.encode(document)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    /// Paste into Pages/Keynote: the Interlac face is already applied.
    static func copyRTF(document: InterlacDocument, unicodeLook: Bool = false) {
        let rtf = rtfString(document: document, unicodeLook: unicodeLook)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(rtf, forType: .rtf)
        NSPasteboard.general.setString(
            unicodeLook ? document.source : InterlacText.encode(document),
            forType: .string
        )
    }

    static func rtfString(document: InterlacDocument, unicodeLook: Bool = false) -> String {
        // Unicode face maps Latin → export signs, so the RTF body is English.
        let body = rtfEscape(unicodeLook ? document.source : InterlacText.encode(document))
        let family = unicodeLook ? "Interlac Unicode" : "Interlac"
        return """
        {\\rtf1\\ansi\\deff0
        {\\fonttbl{\\f0\\fnil \(family);}}
        \\f0\\fs48 \(body)
        }
        """
    }

    private static func rtfEscape(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            if scalar.value == 0x5C { out += "\\\\" }
            else if scalar.value == 0x7B { out += "\\{" }
            else if scalar.value == 0x7D { out += "\\}" }
            else if scalar.value < 128 { out.append(Character(scalar)) }
            else {
                let signed = scalar.value > 32767 ? Int(scalar.value) - 65536 : Int(scalar.value)
                out += "\\u\(signed)?"
            }
        }
        return out
    }

    static func pairedText(document: InterlacDocument) -> String {
        var out = ""
        out += "Interlac — United Planets cipher\n"
        out += "Source: Legion of Super-Heroes vol. 2 #311 / Who's Who in the Legion #1\n"
        out += "Note: 6 is drawn as 4+1 and 7 as 4+2; they can be read as 41 / 42.\n\n"
        out += "ENGLISH\n"
        out += document.source
        out += "\n\nINTERLAC KEY (1:1 Latin)\n"
        out += document.source
        out += "\n\nGLYPHS\n"
        for token in document.tokens {
            switch token.kind {
            case .glyph(let ch):
                out += ch.isUppercase ? "[\(ch)]" : "\(ch)"
            case .punctuation(let ch):
                out += String(ch)
            case .space:
                out += " "
            case .newline:
                out += "\n"
            }
        }
        out += "\n"
        return out
    }

    enum ExportError: LocalizedError {
        case renderFailed
        var errorDescription: String? { "Could not render Interlac output" }
    }
}
