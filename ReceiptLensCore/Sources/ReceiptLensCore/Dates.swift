import Foundation

public struct ReceiptDate: Sendable, Equatable, Hashable {
    public var year: Int
    public var month: Int
    public var day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }
}

/// One date found in the text.
public struct DateCandidate: Sendable, Equatable {
    public var date: ReceiptDate
    /// Which line it was on (0 is the top of the receipt).
    public var lineIndex: Int
    /// Where it is in that line, after normalizing. Used for the yellow highlight.
    public var range: NSRange
    public var patternID: String
    /// True when the same line also shows a time such as 12:30.
    public var nextToTime: Bool
    /// That time, "12:30", when there is one.
    public var time: String?
    /// When a weekday such as (火) is printed right after the date: whether it agrees with the calendar.
    /// nil when no weekday is printed. A mismatch usually means a digit was misread.
    public var weekdayMatches: Bool?
}

public enum Confidence: String, Sendable {
    case high
    /// Show the date, but with the yellow "Check this" flag.
    case low
}

public struct DateResult: Sendable, Equatable {
    /// nil when no valid date was found.
    public var best: DateCandidate?
    public var confidence: Confidence
    public var candidates: [DateCandidate]
}

/// Finds the receipt date.
///
/// Patterns are tried in the order listed in the rules; a later match that overlaps an earlier one is
/// dropped (short_year also matches inside 2026/10/03). Dates that do not exist, are before their era,
/// or fall outside 2000 to next year are ignored. With several different dates, the one on a line with
/// a time wins; otherwise the top one is shown with low confidence.
public func readDate(lines: [String], rules: Rules, currentYear: Int) -> DateResult {
    let patterns = rules.dates.patterns.compactMap { pattern -> (DatePattern, NSRegularExpression)? in
        guard let regex = try? NSRegularExpression(pattern: pattern.regex) else { return nil }
        return (pattern, regex)
    }
    let timeRegex = try! NSRegularExpression(pattern: #"(?<!\d)([01]?\d|2[0-3]):[0-5]\d(?!\d)"#)

    var candidates: [DateCandidate] = []

    for (lineIndex, rawLine) in lines.enumerated() {
        let line = normalize(rawLine)
        let whole = NSRange(line.startIndex..., in: line)
        let timeMatch = timeRegex.firstMatch(in: line, range: whole)
        let time = timeMatch.flatMap { Range($0.range, in: line) }.map { String(line[$0]) }
        let nextToTime = time != nil
        var taken: [NSRange] = []

        for (pattern, regex) in patterns {
            for match in regex.matches(in: line, range: whole) {
                guard !taken.contains(where: { NSIntersectionRange($0, match.range).length > 0 }) else { continue }
                taken.append(match.range)
                let groups = (1..<match.numberOfRanges).map { index -> String in
                    guard let range = Range(match.range(at: index), in: line) else { return "" }
                    return String(line[range])
                }
                guard let date = makeDate(from: groups, eras: rules.dates.eras, currentYear: currentYear) else { continue }
                candidates.append(DateCandidate(date: date, lineIndex: lineIndex, range: match.range,
                                                patternID: pattern.id, nextToTime: nextToTime, time: time,
                                                weekdayMatches: checkWeekday(after: match.range, in: line, date: date)))
            }
        }
    }

    var distinct: [ReceiptDate] = []
    for candidate in candidates where !distinct.contains(candidate.date) {
        distinct.append(candidate.date)
    }

    let best: DateCandidate?
    var confidence: Confidence
    switch distinct.count {
    case 0:
        best = nil
        confidence = .low
    case 1:
        best = candidates[0]
        confidence = .high
    default:
        // 1. A date with a payment label (精算時刻, 発行 ...) wins.
        let paid = candidates.filter { hasLabel(rules.dates.paymentLabels, near: $0.lineIndex, in: lines, candidates: candidates) }
        // 2. Otherwise ignore entry times (入庫時刻 ...) unless nothing else is left.
        let notEntry = candidates.filter { !hasLabel(rules.dates.entryLabels, near: $0.lineIndex, in: lines, candidates: candidates) }
        let pool = notEntry.isEmpty ? candidates : notEntry
        let withTime = pool.filter(\.nextToTime)
        if Set(paid.map(\.date)).count == 1 {
            best = paid[0]
            confidence = .high
        } else if Set(pool.map(\.date)).count == 1 {
            best = pool[0]
            confidence = .high
        } else if Set(withTime.map(\.date)).count == 1 {
            // 3. Then the only date next to a time.
            best = withTime[0]
            confidence = .high
        } else {
            // 4. Still unclear: the top one, with the yellow "Check" flag.
            best = pool.min { $0.lineIndex < $1.lineIndex }
            confidence = .low
        }
    }
    if let best, rules.dates.patterns.first(where: { $0.id == best.patternID })?.lowConfidence == true {
        confidence = .low
    }
    // The printed weekday disagrees with the calendar: a digit was probably misread.
    if best?.weekdayMatches == false {
        confidence = .low
    }

    return DateResult(best: best, confidence: confidence, candidates: candidates)
}

/// Reads a weekday printed right after the date, such as 2026年10月 6日(火), and checks it against the calendar.
/// Returns nil when no weekday follows the date.
private func checkWeekday(after range: NSRange, in line: String, date: ReceiptDate) -> Bool? {
    let text = line as NSString
    let start = range.location + range.length
    guard start < text.length else { return nil }
    let rest = text.substring(from: start)
    // NFKC has already turned （火） into (火).
    guard let regex = try? NSRegularExpression(pattern: #"^\s*\(\s*([月火水木金土日])\s*\)"#),
          let match = regex.firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)),
          let dayRange = Range(match.range(at: 1), in: rest)
    else { return nil }

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    guard let day = calendar.date(from: DateComponents(year: date.year, month: date.month, day: date.day)) else { return nil }
    // Calendar weekday: 1 is Sunday.
    let names = ["日", "月", "火", "水", "木", "金", "土"]
    return names[calendar.component(.weekday, from: day) - 1] == String(rest[dayRange])
}

