import Foundation

/// One line put into English with the receipt glossary.
public struct LineTranslation: Sendable, Equatable {
    /// The line as read (normalized).
    public var original: String
    /// Glossary words replaced by English; prices, numbers and Latin text kept as they are.
    public var english: String
    /// True when Japanese the glossary does not know is left in `english`.
    /// On iOS 16 and 17 those lines get the yellow flag; on iOS 18 Apple Translation can fill them in.
    public var hasUnknownJapanese: Bool
    public var glossaryMatches: [GlossaryMatch]
}

/// Replaces each glossary word in the line with its English, longest words first.
public func translateLine(_ line: String, glossary: Glossary) -> LineTranslation {
    let normalized = normalize(line)
    let matches = glossaryMatches(in: normalized, glossary: glossary)

    var english = ""
    var cursor = 0
    let text = normalized as NSString
    for match in matches {
        english += text.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
        english += " \(match.entry.en) "
        cursor = match.range.location + match.range.length
    }
    english += text.substring(from: cursor)
    english = english.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")

    return LineTranslation(
        original: normalized,
        english: english,
        hasUnknownJapanese: containsJapanese(english),
        glossaryMatches: matches
    )
}

/// Hiragana, katakana or kanji anywhere in the text.
public func containsJapanese(_ text: String) -> Bool {
    text.unicodeScalars.contains { scalar in
        switch scalar.value {
        case 0x3040...0x30FF, // hiragana and katakana
             0x3400...0x4DBF, // kanji extension A
             0x4E00...0x9FFF, // common kanji
             0x3005, // 々
             0xFF66...0xFF9F: // half-width katakana
            true
        default:
            false
        }
    }
}
