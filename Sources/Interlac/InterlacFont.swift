import AppKit
import CoreGraphics
import CoreText
import Foundation
import UniformTypeIdentifiers

/// Builds and installs the Interlac desktop font (TTF + OTF) from the same
/// official outlines the app draws.
enum InterlacFont {
    static let familyName = "Interlac"
    static let fullName = "Interlac Regular"
    static let unicodeFamilyName = "Interlac Unicode"
    static let unicodeStyleName = "Regular"
    static let unicodeFullName = "Interlac Unicode"
    static let version = "1.3.0"
    static let ttfName = "Interlac.ttf"
    static let otfName = "Interlac.otf"
    static let unicodeTTFName = "InterlacUnicode.ttf"
    static let unicodeOTFName = "InterlacUnicode.otf"
    static let packagedNames = [ttfName, otfName, unicodeTTFName, unicodeOTFName]

    static let upm: CGFloat = 1000
    static let unitsPerEm = 1000
    static var ascent: Int { metrics.ascent }
    static var descent: Int { metrics.descent }
    static var lineGap: Int { metrics.lineGap }

    /// Fit ink to the em: sit on the baseline and fill a normal cap height
    /// so 12 pt in Pages is actually readable.
    private struct Metrics {
        var scale: CGFloat
        var originY: CGFloat
        var side: CGFloat
        var ascent: Int
        var descent: Int
        var lineGap: Int
        var capHeight: Int
        var xHeight: Int
    }

    private static let metrics: Metrics = makeMetrics()

    private static func makeMetrics() -> Metrics {
        var box = CGRect.null
        for ch in allCharacters() {
            let b = InterlacAlphabet.inkPath(for: ch).boundingBoxOfPath
            if !b.isNull, b.width > 0.01, b.height > 0.01 {
                box = box.union(b)
            }
        }
        if box.isNull || box.height < 0.2 {
            box = CGRect(x: 0.12, y: 0.14, width: 0.76, height: 0.74)
        }
        box = box.insetBy(dx: -0.02, dy: -0.02)
        let targetHeight: CGFloat = 900
        let scale = targetHeight / box.height
        return Metrics(
            scale: scale,
            originY: box.maxY,
            side: 36,
            ascent: Int((targetHeight + 50).rounded()),
            descent: -200,
            lineGap: 80,
            capHeight: Int(targetHeight.rounded()),
            xHeight: Int(targetHeight.rounded())
        )
    }

    private static func advanceWidth(unit: CGFloat) -> Int {
        Int((metrics.side + unit * metrics.scale + metrics.side).rounded())
    }

    struct ContourPoint: Equatable {
        var x: Int
        var y: Int
        var op: String // M L Q C Z
        var cx: Int?
        var cy: Int?
        var c2x: Int?
        var c2y: Int?
    }

    struct GlyphOutline: Equatable {
        var name: String
        var unicode: Int
        var advance: Int
        var contours: [[ContourPoint]]
    }

    // MARK: - Public

    static func bundledTTF() -> URL? {
        Bundle.main.url(forResource: "Interlac", withExtension: "ttf")
    }

    static func bundledOTF() -> URL? {
        Bundle.main.url(forResource: "Interlac", withExtension: "otf")
    }

