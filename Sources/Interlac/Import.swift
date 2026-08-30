import AppKit
import Foundation
import UniformTypeIdentifiers

struct ImportedText: Equatable {
    var text: String
    var filename: String
    var encodingName: String
    var byteCount: Int
    var truncated: Bool
    var decodedFromInterlac: Bool = false
}

enum ImportError: LocalizedError, Equatable {
    case cancelled
    case unreadable(String)
    case empty
    case binary
    case tooLarge(Int)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return "Import cancelled"
        case .unreadable(let name):
            return "Could not read \(name) as text"
        case .empty:
            return "That file is empty"
        case .binary:
            return "That file looks binary, not text"
        case .tooLarge(let bytes):
            return "File is \(Self.formatBytes(bytes)); max is \(Self.formatBytes(InterlacImporter.maxBytes))"
        }
    }

    private static func formatBytes(_ n: Int) -> String {
        if n >= 1_048_576 { return String(format: "%.1f MB", Double(n) / 1_048_576) }
        if n >= 1024 { return String(format: "%.0f KB", Double(n) / 1024) }
        return "\(n) bytes"
    }
}

enum InterlacImporter {
    /// Soft cap — Interlac rendering a novel would stall the UI.
    static let maxBytes = 2 * 1024 * 1024
    static let maxCharacters = 200_000

    static let readableTypes: [UTType] = {
        var types: [UTType] = [
            .plainText, .utf8PlainText, .utf16PlainText,
            .text, .rtf, .html, .xml, .json,
            .commaSeparatedText, .tabSeparatedText,
            .sourceCode,
        ]
        if let md = UTType(filenameExtension: "md") { types.append(md) }
        if let markdown = UTType(filenameExtension: "markdown") { types.append(markdown) }
        return types
    }()

    static let dropTypes: [UTType] = [.fileURL, .text, .plainText, .rtf, .utf8PlainText]

    static let filePasteboardTypes: [NSPasteboard.PasteboardType] = [
        .fileURL,
        NSPasteboard.PasteboardType("public.file-url"),
        NSPasteboard.PasteboardType("NSFilenamesPboardType"),
    ]

