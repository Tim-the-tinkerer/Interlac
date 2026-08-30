import Foundation

/// Interlac as plain text.
///
/// Official glyphs are not in Unicode. This codec uses one distinctive
/// geometric character per letter/digit so a `.txt` file still *reads* as
/// Interlac in any editor. Capitals are the lowercase sign with a leading
/// bar (`│`), matching the published script. Punctuation is unchanged.
///
/// The mapping is 1:1 and reversible, so an exported file can be imported
/// back to English.
enum InterlacText {
    /// Published capital mark: a vertical bar to the left of the base glyph.
    static let capitalBar: Character = "│"

    /// Lowercase letters and digits → a unique Unicode stand-in.
    /// Chosen to echo the official chart (T, backwards E, bowl, 7, Φ, L,
    /// arrowhead, π, power-button, D-bowl, step, inverted triangles, hourglass,
    /// slash; circle / stacked circles / up-triangle for numbers).
    static let encodeTable: [Character: Character] = [
        "a": "ʔ", "b": "⊤", "c": "Ǝ", "d": "ɔ", "e": "⌝",
        "f": "⌐", "g": "Φ", "h": "└", "i": "▯", "j": "◀",
        "k": "▮", "l": "⌞", "m": "π", "n": "┬", "o": "⏻",
        "p": "◗", "q": "⊂", "r": "ᒧ", "s": "↯", "t": "┳",
        "u": "∇", "v": "▽", "w": "ꕕ", "x": "⧗", "y": "ꖶ",
        "z": "⧸",
        "1": "○", "2": "⚇", "3": "∴", "4": "◣", "5": "▰",
        "6": "⏣", "7": "⌂", "8": "☰", "9": "△", "0": "☉",
    ]

    static let decodeTable: [Character: Character] = {
        var map: [Character: Character] = [:]
        for (latin, sign) in encodeTable {
            map[sign] = latin
        }
        return map
    }()

    static func encode(_ document: InterlacDocument) -> String {
        encode(document.source)
    }

    static func encode(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count + text.count / 8)
        for ch in text {
            if ch.isASCII, ch.isLetter {
                let lower = Character(ch.lowercased())
                guard let sign = encodeTable[lower] else {
                    out.append(ch)
                    continue
                }
                if ch.isUppercase {
                    out.append(capitalBar)
                }
                out.append(sign)
            } else if let sign = encodeTable[ch] {
                out.append(sign)
            } else {
                out.append(ch)
            }
        }
        return out
    }

    static func decode(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch == capitalBar, i + 1 < chars.count, let base = decodeTable[chars[i + 1]] {
                out.append(Character(base.uppercased()))
                i += 2
                continue
            }
            if let latin = decodeTable[ch] {
                out.append(latin)
                i += 1
                continue
            }
            out.append(ch)
            i += 1
        }
        return out
    }

    /// True when the text is mostly Interlac stand-ins, not ordinary English.
    static func looksLikeInterlac(_ text: String) -> Bool {
        var signs = 0
        var letters = 0
        for ch in text {
            if decodeTable[ch] != nil || ch == capitalBar {
                signs += 1
            } else if ch.isLetter {
                letters += 1
            }
        }
        let meaningful = signs + letters
        guard meaningful > 0 else { return false }
        return Double(signs) / Double(meaningful) >= 0.5
    }

    static func selfTest() -> String? {
        let samples = [
            "The United Planets",
            "Earth, 2976.",
            "Hello, UP-30! 42\nYes.",
            "abcdefghijklmnopqrstuvwxyz",
            "ABCDEFGHIJKLMNOPQRSTUVWXYZ",
            "1234567890",
            "A-B, C.",
            "café",
        ]
        for sample in samples {
            let encoded = encode(sample)
            let decoded = decode(encoded)
            if decoded != sample {
                return "text round-trip failed for \(sample.debugDescription) → \(encoded) → \(decoded.debugDescription)"
            }
        }

        let signs = Set(encodeTable.values)
        if signs.count != encodeTable.count {
            return "Unicode stand-ins are not unique"
        }
        if encodeTable[Character("a")] == nil { return "missing a" }
        if decodeTable["│"] != nil { return "capital bar must not be a base sign" }

        let encodedHello = encode("Hello")
        if !looksLikeInterlac(encodedHello) { return "encoded Hello should look like Interlac" }
        if looksLikeInterlac("Hello") { return "plain Hello should not look like Interlac" }

        if encode("") != "" || decode("") != "" { return "empty text codec" }
        return nil
    }
}