    static func userFontsDirectory() -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Fonts")
    }

    @discardableResult
    static func install() throws -> String {
        let sources = try resolvedFontFiles()
        var installed: [String] = []
        // TTF only in Font Book. Shipping TTF+OTF of the same face makes
        // Pages hide the family as a duplicate.
        let toInstall = sources.filter { $0.pathExtension.lowercased() == "ttf" }
        let stale = [
            "Interlac.otf", "InterlacUnicode.otf",
            "InterlacUP.ttf", "InterlacUP.otf",
        ]
        for name in stale {
            let old = userFontsDirectory().appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: old.path) {
                CTFontManagerUnregisterFontsForURL(old as CFURL, .persistent, nil)
                try? FileManager.default.removeItem(at: old)
            }
        }
        for src in toInstall {
            let dest = userFontsDirectory().appendingPathComponent(src.lastPathComponent)
            if FileManager.default.fileExists(atPath: dest.path) {
                CTFontManagerUnregisterFontsForURL(dest as CFURL, .persistent, nil)
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: src, to: dest)
            stripQuarantine(dest)
            var err: Unmanaged<CFError>?
            CTFontManagerRegisterFontsForURL(dest as CFURL, .persistent, &err)
            if let err {
                throw FontError.registerFailed(err.takeRetainedValue().localizedDescription)
            }
            installed.append(dest.lastPathComponent)
        }
        let pack = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop/Interlac fonts")
        try? FileManager.default.createDirectory(at: pack, withIntermediateDirectories: true)
        for src in toInstall {
            let dest = pack.appendingPathComponent(src.lastPathComponent)
            try? FileManager.default.removeItem(at: dest)
            try? FileManager.default.copyItem(at: src, to: dest)
        }
        writePreviewRTF()
        NSWorkspace.shared.open(pack)
        if let book = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.FontBook") {
            let cfg = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open(toInstall.map {
                userFontsDirectory().appendingPathComponent($0.lastPathComponent)
            }, withApplicationAt: book, configuration: cfg)
        }
        return installedStatus() + " · Desktop/Interlac fonts · ⌘T in Pages → All Fonts"
    }

    static func installedFamilies() -> [String] {
        NSFontManager.shared.availableFontFamilies.filter {
            $0.localizedCaseInsensitiveContains("interlac")
        }.sorted()
    }

    static func installedStatus() -> String {
        let found = installedFamilies()
        if found.isEmpty { return "Not in Font Book yet" }
        return "Font Book: " + found.joined(separator: ", ")
    }

    static func registerBundledForThisApp() {
        for name in packagedNames where name.hasSuffix(".ttf") {
            let stem = (name as NSString).deletingPathExtension
            if let url = Bundle.main.url(forResource: stem, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        let extra = projectFontsDirectory()
        for name in packagedNames where name.hasSuffix(".ttf") {
            let url = extra.appendingPathComponent(name)
            if FileManager.default.isReadableFile(atPath: url.path) {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    private static func stripQuarantine(_ url: URL) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        p.arguments = ["-cr", url.path]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        try? p.run()
        p.waitUntilExit()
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

    /// Desktop file so the user can confirm the face without hunting the font menu.
    private static func writePreviewRTF() {
        let rtf = """
        {\\rtf1\\ansi\\deff0
        {\\fonttbl{\\f0\\fnil Interlac Unicode;}{\\f1\\fnil Interlac;}{\\f2\\fnil Helvetica;}}
        {\\colortbl;\\red0\\green0\\blue0;}
        \\f2\\fs24 Interlac 1.3.0 — Interlac Unicode (type English, get the export signs):\\par
        \\f0\\fs56 The United Planets\\par\\par
        \\f2\\fs24 Interlac Regular — official comic glyphs:\\par
        \\f1\\fs56 The United Planets\\par
        }
        """
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop/Interlac font preview.rtf")
        try? rtf.data(using: .utf8)?.write(to: url)
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.open(url)
        }
    }

    static func export(to directory: URL) throws -> [URL] {
        let sources = try resolvedFontFiles()
        var written: [URL] = []
        for src in sources {
            let dest = directory.appendingPathComponent(src.lastPathComponent)
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: src, to: dest)
            written.append(dest)
        }
        return written
    }

    /// Write outline JSON (and optionally invoke the Python builder).
    static func writeOutlines(to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: outlineJSON(), options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    }

    static func writeUnicodeOutlines(to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: unicodeOutlineJSON(), options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    }

    static func buildFontFiles(into directory: URL, python: URL? = nil) throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let latinJSON = directory.appendingPathComponent("interlac-outlines.json")
        let unicodeJSON = directory.appendingPathComponent("interlac-unicode-outlines.json")
        try writeOutlines(to: latinJSON)
        try writeUnicodeOutlines(to: unicodeJSON)
        let script = locateBuildScript()
        let py = python ?? preferredPython()
        for json in [latinJSON, unicodeJSON] {
            try runBuilder(python: py, script: script, json: json, directory: directory)
        }
        let urls = packagedNames.map { directory.appendingPathComponent($0) }
            .filter { FileManager.default.isReadableFile(atPath: $0.path) }
        if urls.count < 2 { throw FontError.buildFailed("builder produced no font files") }
        return urls
    }

    private static func runBuilder(python: URL, script: URL, json: URL, directory: URL) throws {
        let proc = Process()
        proc.executableURL = python
        proc.arguments = [script.path, json.path, directory.path]
        let errPipe = Pipe()
        proc.standardOutput = Pipe()
        proc.standardError = errPipe
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw FontError.buildFailed(err.isEmpty ? "font builder exited \(proc.terminationStatus)" : err)
        }
    }

    // MARK: - Outlines

    static func allCharacters() -> [Character] {
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
        let digits = "0123456789"
        return Array(letters + digits)
    }

    static func outlineJSON() -> [String: Any] {
        var glyphs: [[String: Any]] = []
        glyphs.append(notdefBox().asJSON())
        glyphs.append(emptyGlyphJSON(name: "space", unicode: 0x20, advance: advanceWidth(unit: 0.42)))

        for ch in allCharacters() {
            glyphs.append(glyphOutline(for: ch).asJSON())
        }
        for extra in punctuationGlyphs() {
            glyphs.append(extra.asJSON())
        }

        return fontMeta(
            family: familyName,
            styleName: "Regular",
            fullName: fullName,
            psName: "Interlac-Regular",
            ttfName: ttfName,
            otfName: otfName,
            description: "Official Interlac comic glyphs. Type Latin A–Z, a–z, and 0–9.",
            glyphs: glyphs
        )
    }

    /// Latin keys draw the Plain Text export signs (ʔ ⊤ Ǝ │ …), not the comic glyphs.
    /// Outlines are traced from the encoded string the way a `.txt` looks in Menlo.
    static func unicodeOutlineJSON() -> [String: Any] {
        var glyphs: [[String: Any]] = []
        let um = InterlacUnicodeOutlines.metrics()
        glyphs.append(unicodeNotdef().asJSON())

        let space = InterlacUnicodeOutlines.layout(" ")
        glyphs.append(emptyGlyphJSON(name: "space", unicode: 0x20, advance: max(1, Int(space.advance.rounded()))))

        let bar = InterlacUnicodeOutlines.layout(sign: InterlacText.capitalBar)
        glyphs.append(outlineFromFontPath(bar, name: "uni2502", unicode: 0x2502).asJSON())

        for ch in allCharacters() {
            let laid = InterlacUnicodeOutlines.layout(forLatin: ch)
            var json = outlineFromFontPath(
                laid,
                name: glyphName(ch),
                unicode: Int(ch.unicodeScalars.first?.value ?? 0)
            ).asJSON()
            attachStandIn(&json, for: ch)
            glyphs.append(json)
        }
        for extra in unicodePunctuationGlyphs() {
            glyphs.append(extra.asJSON())
        }
        return fontMeta(
            family: unicodeFamilyName,
            styleName: unicodeStyleName,
            fullName: unicodeFullName,
            psName: "InterlacUnicode-Regular",
            ttfName: unicodeTTFName,
            otfName: unicodeOTFName,
            description: "The Plain Text export, as a font. Type English to get ʔ ⊤ Ǝ │ … — the same signs, sizes, and two-character capitals as Copy Text / .txt.",
            glyphs: glyphs,
            ascent: um.ascent,
            descent: um.descent,
            lineGap: um.lineGap,
            capHeight: um.capHeight,
            xHeight: um.xHeight
        )
    }

    /// Plain Text export uses these codepoints for lowercase letters and digits.
    private static func attachStandIn(_ json: inout [String: Any], for ch: Character) {
        let key: Character = (ch.isASCII && ch.isLetter) ? Character(ch.lowercased()) : ch
        guard let sign = InterlacText.encodeTable[key],
              let scalar = sign.unicodeScalars.first,
              !(ch.isASCII && ch.isLetter && ch.isUppercase)
        else { return }
        json["also"] = [Int(scalar.value)]
    }

    private static func fontMeta(
        family: String,
        styleName: String = "Regular",
        fullName: String,
        psName: String,
        ttfName: String,
        otfName: String,
        description: String,
        glyphs: [[String: Any]],
        ascent: Int? = nil,
        descent: Int? = nil,
        lineGap: Int? = nil,
        capHeight: Int? = nil,
        xHeight: Int? = nil
    ) -> [String: Any] {
        [
            "family": family,
            "styleName": styleName,
            "fullName": fullName,
            "psName": psName,
            "ttfName": ttfName,
            "otfName": otfName,
            "description": description,
            "version": version,
            "upm": unitsPerEm,
            "ascent": ascent ?? self.ascent,
            "descent": descent ?? self.descent,
            "lineGap": lineGap ?? self.lineGap,
            "capHeight": capHeight ?? metrics.capHeight,
            "xHeight": xHeight ?? metrics.xHeight,
            "glyphs": glyphs,
        ]
    }

    static func outlineFromUnitPath(
        _ path: CGPath,
        name: String,
        unicode: Int,
        unitAdvance: CGFloat
    ) -> GlyphOutline {
        GlyphOutline(
            name: name,
            unicode: unicode,
            advance: advanceWidth(unit: unitAdvance),
            contours: contours(from: path)
        )
    }

    /// Paths already in UPM / y-up font space (from CTFont / CTLine).
    static func outlineFromFontPath(
        _ laid: InterlacUnicodeOutlines.LaidOut,
        name: String,
        unicode: Int
    ) -> GlyphOutline {
        GlyphOutline(
            name: name,
            unicode: unicode,
            advance: max(1, Int(laid.advance.rounded())),
            contours: contoursFromFontPath(laid.path)
        )
    }

    static func glyphOutline(for ch: Character) -> GlyphOutline {
        let path = InterlacAlphabet.inkPath(for: ch)
        let adv = advanceWidth(unit: InterlacAlphabet.advance(for: ch))
        return GlyphOutline(
            name: glyphName(ch),
            unicode: Int(ch.unicodeScalars.first?.value ?? 0),
            advance: adv,
            contours: contours(from: path)
        )
    }

    static func selfTest() -> String? {
        for ch in allCharacters() {
            let path = InterlacAlphabet.inkPath(for: ch)
            if path.isEmpty { return "font outline empty for \(ch)" }
            let box = path.boundingBoxOfPath
            if box.width < 0.05 || box.height < 0.05 {
                return "font outline degenerate for \(ch): \(box)"
            }
            let outline = glyphOutline(for: ch)
            if outline.contours.isEmpty { return "no contours for \(ch)" }
            if outline.advance < 100 { return "advance too small for \(ch)" }
        }
        let names = Set(allCharacters().map(glyphName))
        if names.count != 62 { return "glyph name collision" }

        let signs = Set(InterlacText.encodeTable.values)
        if signs.count != InterlacText.encodeTable.count {
            return "Unicode stand-ins are not unique"
        }
        if signs.contains(InterlacText.capitalBar) {
            return "capital bar collides with a letter sign"
        }
        let uni = unicodeOutlineJSON()["glyphs"] as? [[String: Any]] ?? []
        var mapped = Set<Int>()
        for g in uni {
            if let u = g["unicode"] as? Int { mapped.insert(u) }
            if let extras = g["also"] as? [Int] { extras.forEach { mapped.insert($0) } }
        }
        for sign in InterlacText.encodeTable.values {
            guard let v = sign.unicodeScalars.first.map({ Int($0.value) }), mapped.contains(v) else {
                return "Unicode font missing \(sign)"
            }
        }
        if !mapped.contains(0x2502) { return "Unicode font missing capital bar" }

        let officialA = glyphOutline(for: "a").contours
        let uniA = outlineFromFontPath(
            InterlacUnicodeOutlines.layout(forLatin: "a"),
            name: "a", unicode: 97
        )
        if officialA == uniA.contours {
            return "Unicode font still uses official Interlac outlines"
        }
        if uniA.contours.isEmpty {
            return "Unicode font empty outline for a"
        }
        let capitalT = InterlacUnicodeOutlines.layout(forLatin: "T")
        let lowerT = InterlacUnicodeOutlines.layout(forLatin: "t")
        if capitalT.advance < lowerT.advance + 80 {
            return "Unicode capital T is not bar + sign"
        }
        let w = InterlacUnicodeOutlines.layout(forLatin: "w")
        if w.path.isEmpty || w.path.boundingBoxOfPath.width < 10 {
            return "Unicode w (ꕕ) failed to trace"
        }
        return nil
    }

    // MARK: - Path → font space

    private static func toFont(_ p: CGPoint) -> (Int, Int) {
        let m = metrics
        let x = m.side + p.x * m.scale
        let y = (m.originY - p.y) * m.scale
        return (Int(x.rounded()), Int(y.rounded()))
    }

    private static func contours(from path: CGPath) -> [[ContourPoint]] {
        var contours: [[ContourPoint]] = []
        var current: [ContourPoint] = []

        path.applyWithBlock { elemPtr in
            let e = elemPtr.pointee
            switch e.type {
            case .moveToPoint:
                if !current.isEmpty { contours.append(current) }
                let (x, y) = toFont(e.points[0])
                current = [ContourPoint(x: x, y: y, op: "M")]
            case .addLineToPoint:
                let (x, y) = toFont(e.points[0])
                current.append(ContourPoint(x: x, y: y, op: "L"))
            case .addQuadCurveToPoint:
                let (cx, cy) = toFont(e.points[0])
                let (x, y) = toFont(e.points[1])
                current.append(ContourPoint(x: x, y: y, op: "Q", cx: cx, cy: cy))
            case .addCurveToPoint:
                let (c1x, c1y) = toFont(e.points[0])
                let (c2x, c2y) = toFont(e.points[1])
                let (x, y) = toFont(e.points[2])
                current.append(ContourPoint(x: x, y: y, op: "C", cx: c1x, cy: c1y, c2x: c2x, c2y: c2y))
            case .closeSubpath:
                current.append(ContourPoint(x: 0, y: 0, op: "Z"))
                if current.contains(where: { $0.op != "M" && $0.op != "Z" }) {
                    contours.append(current)
                }
                current = []
            @unknown default:
                break
            }
        }
        if current.contains(where: { $0.op != "M" && $0.op != "Z" }) {
            contours.append(current)
        }
        return contours
    }

    /// CTFont paths are already y-up in UPM. Do not apply the comic-glyph transform.
    private static func contoursFromFontPath(_ path: CGPath) -> [[ContourPoint]] {
        var contours: [[ContourPoint]] = []
        var current: [ContourPoint] = []

        func pt(_ p: CGPoint) -> (Int, Int) {
            (Int(p.x.rounded()), Int(p.y.rounded()))
        }

        path.applyWithBlock { elemPtr in
            let e = elemPtr.pointee
            switch e.type {
            case .moveToPoint:
                if !current.isEmpty { contours.append(current) }
                let (x, y) = pt(e.points[0])
                current = [ContourPoint(x: x, y: y, op: "M")]
            case .addLineToPoint:
                let (x, y) = pt(e.points[0])
                current.append(ContourPoint(x: x, y: y, op: "L"))
            case .addQuadCurveToPoint:
                let (cx, cy) = pt(e.points[0])
                let (x, y) = pt(e.points[1])
                current.append(ContourPoint(x: x, y: y, op: "Q", cx: cx, cy: cy))
            case .addCurveToPoint:
                let (c1x, c1y) = pt(e.points[0])
                let (c2x, c2y) = pt(e.points[1])
                let (x, y) = pt(e.points[2])
                current.append(ContourPoint(x: x, y: y, op: "C", cx: c1x, cy: c1y, c2x: c2x, c2y: c2y))
            case .closeSubpath:
                current.append(ContourPoint(x: 0, y: 0, op: "Z"))
                if current.contains(where: { $0.op != "M" && $0.op != "Z" }) {
                    contours.append(current)
                }
                current = []
            @unknown default:
                break
            }
        }
        if current.contains(where: { $0.op != "M" && $0.op != "Z" }) {
            contours.append(current)
        }
        return contours
    }

    private static func unicodeNotdef() -> GlyphOutline {
        let path = CGMutablePath()
        path.addRect(CGRect(x: 80, y: 0, width: 440, height: 700))
        path.addRect(CGRect(x: 140, y: 60, width: 320, height: 580))
        return GlyphOutline(
            name: ".notdef",
            unicode: 0,
            advance: 600,
            contours: contoursFromFontPath(path)
        )
    }

    private static func unicodePunctuationGlyphs() -> [GlyphOutline] {
        let pairs: [(String, Int, String)] = [
            ("period", 0x2E, "."),
            ("comma", 0x2C, ","),
            ("colon", 0x3A, ":"),
            ("semicolon", 0x3B, ";"),
            ("hyphen", 0x2D, "-"),
            ("endash", 0x2013, "–"),
            ("emdash", 0x2014, "—"),
            ("exclam", 0x21, "!"),
            ("question", 0x3F, "?"),
            ("parenleft", 0x28, "("),
            ("parenright", 0x29, ")"),
            ("quotedbl", 0x22, "\""),
            ("quotesingle", 0x27, "'"),
            ("ellipsis", 0x2026, "…"),
        ]
        return pairs.map { name, scalar, text in
            outlineFromFontPath(InterlacUnicodeOutlines.layout(text), name: name, unicode: scalar)
        }
    }

    static func uniName(_ ch: Character) -> String {
        let v = ch.unicodeScalars.first?.value ?? 0
        return String(format: "uni%04X", v)
    }

    static func glyphName(_ ch: Character) -> String {
        switch ch {
        case "0": return "zero"
        case "1": return "one"
        case "2": return "two"
        case "3": return "three"
        case "4": return "four"
        case "5": return "five"
        case "6": return "six"
        case "7": return "seven"
        case "8": return "eight"
        case "9": return "nine"
        default: return String(ch)
        }
    }

    // MARK: - Extra glyphs

    private static func emptyGlyphJSON(name: String, unicode: Int, advance: Int) -> [String: Any] {
        ["name": name, "unicode": unicode, "advance": advance, "contours": [] as [Any]]
    }

    private static func capitalBarOutline() -> GlyphOutline {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0.50, y: 0.18))
        p.addLine(to: CGPoint(x: 0.50, y: 0.82))
        let thick = p.copy(strokingWithWidth: 0.16, lineCap: .butt, lineJoin: .miter, miterLimit: 6)
        let ink = thick.copy(strokingWithWidth: 0.062, lineCap: .round, lineJoin: .round, miterLimit: 4)
        return GlyphOutline(
            name: "uni2502",
            unicode: 0x2502,
            advance: advanceWidth(unit: 0.38),
            contours: contours(from: ink)
        )
    }

    private static func notdefBox() -> GlyphOutline {
        let path = CGMutablePath()
        path.addRect(CGRect(x: 0.18, y: 0.22, width: 0.64, height: 0.56))
        path.addRect(CGRect(x: 0.28, y: 0.32, width: 0.44, height: 0.36))
        return GlyphOutline(name: ".notdef", unicode: 0, advance: advanceWidth(unit: 1.0), contours: contours(from: path))
    }

    private static func punctuationGlyphs() -> [GlyphOutline] {
        func stroke(_ build: (CGMutablePath) -> Void, width: CGFloat = 0.07, advance: CGFloat = 0.55) -> [[ContourPoint]] {
            let p = CGMutablePath()
            build(p)
            let ink = p.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4)
            return contours(from: ink)
        }
        func glyph(_ name: String, _ scalar: Int, advance: CGFloat, _ pts: [[ContourPoint]]) -> GlyphOutline {
            GlyphOutline(
                name: name,
                unicode: scalar,
                advance: advanceWidth(unit: advance),
                contours: pts
            )
        }

        var extras: [GlyphOutline] = []
        extras.append(glyph("period", 0x2E, advance: 0.42, stroke({
            $0.addEllipse(in: CGRect(x: 0.36, y: 0.62, width: 0.22, height: 0.22))
        }, width: 0.06)))
        extras.append(glyph("comma", 0x2C, advance: 0.42, stroke({
            $0.move(to: CGPoint(x: 0.48, y: 0.58))
            $0.addQuadCurve(to: CGPoint(x: 0.36, y: 0.82), control: CGPoint(x: 0.58, y: 0.74))
        }, width: 0.08)))
        extras.append(glyph("colon", 0x3A, advance: 0.42, stroke({
            $0.addEllipse(in: CGRect(x: 0.38, y: 0.28, width: 0.20, height: 0.20))
            $0.addEllipse(in: CGRect(x: 0.38, y: 0.58, width: 0.20, height: 0.20))
        }, width: 0.055)))
        extras.append(glyph("semicolon", 0x3B, advance: 0.42, stroke({
            $0.addEllipse(in: CGRect(x: 0.38, y: 0.26, width: 0.18, height: 0.18))
            $0.move(to: CGPoint(x: 0.48, y: 0.56))
            $0.addQuadCurve(to: CGPoint(x: 0.36, y: 0.80), control: CGPoint(x: 0.58, y: 0.72))
        }, width: 0.06)))
        extras.append(glyph("hyphen", 0x2D, advance: 0.55, stroke({
            $0.move(to: CGPoint(x: 0.22, y: 0.50))
            $0.addLine(to: CGPoint(x: 0.78, y: 0.50))
        }, width: 0.09)))
        extras.append(glyph("endash", 0x2013, advance: 0.70, stroke({
            $0.move(to: CGPoint(x: 0.16, y: 0.50))
            $0.addLine(to: CGPoint(x: 0.84, y: 0.50))
        }, width: 0.09)))
        extras.append(glyph("emdash", 0x2014, advance: 1.0, stroke({
            $0.move(to: CGPoint(x: 0.10, y: 0.50))
            $0.addLine(to: CGPoint(x: 0.90, y: 0.50))
        }, width: 0.09)))
        extras.append(glyph("exclam", 0x21, advance: 0.42, stroke({
            $0.move(to: CGPoint(x: 0.50, y: 0.18))
            $0.addLine(to: CGPoint(x: 0.50, y: 0.58))
            $0.addEllipse(in: CGRect(x: 0.38, y: 0.68, width: 0.24, height: 0.18))
        }, width: 0.07)))
        extras.append(glyph("question", 0x3F, advance: 0.62, stroke({
            $0.move(to: CGPoint(x: 0.28, y: 0.32))
            $0.addQuadCurve(to: CGPoint(x: 0.70, y: 0.32), control: CGPoint(x: 0.50, y: 0.10))
            $0.addQuadCurve(to: CGPoint(x: 0.50, y: 0.55), control: CGPoint(x: 0.72, y: 0.48))
            $0.addLine(to: CGPoint(x: 0.50, y: 0.62))
            $0.addEllipse(in: CGRect(x: 0.38, y: 0.72, width: 0.24, height: 0.16))
        }, width: 0.065)))
        extras.append(glyph("parenleft", 0x28, advance: 0.48, stroke({
            $0.addArc(center: CGPoint(x: 0.62, y: 0.50), radius: 0.28,
                      startAngle: .pi * 0.7, endAngle: .pi * 1.3, clockwise: false)
        }, width: 0.07)))
        extras.append(glyph("parenright", 0x29, advance: 0.48, stroke({
            $0.addArc(center: CGPoint(x: 0.38, y: 0.50), radius: 0.28,
                      startAngle: .pi * -0.3, endAngle: .pi * 0.3, clockwise: false)
        }, width: 0.07)))
        extras.append(glyph("quotedbl", 0x22, advance: 0.50, stroke({
            $0.move(to: CGPoint(x: 0.34, y: 0.22))
            $0.addLine(to: CGPoint(x: 0.34, y: 0.42))
            $0.move(to: CGPoint(x: 0.58, y: 0.22))
            $0.addLine(to: CGPoint(x: 0.58, y: 0.42))
        }, width: 0.07)))
        extras.append(glyph("quotesingle", 0x27, advance: 0.36, stroke({
            $0.move(to: CGPoint(x: 0.50, y: 0.20))
            $0.addLine(to: CGPoint(x: 0.50, y: 0.42))
        }, width: 0.07)))
        extras.append(glyph("ellipsis", 0x2026, advance: 0.90, stroke({
            $0.addEllipse(in: CGRect(x: 0.12, y: 0.64, width: 0.16, height: 0.16))
            $0.addEllipse(in: CGRect(x: 0.42, y: 0.64, width: 0.16, height: 0.16))
            $0.addEllipse(in: CGRect(x: 0.72, y: 0.64, width: 0.16, height: 0.16))
        }, width: 0.05)))
        return extras
    }

    // MARK: - Files

    private static func resolvedFontFiles() throws -> [URL] {
        func existing(in dir: URL) -> [URL] {
            packagedNames.compactMap { name in
                let url = dir.appendingPathComponent(name)
                return FileManager.default.isReadableFile(atPath: url.path) ? url : nil
            }
        }
        if let res = Bundle.main.resourceURL {
            let bundled = existing(in: res)
            if bundled.contains(where: { $0.lastPathComponent == ttfName }) {
                return bundled
            }
        }
        let built = existing(in: projectFontsDirectory())
        if built.contains(where: { $0.lastPathComponent == ttfName }) {
            return built
        }
        throw FontError.missingFont
    }

    static func projectFontsDirectory() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Fonts")
    }

    private static func preferredPython() -> URL {
        if let env = ProcessInfo.processInfo.environment["FONT_PYTHON"], !env.isEmpty {
            return URL(fileURLWithPath: env)
        }
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let venv = cwd.appendingPathComponent(".fontbuild/bin/python")
        if FileManager.default.isExecutableFile(atPath: venv.path) { return venv }
        return URL(fileURLWithPath: "/usr/bin/python3")
    }

    private static func locateBuildScript() -> URL {
        let cwd = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let candidates = [
            cwd.appendingPathComponent("Scripts/build-font.py"),
            Bundle.main.url(forResource: "build-font", withExtension: "py"),
        ]
        for url in candidates {
            if let url, FileManager.default.isReadableFile(atPath: url.path) { return url }
        }
        return cwd.appendingPathComponent("Scripts/build-font.py")
    }

    enum FontError: LocalizedError {
        case missingFont
        case buildFailed(String)
        case registerFailed(String)

        var errorDescription: String? {
            switch self {
            case .missingFont:
                return "Interlac font is not in the app bundle. Rebuild with ./build-app.sh"
            case .buildFailed(let s):
                return "Font build failed: \(s)"
            case .registerFailed(let s):
                return "Could not register font: \(s)"
            }
        }
    }
}

private extension InterlacFont.GlyphOutline {
    func asJSON() -> [String: Any] {
        let contourJSON: [[ [String: Any] ]] = contours.map { contour in
            contour.map { p in
                var d: [String: Any] = ["op": p.op, "x": p.x, "y": p.y]
                if let cx = p.cx { d["cx"] = cx }
                if let cy = p.cy { d["cy"] = cy }
                if let c2x = p.c2x { d["c2x"] = c2x }
                if let c2y = p.c2y { d["c2y"] = c2y }
                return d
            }
        }
        return [
            "name": name,
            "unicode": unicode,
            "advance": advance,
            "contours": contourJSON,
        ]
    }
}