/// True when one of `labels` is on the date's line, or on the line just above when that line has no date itself.
private func hasLabel(_ labels: [String]?, near lineIndex: Int, in lines: [String], candidates: [DateCandidate]) -> Bool {
    guard let labels, !labels.isEmpty else { return false }
    func contains(_ index: Int) -> Bool {
        let line = normalize(lines[index])
        return labels.contains { line.contains(normalize($0)) }
    }
    if contains(lineIndex) { return true }
    let above = lineIndex - 1
    return above >= 0 && !candidates.contains { $0.lineIndex == above } && contains(above)
}

/// Turns captured groups into a date. Three groups are year, month, day (a 2-digit year means 20YY).
/// Four groups are era (name or letter), year in that era (元 means 1), month, day.
func makeDate(from groups: [String], eras: [Era], currentYear: Int) -> ReceiptDate? {
    var year: Int
    let month: Int
    let day: Int
    var era: Era?

    switch groups.count {
    case 3:
        guard let y = Int(groups[0]), let m = Int(groups[1]), let d = Int(groups[2]) else { return nil }
        year = groups[0].count <= 2 ? 2000 + y : y
        month = m
        day = d
    case 4:
        guard let found = eras.first(where: { $0.name == groups[0] || $0.abbrev.caseInsensitiveCompare(groups[0]) == .orderedSame }),
              let eraYear = groups[1] == "元" ? 1 : Int(groups[1]),
              let m = Int(groups[2]), let d = Int(groups[3])
        else { return nil }
        era = found
        year = eraYear + found.addToYear
        month = m
        day = d
    default:
        return nil
    }

    guard (2000...currentYear + 1).contains(year), isRealDate(year: year, month: month, day: day) else { return nil }
    let date = ReceiptDate(year: year, month: month, day: day)
    if let era, let start = parseISODate(era.starts), date < start { return nil }
    return date
}

private func isRealDate(year: Int, month: Int, day: Int) -> Bool {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    let components = DateComponents(year: year, month: month, day: day)
    return components.isValidDate(in: calendar)
}

private func parseISODate(_ text: String) -> ReceiptDate? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return ReceiptDate(year: parts[0], month: parts[1], day: parts[2])
}

extension ReceiptDate: Comparable {
    public static func < (lhs: ReceiptDate, rhs: ReceiptDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}
