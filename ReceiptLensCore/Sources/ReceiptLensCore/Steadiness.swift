import Foundation

/// How alike two readings of the camera are, from 0 (nothing shared) to 1 (the same).
///
/// Text reading changes a little from frame to frame, so this compares pairs of neighboring
/// characters (bigrams) across the whole text rather than whole lines. Spaces are ignored.
public func textSimilarity(_ a: [String], _ b: [String]) -> Double {
    let first = bigrams(a)
    let second = bigrams(b)
    if first.isEmpty && second.isEmpty { return 1 }
    let shared = first.intersection(second).count
    let all = first.union(second).count
    return all == 0 ? 0 : Double(shared) / Double(all)
}

private func bigrams(_ lines: [String]) -> Set<String> {
    var result: Set<String> = []
    for line in lines {
        let characters = Array(normalize(line).filter { !$0.isWhitespace })
        guard characters.count > 1 else {
            if let only = characters.first { result.insert(String(only)) }
            continue
        }
        for index in 0..<(characters.count - 1) {
            result.insert(String(characters[index...index + 1]))
        }
    }
    return result
}

/// Decides when the camera has been on the same receipt long enough to lock the overlay (auto-hold).
public struct SteadinessTracker: Sendable {
    /// How alike two readings must be to count as the same receipt.
    public var threshold: Double
    /// How long the text must stay the same.
    public var holdAfter: TimeInterval

    private var previous: [String] = []
    private var steadySince: Date?

    public init(threshold: Double = 0.8, holdAfter: TimeInterval = 1.0) {
        self.threshold = threshold
        self.holdAfter = holdAfter
    }

    /// Feed each new reading. Returns true once the text has been steady for `holdAfter` seconds
    /// and looks like a receipt.
    public mutating func update(lines: [String], isReceipt: Bool, at time: Date) -> Bool {
        defer { previous = lines }
        guard isReceipt, !lines.isEmpty, textSimilarity(previous, lines) >= threshold else {
            steadySince = isReceipt && !lines.isEmpty ? time : nil
            return false
        }
        let since = steadySince ?? time
        steadySince = since
        return time.timeIntervalSince(since) >= holdAfter
    }

    public mutating func reset() {
        previous = []
        steadySince = nil
    }
}
