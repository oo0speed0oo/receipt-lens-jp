import Foundation

public enum Banner: String, Sendable {
    /// Credit card.
    case blue
    /// Cash.
    case red
    /// Other payment: Suica, PayPay and similar.
    case green
    /// Check this: unsure, nothing clear found, or a conflict.
    case yellow
    /// Not a receipt (decided in Step 5).
    case gray
}

public struct PaymentResult: Sendable, Equatable {
    /// nil when the banner is yellow.
    public var method: PaymentMethod?
    public var banner: Banner
    /// Shown on a blue banner when a brand from `cardBrands` is printed.
    public var cardBrand: String?
    public var scores: [PaymentMethod: Int]
    /// The different keywords found for each method.
    public var signals: [PaymentMethod: [String]]
}

/// Scores each payment method from its keywords.
///
/// A method qualifies when its total weight reaches `minScore`; cash and card must also have at least
/// `minSignalsCashCard` different keywords. Exactly one qualifying method gives its color.
/// None, or more than one, gives yellow: never guess (CLAUDE.md rule 5).
public func readPayment(lines: [String], rules: Rules) -> PaymentResult {
    var signals: [PaymentMethod: Set<Keyword>] = [:]

    for line in lines.map(normalize) {
        var hits: [Hit<(PaymentMethod, Keyword)>] = []
        for (method, rule) in rules.payment {
            for keyword in rule.keywords {
                let text = normalize(keyword.text)
                for range in occurrences(of: text, in: line, wholeWord: keyword.wholeWord ?? false) {
                    hits.append(Hit(range: range, tag: (method, keyword)))
                }
            }
        }
        for hit in longestNonOverlapping(hits, in: line) {
            signals[hit.tag.0, default: []].insert(hit.tag.1)
        }
    }

    // Each different keyword counts once, however many times it is printed.
    var scores: [PaymentMethod: Int] = [:]
    for (method, keywords) in signals {
        scores[method] = keywords.reduce(0) { $0 + $1.weight }
    }

    let qualifying = PaymentMethod.allCases.filter { method in
        let score = scores[method] ?? 0
        let count = signals[method]?.count ?? 0
        let needed = method == .other ? 1 : rules.minSignalsCashCard
        return score >= rules.minScore && count >= needed
    }

    let method = qualifying.count == 1 ? qualifying[0] : nil
    let banner: Banner = switch method {
    case .card: .blue
    case .cash: .red
    case .other: .green
    case nil: .yellow
    }

    var cardBrand: String?
    if method == .card {
        let normalized = lines.map(normalize)
        cardBrand = rules.cardBrands.first { brand in
            normalized.contains { !occurrences(of: normalize(brand), in: $0, wholeWord: true).isEmpty }
        }
    }

    return PaymentResult(
        method: method,
        banner: banner,
        cardBrand: cardBrand,
        scores: scores,
        signals: signals.mapValues { $0.map(\.text).sorted() }
    )
}
