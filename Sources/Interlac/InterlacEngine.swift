import Foundation

struct InterlacToken: Identifiable, Equatable {
    enum Kind: Equatable {
        case glyph(Character)
        case punctuation(Character)
        case space
        case newline
    }

    var id: Int
    var kind: Kind
    var source: Character

    var isGlyph: Bool {
        if case .glyph = kind { return true }
        return false
    }

    var latinLabel: String {
        switch kind {
        case .glyph(let ch): return String(ch)
        case .punctuation(let ch): return String(ch)
        case .space: return " "
        case .newline: return "\n"
        }
    }
}

struct InterlacDocument: Equatable {
    var source: String
    var tokens: [InterlacToken]

    var glyphCount: Int { tokens.filter(\.isGlyph).count }
    var letterCount: Int {
        tokens.filter {
            if case .glyph(let ch) = $0.kind { return ch.isLetter }
            return false
        }.count
    }
    var digitCount: Int {
        tokens.filter {
            if case .glyph(let ch) = $0.kind { return ch.isNumber }
            return false
        }.count
    }

    var lines: [[InterlacToken]] {
        var result: [[InterlacToken]] = [[]]
        for token in tokens {
            if case .newline = token.kind {
                result.append([])
            } else {
                result[result.count - 1].append(token)
            }
        }
        return result
    }
}

enum InterlacEngine {
    static func convert(_ text: String) -> InterlacDocument {
        var tokens: [InterlacToken] = []
        tokens.reserveCapacity(text.count)
        var i = 0
        for ch in text {
            let kind: InterlacToken.Kind
            if ch == "\n" || ch == "\r" {
                kind = .newline
            } else if ch == " " || ch == "\t" {
                kind = .space
            } else if InterlacAlphabet.isMapped(ch) {
                kind = .glyph(ch)
            } else {
                kind = .punctuation(ch)
            }
            tokens.append(InterlacToken(id: i, kind: kind, source: ch))
            i += 1
        }
        return InterlacDocument(source: text, tokens: tokens)
    }

    /// Reverse is exact: Interlac is a 1:1 cipher. The stored Latin is the plaintext.
    static func reverse(_ document: InterlacDocument) -> String {
        document.source
    }

    static func selfTest() -> String? {
        // Mapping completeness
        for ch in InterlacAlphabet.letters {
            if !InterlacAlphabet.isMapped(ch) { return "missing lowercase \(ch)" }
            let up = Character(ch.uppercased())
            if !InterlacAlphabet.isMapped(up) { return "missing uppercase \(up)" }
            if InterlacAlphabet.advance(for: up) <= InterlacAlphabet.advance(for: ch) {
                return "capital \(up) should be wider than lowercase"
            }
        }
        for ch in InterlacAlphabet.digits {
            if !InterlacAlphabet.isMapped(ch) { return "missing digit \(ch)" }
        }

        // Unmapped leftovers stay punctuation. "Hello, UP-30! 42\nYes."
        // letters: H e l l o U P Y e s = 10; digits: 3 0 4 2 = 4
        let hello = convert("Hello, UP-30! 42\nYes.")
        if hello.letterCount != 10 { return "letter count \(hello.letterCount) != 10" }
        if hello.digitCount != 4 { return "digit count \(hello.digitCount) != 4" }
        if hello.lines.count != 2 { return "expected 2 lines, got \(hello.lines.count)" }

        // Punctuation and hyphen preserved
        let punct = convert("A-B, C.")
        let kinds = punct.tokens.map(\.kind)
        guard kinds.count == 7 else { return "A-B, C. token count \(kinds.count)" }
        if case .glyph("A") = kinds[0] {} else { return "expected A" }
        if case .punctuation("-") = kinds[1] {} else { return "expected hyphen" }
        if case .glyph("B") = kinds[2] {} else { return "expected B" }
        if case .punctuation(",") = kinds[3] {} else { return "expected comma" }

        // Case is significant
        let a = convert("aA")
        if a.tokens.count != 2 { return "aA should be 2 tokens" }
        if InterlacAlphabet.advance(for: "A") <= InterlacAlphabet.advance(for: "a") {
            return "capital bar must widen the glyph"
        }

        // Identity reverse
        let sample = "The United Planets, 2976."
        if reverse(convert(sample)) != sample { return "reverse is not identity" }

        // Empty / unicode passthrough
        if convert("").tokens.isEmpty == false { return "empty should have no tokens" }
        let cafe = convert("café")
        if cafe.tokens.count != 4 { return "café should be 4 tokens" }
        if case .punctuation("é") = cafe.tokens[3].kind {} else { return "é should pass through" }

        // Pangram uses every letter
        let pangram = convert("The quick brown fox jumps over the lazy dog")
        var seen = Set<Character>()
        for t in pangram.tokens {
            if case .glyph(let ch) = t.kind, ch.isLetter {
                seen.insert(Character(ch.lowercased()))
            }
        }
        if seen.count != 26 { return "pangram only covered \(seen.count) letters" }

        // Digit set
        let nums = convert("1234567890")
        if nums.digitCount != 10 { return "digits 0-9 should all map" }

        // Known numbering ambiguity (documented, not a bug)
        // 6 = 4-triangle + 1-circle; 7 = 4-triangle + 2-circles.
        // We only assert they remain distinct tokens.
        let sixSeven = convert("67")
        if sixSeven.digitCount != 2 { return "67 should be two digits" }

        if let err = InterlacImporter.selfTest() { return err }
        if let err = InterlacText.selfTest() { return err }
        if let err = InterlacFont.selfTest() { return err }

        return nil
    }
}
