import Foundation

public struct StoreName: Sendable, Equatable {
    /// As printed (normalized).
    public var name: String
    /// How to say it in Latin letters, only when the name is all kana (ローソン becomes "rōson").
    /// Kanji readings cannot be worked out reliably on the phone, so they get none.
    public var romaji: String?
    public var lineIndex: Int
    /// False when no company marker was found and the top line was used: the screen shows "Check".
    public var confident: Bool
}

/// Finds the shop or company name for the summary card. Never certain unless a marker such as 株式会社 or 店 is printed.
public func readStoreName(lines: [String], rules: Rules, date: DateResult) -> StoreName? {
    let normalized = lines.map(normalize)
    let price = try? NSRegularExpression(pattern: rules.receipt.priceRegex)
    let dateLines = Set(date.candidates.map(\.lineIndex))

    func isCandidate(_ index: Int) -> Bool {
        let line = normalized[index].trimmingCharacters(in: .whitespaces)
        guard line.count >= 2, !dateLines.contains(index) else { return false }
        if rules.store.skip.contains(where: { line.range(of: normalize($0), options: .caseInsensitive) != nil }) { return false }
        if let price, price.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil { return false }
        // Only numbers and symbols, such as a phone number or a receipt number.
        if !line.contains(where: { $0.isLetter }) { return false }
        // Payment words and receipt words such as 合計 are not names.
        let words = rules.payment.values.flatMap { $0.keywords.map(\.text) } + rules.receipt.keywords
        if words.contains(where: { line.range(of: normalize($0), options: .caseInsensitive) != nil }) { return false }
        return true
    }

    let candidates = normalized.indices.filter(isCandidate)
    if let marked = candidates.first(where: { index in
        rules.store.markers.contains { normalized[index].contains(normalize($0)) }
    }) {
        return makeStoreName(normalized[marked], lineIndex: marked, confident: true)
    }
    // No marker: the shop name is usually printed at the top, above the date, but say so.
    let limit = min(5, date.candidates.map(\.lineIndex).min() ?? 5)
    if let top = candidates.first(where: { $0 < limit }) {
        return makeStoreName(normalized[top], lineIndex: top, confident: false)
    }
    return nil
}

private func makeStoreName(_ line: String, lineIndex: Int, confident: Bool) -> StoreName {
    let name = line.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    return StoreName(name: name, romaji: romajiIfKana(name), lineIndex: lineIndex, confident: confident)
}

/// Latin letters for text written only in kana (and Latin, digits, spaces). nil if there is any kanji.
public func romajiIfKana(_ text: String) -> String? {
    let hasKana = text.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) }
    let hasKanji = text.unicodeScalars.contains { (0x3400...0x4DBF).contains($0.value) || (0x4E00...0x9FFF).contains($0.value) || $0.value == 0x3005 }
    guard hasKana, !hasKanji else { return nil }
    return text.applyingTransform(.toLatin, reverse: false)
}