    /// Finder still puts paths on `NSFilenamesPboardType`; newer drops use file URLs.
    static func fileURLs(from pasteboard: NSPasteboard) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true,
        ]
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] {
            let files = urls.filter(\.isFileURL)
            if !files.isEmpty { return files }
        }
        if let paths = pasteboard.propertyList(
            forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")
        ) as? [String] {
            return paths.map { URL(fileURLWithPath: $0) }
        }
        if let raw = pasteboard.string(forType: .fileURL) {
            let url = URL(string: raw) ?? URL(fileURLWithPath: raw)
            if url.isFileURL { return [url] }
        }
        return []
    }

    @MainActor
    static func pickFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsOtherFileTypes = true
        panel.allowedContentTypes = readableTypes
        panel.title = "Import Text"
        panel.message = "Choose a text file to convert into Interlac."
        panel.prompt = "Import"
        panel.treatsFilePackagesAsDirectories = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }

    static func read(url: URL) throws -> ImportedText {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let values = try url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .isRegularFileKey])
        if values.isDirectory == true {
            throw ImportError.unreadable("a folder")
        }

        if let size = values.fileSize {
            if size > maxBytes { throw ImportError.tooLarge(size) }
            if size == 0 { throw ImportError.empty }
        }

        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let byteCount = data.count
        if byteCount > maxBytes {
            throw ImportError.tooLarge(byteCount)
        }
        if byteCount == 0 {
            throw ImportError.empty
        }
        if looksBinary(data) {
            throw ImportError.binary
        }

        let ext = url.pathExtension.lowercased()
        if ext == "rtf" || ext == "rtfd",
           let text = attributedString(data, type: .rtf) {
            return finish(text, url: url, encoding: "RTF", bytes: data.count)
        }
        if ext == "html" || ext == "htm",
           let text = attributedString(data, type: .html) {
            return finish(text, url: url, encoding: "HTML", bytes: data.count)
        }

        let (text, encodingName) = try decode(data)
        return finish(text, url: url, encoding: encodingName, bytes: data.count)
    }

    /// If a file is Interlac Unicode (from Plain Text export), turn it back into English.
    static func decodeInterlacIfNeeded(_ text: String) -> String {
        guard InterlacText.looksLikeInterlac(text) else { return text }
        return InterlacText.decode(text)
    }

    static func readDropped(_ providers: [NSItemProvider], completion: @escaping (Result<ImportedText, ImportError>) -> Void) {
        // Prefer a file URL so RTF/HTML keep their type.
        if let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) {
            _ = provider.loadObject(ofClass: URL.self) { object, _ in
                DispatchQueue.main.async {
                    if let url = object, url.isFileURL {
                        completion(Result { try read(url: url) }.mapError { $0 as? ImportError ?? .unreadable(url.lastPathComponent) })
                    } else {
                        loadDroppedFileURL(from: providers, completion: completion)
                    }
                }
            }
            return
        }
        loadDroppedFileURL(from: providers, completion: completion)
    }

    private static func loadDroppedFileURL(
        from providers: [NSItemProvider],
        completion: @escaping (Result<ImportedText, ImportError>) -> Void
    ) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let url = fileURL(from: item) {
                        DispatchQueue.main.async {
                            completion(Result { try read(url: url) }.mapError { $0 as? ImportError ?? .unreadable(url.lastPathComponent) })
                        }
                    } else {
                        DispatchQueue.main.async { completion(.failure(.unreadable("dropped item"))) }
                    }
                }
                return
            }
        }
        loadDroppedPlainText(from: providers, completion: completion)
    }

    private static func loadDroppedPlainText(
        from providers: [NSItemProvider],
        completion: @escaping (Result<ImportedText, ImportError>) -> Void
    ) {

        for type in [UTType.rtf.identifier, UTType.plainText.identifier, UTType.utf8PlainText.identifier, UTType.text.identifier] {
            if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(type) }) {
                provider.loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                    DispatchQueue.main.async {
                        if let text = droppedString(item) {
                            let cleaned = normalize(text)
                            if cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                completion(.failure(.empty))
                            } else {
                                let wasInterlac = InterlacText.looksLikeInterlac(cleaned)
                                completion(.success(ImportedText(
                                    text: wasInterlac ? InterlacText.decode(cleaned) : cleaned,
                                    filename: "Dropped text",
                                    encodingName: "UTF-8",
                                    byteCount: cleaned.utf8.count,
                                    truncated: false,
                                    decodedFromInterlac: wasInterlac
                                )))
                            }
                        } else {
                            completion(.failure(.unreadable("dropped text")))
                        }
                    }
                }
                return
            }
        }
        completion(.failure(.unreadable("dropped item")))
    }

    // MARK: - Decode

    private static func decode(_ data: Data) throws -> (String, String) {
        if let s = String(data: data, encoding: .utf8) {
            return (s, "UTF-8")
        }
        let candidates: [(String.Encoding, String)] = [
            (.utf16, "UTF-16"),
            (.utf16BigEndian, "UTF-16BE"),
            (.utf16LittleEndian, "UTF-16LE"),
            (.isoLatin1, "ISO Latin-1"),
            (.windowsCP1252, "Windows-1252"),
            (.macOSRoman, "Mac Roman"),
        ]
        for (enc, name) in candidates {
            if let s = String(data: data, encoding: enc) {
                return (s, name)
            }
        }
        throw ImportError.unreadable("this file")
    }

    private static func attributedString(_ data: Data, type: NSAttributedString.DocumentType) -> String? {
        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: type,
            .characterEncoding: String.Encoding.utf8.rawValue,
        ]
        guard let attr = try? NSAttributedString(data: data, options: options, documentAttributes: nil) else {
            return nil
        }
        let s = attr.string
        return s.isEmpty ? nil : s
    }

    private static func finish(_ raw: String, url: URL, encoding: String, bytes: Int) -> ImportedText {
        var text = normalize(raw)
        let wasInterlac = InterlacText.looksLikeInterlac(text)
        if wasInterlac {
            text = InterlacText.decode(text)
        }
        var truncated = false
        if text.count > maxCharacters {
            text = String(text.prefix(maxCharacters))
            truncated = true
        }
        return ImportedText(
            text: text,
            filename: url.lastPathComponent,
            encodingName: encoding,
            byteCount: bytes,
            truncated: truncated,
            decodedFromInterlac: wasInterlac
        )
    }

    static func normalize(_ raw: String) -> String {
        var s = raw
        if s.hasPrefix("\u{FEFF}") {
            s.removeFirst()
        }
        s = s.replacingOccurrences(of: "\r\n", with: "\n")
        s = s.replacingOccurrences(of: "\r", with: "\n")
        return s
    }

    static func looksBinary(_ data: Data) -> Bool {
        if data.isEmpty { return false }
        let sample = data.prefix(4096)
        var control = 0
        var nul = 0
        for b in sample {
            if b == 0 { nul += 1 }
            // Allow tab, LF, CR, form feed; reject other C0 controls.
            if b < 32 && b != 9 && b != 10 && b != 13 && b != 12 {
                control += 1
            }
        }
        if nul > 0 { return true }
        return Double(control) / Double(sample.count) > 0.08
    }

    private static func fileURL(from item: Any?) -> URL? {
        if let url = item as? URL { return url }
        if let url = item as? NSURL { return url as URL }
        if let data = item as? Data {
            if let url = URL(dataRepresentation: data, relativeTo: nil) { return url }
            if let s = String(data: data, encoding: .utf8) {
                return URL(string: s) ?? URL(fileURLWithPath: s)
            }
        }
        if let s = item as? String {
            return URL(string: s) ?? URL(fileURLWithPath: s)
        }
        return nil
    }

    private static func droppedString(_ item: Any?) -> String? {
        if let s = item as? String { return s }
        if let data = item as? Data {
            if let s = String(data: data, encoding: .utf8) { return s }
            if let attr = try? NSAttributedString(data: data, options: [:], documentAttributes: nil) {
                return attr.string
            }
        }
        if let attr = item as? NSAttributedString { return attr.string }
        return nil
    }

    static func selfTest() -> String? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("interlac-import-test-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: dir) }

            let utf8 = dir.appendingPathComponent("hello.txt")
            try "Hello, UP-30!\nYes.".write(to: utf8, atomically: true, encoding: .utf8)
            let a = try read(url: utf8)
            if a.text != "Hello, UP-30!\nYes." { return "utf8 import mismatch: \(a.text)" }
            if a.filename != "hello.txt" { return "filename \(a.filename)" }

            let bom = dir.appendingPathComponent("bom.txt")
            var bomData = Data([0xEF, 0xBB, 0xBF])
            bomData.append(contentsOf: "Earth".utf8)
            try bomData.write(to: bom)
            let b = try read(url: bom)
            if b.text != "Earth" { return "BOM not stripped: \(b.text)" }

            let crlf = dir.appendingPathComponent("crlf.txt")
            try "A\r\nB\rC".write(to: crlf, atomically: true, encoding: .utf8)
            let c = try read(url: crlf)
            if c.text != "A\nB\nC" { return "CRLF not normalized: \(c.text.debugDescription)" }

            let empty = dir.appendingPathComponent("empty.txt")
            try Data().write(to: empty)
            do {
                _ = try read(url: empty)
                return "empty file should fail"
            } catch ImportError.empty {
            } catch {
                return "empty file: unexpected \(error)"
            }

            let bin = dir.appendingPathComponent("blob.bin")
            try Data([0x00, 0x01, 0x02, 0xFF, 0x00, 0x10]).write(to: bin)
            do {
                _ = try read(url: bin)
                return "binary file should fail"
            } catch ImportError.binary {
            } catch {
                return "binary file: unexpected \(error)"
            }

            let rtf = dir.appendingPathComponent("note.rtf")
            let rtfBody = """
            {\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Times;}}\\f0\\fs24 United Planets\\par}
            """
            try rtfBody.write(to: rtf, atomically: true, encoding: .utf8)
            let r = try read(url: rtf)
            if !r.text.contains("United Planets") { return "RTF extract failed: \(r.text)" }

            if !looksBinary(Data([0, 1, 2])) { return "nul bytes should look binary" }
            if looksBinary(Data("The Legion\n".utf8)) { return "plain text flagged binary" }

            let interlac = dir.appendingPathComponent("up.txt")
            let encoded = InterlacText.encode("The United Planets")
            try encoded.write(to: interlac, atomically: true, encoding: .utf8)
            let back = try read(url: interlac)
            if back.text != "The United Planets" { return "Interlac .txt did not decode: \(back.text)" }
            if !back.decodedFromInterlac { return "Interlac .txt should be flagged as decoded" }

            let pb = NSPasteboard.withUniqueName()
            pb.clearContents()
            pb.writeObjects([utf8 as NSURL])
            let fromURL = fileURLs(from: pb)
            if fromURL != [utf8] { return "pasteboard file URL: \(fromURL)" }

            let names = NSPasteboard.withUniqueName()
            names.clearContents()
            names.setPropertyList([utf8.path], forType: NSPasteboard.PasteboardType("NSFilenamesPboardType"))
            let fromNames = fileURLs(from: names)
            if fromNames != [utf8] { return "pasteboard filenames: \(fromNames)" }
        } catch {
            return "import self-test threw: \(error)"
        }
        return nil
    }
}
