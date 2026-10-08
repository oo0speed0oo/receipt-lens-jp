import Foundation

public struct CategoryResult: Sendable, Equatable {
    /// Every category found, in the order of the rules file.
    public var found: [CategoryRule]
    /// True when two or more categories are found: the screen shows "Mixed" at the bottom.
    public var isMixed: Bool { found.count > 1 }
}

/// A category is found when any of its keywords appears in any line.
public func readCategories(lines: [String], rules: Rules) -> CategoryResult {
    let normalized = lines.map(normalize)
    let found = rules.categories.filter { category in
        category.keywords.contains { keyword in
            let text = normalize(keyword)
            return normalized.contains { $0.range(of: text, options: .caseInsensitive) != nil }
        }
    }
    return CategoryResult(found: found)
}

/// A glossary word found in a line.
public struct GlossaryMatch: Sendable, Equatable {
    public var entry: GlossaryEntry
    /// Where it is in the normalized line.
    public var range: NSRange
}

/// Glossary words in one line, longest first where they overlap (領収書 before 領収).
public func glossaryMatches(in line: String, glossary: Glossary) -> [GlossaryMatch] {
    let line = normalize(line)
    var hits: [Hit<GlossaryEntry>] = []
    for entry in glossary.entries {
        for range in occurrences(of: normalize(entry.jp), in: line, wholeWord: false) {
            hits.append(Hit(range: range, tag: entry))
        }
    }
    return longestNonOverlapping(hits, in: line).map { GlossaryMatch(entry: $0.tag, range: NSRange($0.range, in: line)) }
}

public struct ReceiptResult: Sendable, Equatable {
    public var payment: PaymentResult
    public var date: DateResult
    public var categories: CategoryResult
}

/// Reads lines of recognized receipt text, top to bottom, into a result.
public func readReceipt(lines: [String], rules: Rules, currentYear: Int) -> ReceiptResult {
    ReceiptResult(
        payment: readPayment(lines: lines, rules: rules),
        date: readDate(lines: lines, rules: rules, currentYear: currentYear),
        categories: readCategories(lines: lines, rules: rules)
    )
}
