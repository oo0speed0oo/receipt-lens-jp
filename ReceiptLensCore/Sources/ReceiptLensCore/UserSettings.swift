import Foundation

/// The owner's own edits, stored on the phone and exported or imported as JSON.
/// The built-in rules and glossary stay as shipped; these are applied on top (see `applying`).
/// Only settings live here: never receipt text or photos (CLAUDE.md rule 2).
public struct UserSettings: Codable, Sendable, Equatable {
    public var version: Int = 1
    public var words: [WordRule] = []
    /// Built-in words the owner turned off, as `WordKey.id` strings.
    public var disabledDefaults: Set<String> = []
    public var cardNicknames: [CardNickname] = []
    /// The owner's study list: underlined in purple on scans, and the source of the quiz.
    public var studyWords: [StudyWord] = []
    /// Show every line of the receipt on the scan screen. Off by default so the receipt stays visible.
    public var showAllLines = false

    public init() {}

    public static func load(from data: Data) throws -> UserSettings {
        let settings = try JSONDecoder().decode(UserSettings.self, from: data)
        for nickname in settings.cardNicknames where !CardNickname.isValidLast4(nickname.last4) {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription:
                "Card nickname \"\(nickname.nickname)\" must have exactly 4 digits"))
        }
        return settings
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    // Missing fields in an older or hand-edited file fall back to empty.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        words = try container.decodeIfPresent([WordRule].self, forKey: .words) ?? []
        disabledDefaults = try container.decodeIfPresent(Set<String>.self, forKey: .disabledDefaults) ?? []
        cardNicknames = try container.decodeIfPresent([CardNickname].self, forKey: .cardNicknames) ?? []
        studyWords = try container.decodeIfPresent([StudyWord].self, forKey: .studyWords) ?? []
        showAllLines = try container.decodeIfPresent(Bool.self, forKey: .showAllLines) ?? false
    }
}

/// A word the owner added. It can mean a payment method, a category, an English meaning, or several.
public struct WordRule: Codable, Sendable, Equatable, Identifiable {
    public var id = UUID()
    public var text: String
    public var payment: PaymentMethod?
    /// Strong words count 2, weak ones 1 (see rules.json notes).
    public var strong: Bool = true
    public var categoryID: String?
    public var english: String?

    public init(text: String, payment: PaymentMethod? = nil, strong: Bool = true, categoryID: String? = nil, english: String? = nil) {
        self.text = text
        self.payment = payment
        self.strong = strong
        self.categoryID = categoryID
        self.english = english
    }
}

extension PaymentMethod: Codable {}

/// A name for one of the team's cards, matched by brand and the last 4 digits printed on the receipt.
/// Only the last 4 digits are ever stored, never a full card number.
public struct CardNickname: Codable, Sendable, Equatable, Identifiable {
    public var id = UUID()
    /// One of `cardBrands` in the rules, or nil for any brand.
    public var brand: String?
    public var last4: String
    public var nickname: String

    public init(brand: String?, last4: String, nickname: String) {
        self.brand = brand
        self.last4 = last4
        self.nickname = nickname
    }

    public static func isValidLast4(_ text: String) -> Bool {
        text.count == 4 && text.allSatisfy { $0.isASCII && $0.isNumber }
    }
}

/// A word the owner is learning.
public struct StudyWord: Codable, Sendable, Equatable, Identifiable {
    public var id = UUID()
    public var jp: String
    public var reading: String
    public var en: String
    public var inQuiz: Bool = false

    public init(jp: String, reading: String, en: String, inQuiz: Bool = false) {
        self.jp = jp
        self.reading = reading
        self.en = en
        self.inQuiz = inQuiz
    }

    public init(_ entry: GlossaryEntry) {
        self.init(jp: entry.jp, reading: entry.reading, en: entry.en)
    }
}

/// Names one built-in word so it can be turned off.
public enum WordKey {
    public static func payment(_ method: PaymentMethod, _ text: String) -> String { "payment.\(method.rawValue):\(text)" }
    public static func category(_ id: String, _ text: String) -> String { "category.\(id):\(text)" }
}

/// The rules and glossary with the owner's edits applied: built-in words that were turned off are removed,
/// and added words are included.
public func applying(_ settings: UserSettings, to rules: Rules, glossary: Glossary) -> (rules: Rules, glossary: Glossary) {
    var rules = rules
    var glossary = glossary

    for (method, rule) in rules.payment {
        var rule = rule
        rule.keywords.removeAll { settings.disabledDefaults.contains(WordKey.payment(method, $0.text)) }
        rules.payment[method] = rule
    }
    for index in rules.categories.indices {
        let id = rules.categories[index].id
        rules.categories[index].keywords.removeAll { settings.disabledDefaults.contains(WordKey.category(id, $0)) }
    }

    for word in settings.words {
        let text = word.text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { continue }
        if let method = word.payment {
            rules.payment[method]?.keywords.append(Keyword(text: text, weight: word.strong ? 2 : 1, wholeWord: nil))
        }
        if let categoryID = word.categoryID, let index = rules.categories.firstIndex(where: { $0.id == categoryID }) {
            rules.categories[index].keywords.append(text)
        }
        if let english = word.english?.trimmingCharacters(in: .whitespaces), !english.isEmpty {
            // The owner's meaning replaces a built-in one for the same word.
            glossary.entries.removeAll { $0.jp == text }
            glossary.entries.append(GlossaryEntry(jp: text, reading: "", en: english))
        }
    }
    // A study word the glossary does not know is added, so it is found and underlined on scans.
    for word in settings.studyWords {
        let text = word.jp.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !word.en.isEmpty, !glossary.entries.contains(where: { $0.jp == text }) else { continue }
        glossary.entries.append(GlossaryEntry(jp: text, reading: word.reading, en: word.en))
    }
    return (rules, glossary)
}

/// The last 4 digits of a masked card number printed on the receipt, such as ****1234 or XXXX-XXXX-XXXX-1234.
public func printedCardLast4(lines: [String]) -> [String] {
    let regex = try! NSRegularExpression(pattern: #"[*Xx×]{2,}[\s\-*Xx×]*(\d{4})(?!\d)"#)
    var found: [String] = []
    for line in lines.map(normalize) {
        for match in regex.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
            if let range = Range(match.range(at: 1), in: line), !found.contains(String(line[range])) {
                found.append(String(line[range]))
            }
        }
    }
    return found
}

/// The nickname for the card on this receipt, if one matches. Only for card payments.
public func cardNickname(for payment: PaymentResult, lines: [String], nicknames: [CardNickname]) -> CardNickname? {
    guard payment.method == .card else { return nil }
    let printed = printedCardLast4(lines: lines)
    return nicknames.first { nickname in
        printed.contains(nickname.last4) &&
            (nickname.brand == nil || payment.cardBrand == nil || nickname.brand == payment.cardBrand)
    }
}
