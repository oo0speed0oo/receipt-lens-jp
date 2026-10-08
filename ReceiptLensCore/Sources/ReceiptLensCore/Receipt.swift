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
    /// How many kinds of receipt signal were found: a date, a payment word, a receipt word, a price.
    public var receiptSignals: Int
    public var isReceipt: Bool
    /// The shop or company name for the summary card.
    public var store: StoreName?

    /// The banner to show: gray when it does not look like a receipt, otherwise the payment color.
    public var banner: Banner { isReceipt ? payment.banner : .gray }
}

/// Counts the kinds of receipt signal in the text. Each kind counts once.
func countReceiptSignals(lines: [String], payment: PaymentResult, date: DateResult, rules: Rules) -> Int {
    let normalized = lines.map(normalize)
    var count = 0
    if date.best != nil { count += 1 }
    if !payment.scores.isEmpty { count += 1 }
    let hasKeyword = rules.receipt.keywords.contains { keyword in
        normalized.contains { $0.range(of: normalize(keyword), options: .caseInsensitive) != nil }
    }
    if hasKeyword { count += 1 }
    if let price = try? NSRegularExpression(pattern: rules.receipt.priceRegex),
       normalized.contains(where: { price.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }) {
        count += 1
    }
    return count
}

/// Reads lines of recognized receipt text, top to bottom, into a result.
public func readReceipt(lines: [String], rules: Rules, currentYear: Int) -> ReceiptResult {
    let payment = readPayment(lines: lines, rules: rules)
    let date = readDate(lines: lines, rules: rules, currentYear: currentYear)
    let signals = countReceiptSignals(lines: lines, payment: payment, date: date, rules: rules)
    let store = readStoreName(lines: lines, rules: rules, date: date)
    // The shop's own name is not what was bought: 渋谷駅前店 is not Transportation.
    var categoryLines = lines
    if let store, store.confident { categoryLines.remove(at: store.lineIndex) }
    return ReceiptResult(
        payment: payment,
        date: date,
        categories: readCategories(lines: categoryLines, rules: rules),
        receiptSignals: signals,
        isReceipt: signals >= rules.receipt.minSignals,
        store: store
    )
}
