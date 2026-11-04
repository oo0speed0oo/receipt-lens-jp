import Foundation

/// The contents of config/rules.json. Fields the code does not use (notes, examples) are ignored.
public struct Rules: Decodable, Sendable {
    public var version: Int
    public var minScore: Int
    /// Cash and card need at least this many different keywords (CLAUDE.md rule 5).
    public var minSignalsCashCard: Int
    public var payment: [PaymentMethod: PaymentRule]
    public var cardBrands: [String]
    public var categories: [CategoryRule]
    public var dates: DateRules
    public var receipt: ReceiptRules
    public var store: StoreRules

    public static func load(from data: Data) throws -> Rules {
        try JSONDecoder().decode(Rules.self, from: data)
    }

    enum CodingKeys: String, CodingKey {
        case version, minScore, minSignalsCashCard, payment, cardBrands, categories, dates, receipt, store
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        minScore = try container.decode(Int.self, forKey: .minScore)
        minSignalsCashCard = try container.decode(Int.self, forKey: .minSignalsCashCard)
        cardBrands = try container.decode([String].self, forKey: .cardBrands)
        categories = try container.decode([CategoryRule].self, forKey: .categories)
        dates = try container.decode(DateRules.self, forKey: .dates)
        receipt = try container.decode(ReceiptRules.self, forKey: .receipt)
        store = try container.decode(StoreRules.self, forKey: .store)
        // JSON object keys are strings ("cash", "card", "other"); unknown ones are an error so typos are caught.
        let raw = try container.decode([String: PaymentRule].self, forKey: .payment)
        var payment: [PaymentMethod: PaymentRule] = [:]
        for (key, rule) in raw {
            guard let method = PaymentMethod(rawValue: key) else {
                throw DecodingError.dataCorruptedError(forKey: .payment, in: container,
                                                       debugDescription: "Unknown payment method \"\(key)\"")
            }
            payment[method] = rule
        }
        self.payment = payment
    }
}

public enum PaymentMethod: String, Sendable, CaseIterable {
    case cash, card, other
}

public struct PaymentRule: Decodable, Sendable {
    public var label: String
    public var color: String
    public var keywords: [Keyword]
}

public struct Keyword: Decodable, Sendable, Hashable {
    public var text: String
    public var weight: Int
    public var wholeWord: Bool?
}

public struct CategoryRule: Decodable, Sendable, Hashable {
    public var id: String
    public var label: String
    public var keywords: [String]
    public var tip: Tip?
}

/// A short tax tip for learning. General information only: it never calculates tax (CLAUDE.md rule 6).
public struct Tip: Decodable, Sendable, Hashable {
    public var text: String
    /// Official pages that were opened when the tip was written.
    public var sources: [TipSource]
    /// "YYYY-MM-DD", when the sources were last opened and checked.
    public var lastChecked: String
    /// False until the accountant has reviewed the tip.
    public var reviewedByAccountant: Bool
}

public struct TipSource: Decodable, Sendable, Hashable {
    public var title: String
    public var url: String
}

public struct DateRules: Decodable, Sendable {
    public var eras: [Era]
    public var patterns: [DatePattern]
    /// Words that mark the payment date, such as 精算時刻. Optional in older rules files.
    public var paymentLabels: [String]?
    /// Words that mark an entry time on parking receipts, such as 入庫時刻.
    public var entryLabels: [String]?
}

public struct Era: Decodable, Sendable {
    public var name: String
    public var abbrev: String
    public var addToYear: Int
    /// First day of the era, "YYYY-MM-DD".
    public var starts: String
}

public struct DatePattern: Decodable, Sendable {
    public var id: String
    public var regex: String
    public var lowConfidence: Bool?
}

/// What makes text look like a receipt (the gray "Not a receipt" banner otherwise).
public struct ReceiptRules: Decodable, Sendable {
    public var minSignals: Int
    public var keywords: [String]
    public var priceRegex: String
}

/// How the company name for the summary card is found.
public struct StoreRules: Decodable, Sendable {
    public var markers: [String]
    public var skip: [String]
}

/// The contents of config/glossary.json.
public struct Glossary: Decodable, Sendable {
    public var version: Int
    public var entries: [GlossaryEntry]

    public static func load(from data: Data) throws -> Glossary {
        try JSONDecoder().decode(Glossary.self, from: data)
    }
}

public struct GlossaryEntry: Decodable, Sendable, Hashable {
    public var jp: String
    public var reading: String
    public var en: String
}
