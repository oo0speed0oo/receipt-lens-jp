import Foundation

/// Unicode NFKC: full-width letters and digits (ＶＩＳＡ, ２０２６) become normal ones,
/// and half-width katakana become full-width, so the rules match either way.
public func normalize(_ line: String) -> String {
    line.precomposedStringWithCompatibilityMapping
}

/// One place a phrase was found in a line.
struct Hit<Tag> {
    var range: Range<String.Index>
    var tag: Tag
}

/// Every place `phrase` appears in `line`, ignoring Latin case.
/// With `wholeWord`, the phrase must not touch another Latin letter or digit, so "iD" does not match inside "Paid".
func occurrences(of phrase: String, in line: String, wholeWord: Bool) -> [Range<String.Index>] {
    guard !phrase.isEmpty else { return [] }
    var found: [Range<String.Index>] = []
    var searchStart = line.startIndex
    while let range = line.range(of: phrase, options: [.caseInsensitive], range: searchStart..<line.endIndex) {
        if !wholeWord || isWordBoundary(before: range.lowerBound, in: line) && isWordBoundary(after: range.upperBound, in: line) {
            found.append(range)
        }
        searchStart = line.index(after: range.lowerBound)
    }
    return found
}

private func isASCIIAlphanumeric(_ character: Character) -> Bool {
    character.isASCII && (character.isLetter || character.isNumber)
}

private func isWordBoundary(before index: String.Index, in line: String) -> Bool {
    index == line.startIndex || !isASCIIAlphanumeric(line[line.index(before: index)])
}

private func isWordBoundary(after index: String.Index, in line: String) -> Bool {
    index == line.endIndex || !isASCIIAlphanumeric(line[index])
}

/// Keeps the longest hits and drops any shorter hit that overlaps one already kept,
/// so クレジットカード counts once, not also as クレジット and カード.
func longestNonOverlapping<Tag>(_ hits: [Hit<Tag>], in line: String) -> [Hit<Tag>] {
    let byLength = hits.sorted {
        line.distance(from: $0.range.lowerBound, to: $0.range.upperBound) >
            line.distance(from: $1.range.lowerBound, to: $1.range.upperBound)
    }
    var kept: [Hit<Tag>] = []
    for hit in byLength where !kept.contains(where: { $0.range.overlaps(hit.range) }) {
        kept.append(hit)
    }
    return kept.sorted { $0.range.lowerBound < $1.range.lowerBound }
}
