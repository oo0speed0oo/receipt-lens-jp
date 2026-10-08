//
//  Overlay.swift
//  ReceiptLens
//
//  Step 4: the banner, the lines in English, the date highlight and the category label.
//  Layout follows docs/receipt-lens-demo.gif.
//

import ReceiptLensCore
import SwiftUI

// MARK: - Colors

/// Blue = card, red = cash, green = other, yellow = check this, gray = not a receipt (CLAUDE.md).
struct BannerStyle {
    var fill: Color
    var border: Color
    var text: Color

    static func of(_ banner: Banner?) -> BannerStyle {
        switch banner {
        case .blue: BannerStyle(fill: .blue.opacity(0.12), border: .blue.opacity(0.45), text: Color(light: (0.05, 0.25, 0.55), dark: (0.55, 0.75, 1.0)))
        case .red: BannerStyle(fill: .red.opacity(0.10), border: .red.opacity(0.40), text: Color(light: (0.55, 0.10, 0.10), dark: (1.0, 0.55, 0.55)))
        case .green: BannerStyle(fill: .green.opacity(0.12), border: .green.opacity(0.45), text: Color(light: (0.05, 0.40, 0.15), dark: (0.50, 0.90, 0.60)))
        case .yellow: BannerStyle(fill: .orange.opacity(0.14), border: .orange.opacity(0.70), text: Color(light: (0.45, 0.28, 0.0), dark: (1.0, 0.80, 0.45)))
        case .gray, nil: BannerStyle(fill: Color(white: 0.5).opacity(0.12), border: Color(white: 0.5).opacity(0.35), text: .primary)
        }
    }
}

extension Color {
    /// A darker shade on light backgrounds and a lighter one in dark mode, so text stays readable.
    init(light: (Double, Double, Double), dark: (Double, Double, Double)) {
        self.init(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
}

/// The yellow date highlight.
private let dateHighlight = Color(red: 1.0, green: 0.88, blue: 0.40)

// MARK: - Banner

struct BannerView: View {
    let result: ReceiptResult?
    /// The picture is too dark and nothing clear was read: say so instead of guessing.
    var isDark = false
    /// The owner's name for the card, when its last 4 digits are printed.
    var cardNickname: String?

    private var banner: Banner? { isDark ? .yellow : result?.banner }

    var body: some View {
        let style = BannerStyle.of(banner)
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title2.bold())
            Text(subtitle)
                .font(.subheadline)
        }
        .foregroundStyle(style.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        // Modifiers stack inward-out: the tint sits on a solid backing so the camera does not show through.
        .background(style.fill, in: RoundedRectangle(cornerRadius: 10))
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(style.border, lineWidth: 1.5))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        if isDark { return "Check this" }
        guard let result else { return "Looking…" }
        switch result.banner {
        case .blue: return "Credit card"
        case .red: return "Cash"
        case .green: return "Other payment"
        case .yellow: return "Check this"
        case .gray: return "Not a receipt"
        }
    }

    private var subtitle: String {
        if isDark { return "Image is dark: tap the light" }
        guard let result else { return "Hold steady" }
        let payment = result.payment
        switch result.banner {
        case .blue:
            // "VISA - School Visa", as in the demo GIF.
            let parts = [payment.cardBrand, cardNickname].compactMap { $0 }
            return parts.isEmpty ? "Card brand not printed" : parts.joined(separator: " - ")
        case .red: return "No card info"
        case .green: return payment.signals[.other]?.joined(separator: ", ") ?? ""
        case .yellow: return payment.scores.isEmpty ? "No payment words found" : "Payment is not clear"
        case .gray: return "Try again"
        }
    }
}

// MARK: - Lines

struct LinesPanel: View {
    let lines: [String]
    let result: ReceiptResult?
    let glossary: Glossary
    /// Locked on a receipt: blue border, as in the demo GIF.
    var held = false
    /// Apple Translation results (iOS 18 and up), keyed by the normalized line.
    var machineTranslations: [String: String] = [:]

    @EnvironmentObject private var store: SettingsStore
    /// The line whose study-word card is open.
    @State private var openLine: Int?

    var body: some View {
        let style = BannerStyle.of(result?.banner)
        let studyWords = store.settings.studyWords
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    if let store = result?.store, store.confident, index == store.lineIndex {
                        // The shop's name, as printed: not put through the glossary.
                        VStack(alignment: .leading, spacing: 1) {
                            Text(store.name)
                                .font(.headline)
                                .foregroundStyle(style.text)
                            if let romaji = store.romaji {
                                Text(romaji).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    } else if index == result?.date.best?.lineIndex, let found = result?.date {
                        DateRow(line: line, found: found, glossary: glossary, color: style.text)
                    } else {
                        let translation = translateLine(line, glossary: glossary)
                        let studied = studyWords.filter { word in translation.segments.contains { $0.entry?.jp == word.jp } }
                        VStack(alignment: .leading, spacing: 6) {
                            LineRow(translation: translation, color: style.text, studyJP: Set(studied.map(\.jp)),
                                    machine: translation.hasUnknownJapanese ? machineTranslations[translation.original] : nil)
                            if openLine == index {
                                StudyCard(words: studied)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            // Tap an underlined word for its meaning and reading.
                            guard !studied.isEmpty else { return }
                            openLine = openLine == index ? nil : index
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .background(Color(.systemBackground).opacity(0.97), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(held ? Color.blue : Color(white: 0.5).opacity(0.3), lineWidth: held ? 2.5 : 1))
    }
}

// MARK: - Buttons

/// A round button for the bottom bar (light, freeze, release).
struct RoundButton: View {
    let systemImage: String
    let label: String
    var tint: Color = .primary
    var fill: Color = Color(.systemBackground)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(fill, in: Circle())
                .background(Color(.systemBackground), in: Circle())
                .overlay(Circle().stroke(Color(white: 0.5).opacity(0.4), lineWidth: 1))
        }
        .accessibilityLabel(label)
    }
}

private struct LineRow: View {
    let translation: LineTranslation
    let color: Color
    /// Study words in this line get a purple underline.
    var studyJP: Set<String> = []
    /// Apple's translation of a line the glossary does not know.
    var machine: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            // Small gray Japanese above, only when the line shown is different.
            if translation.english != translation.original || machine != nil {
                Text(translation.original)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let machine {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(machine)
                        .font(.headline.weight(.regular))
                        .foregroundStyle(color)
                    // Machine translation can be wrong, so it is always marked.
                    Text("🌐")
                        .font(.caption2)
                        .accessibilityLabel("Translated by Apple")
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    englishText
                        .font(.headline)
                        .foregroundStyle(translation.hasUnknownJapanese ? Color.primary.opacity(0.7) : color)
                    if translation.hasUnknownJapanese {
                        // Lines the glossary does not know stay in Japanese with a yellow flag (DECISIONS.md).
                        Image(systemName: "flag.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Not in glossary")
                    }
                }
            }
        }
    }
}

private extension LineRow {
    var englishText: Text {
        translation.segments.enumerated().reduce(Text("")) { text, item in
            let (index, segment) = item
            var piece = Text(segment.text)
            if let jp = segment.entry?.jp, studyJP.contains(jp) {
                piece = piece.underline(true, color: .purple)
            }
            return text + (index == 0 ? Text("") : Text(" ")) + piece
        }
    }
}

/// Meaning, reading and "Add to quiz" for the study words in a line (demo GIF, frame 3).
private struct StudyCard: View {
    let words: [StudyWord]
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(words) { word in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(word.jp)\(word.reading.isEmpty ? "" : " (\(word.reading))") = \(word.en)")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                    Button {
                        store.update { settings in
                            if let index = settings.studyWords.firstIndex(where: { $0.id == word.id }) {
                                settings.studyWords[index].inQuiz.toggle()
                            }
                        }
                    } label: {
                        Text(word.inQuiz ? "✓ In quiz (tap to remove)" : "+ Add to quiz")
                            .font(.footnote.bold())
                            .foregroundStyle(.purple)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.purple.opacity(0.4), lineWidth: 1))
    }
}

private struct DateRow: View {
    let line: String
    let found: DateResult
    let glossary: Glossary
    let color: Color

    var body: some View {
        if let best = found.best {
            let normalized = normalize(line) as NSString
            let rest = normalized.replacingCharacters(in: best.range, with: " ")
            let restEnglish = translateLine(rest, glossary: glossary).english
            VStack(alignment: .leading, spacing: 1) {
                Text(normalized as String)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(Self.format(best.date))
                        .font(.headline)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 4)
                        .background(dateHighlight, in: RoundedRectangle(cornerRadius: 4))
                    if !restEnglish.isEmpty {
                        Text(restEnglish)
                            .font(.headline)
                            .foregroundStyle(color)
                    }
                    if found.confidence == .low {
                        Text("Check date")
                            .font(.caption.bold())
                            .foregroundStyle(BannerStyle.of(.yellow).text)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(BannerStyle.of(.yellow).fill, in: Capsule())
                    }
                }
            }
        }
    }

    /// "Oct 3, 2026", as in the demo GIF.
    static func format(_ date: ReceiptDate) -> String {
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[date.month - 1]) \(date.day), \(date.year)"
    }
}

// MARK: - Category

struct CategoryLabel: View {
    let categories: CategoryResult?
    @State private var showingTips = false

    var body: some View {
        let found = categories?.found ?? []
        let mixed = categories?.isMixed ?? false
        let hasTips = found.contains { $0.tip != nil }
        Button { showingTips = true } label: {
            HStack(spacing: 6) {
                Text(text(found: found, mixed: mixed))
                    // One category stays on one line and shrinks rather than break "Transportation".
                    .lineLimit(mixed ? 2 : 1)
                    .minimumScaleFactor(0.7)
                if hasTips {
                    // Tap-for-tip.
                    Image(systemName: "lightbulb.max")
                        .foregroundStyle(.orange)
                }
            }
            .font(.subheadline)
            .foregroundStyle(found.isEmpty ? Color.secondary : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(mixed ? Color.orange.opacity(0.18) : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .layoutPriority(1)
        .disabled(!hasTips)
        .accessibilityHint(hasTips ? "Shows a tax tip" : "")
        .sheet(isPresented: $showingTips) {
            TipSheet(categories: found.filter { $0.tip != nil })
                // Half height, so the banner stays in view.
                .presentationDetents([.medium, .large])
        }
    }

    private func text(found: [CategoryRule], mixed: Bool) -> String {
        if found.isEmpty { return "Category" }
        if mixed { return "Mixed: " + found.map(\.label).joined(separator: " + ") }
        return found[0].label
    }
}

// MARK: - Tax tips

/// Step 8: general tax information for learning, with its sources and last-checked date. Never a calculation.
struct TipSheet: View {
    let categories: [CategoryRule]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(categories, id: \.id) { category in
                    if let tip = category.tip {
                        Section(category.label) {
                            Text(tip.text)
                            if !tip.reviewedByAccountant {
                                Label("Not yet reviewed by the accountant", systemImage: "exclamationmark.triangle.fill")
                                    .font(.footnote.bold())
                                    .foregroundStyle(.orange)
                            }
                            ForEach(tip.sources, id: \.url) { source in
                                if let url = URL(string: source.url) {
                                    // Opens in Safari; the app itself makes no network calls.
                                    Link(destination: url) {
                                        Label(source.title, systemImage: "safari")
                                            .font(.footnote)
                                    }
                                }
                            }
                            Text("Last checked: \(Self.format(tip.lastChecked))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                } footer: {
                    Text("General information for learning, not tax advice. Rules change; the accountant decides how each receipt is handled.")
                }
            }
            .navigationTitle("Tax tip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    /// "2026-10-08" becomes "Oct 8, 2026".
    static func format(_ isoDate: String) -> String {
        let parts = isoDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return isoDate }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[parts[1] - 1]) \(parts[2]), \(parts[0])"
    }
}

// MARK: - Summary card

/// The four answers at a glance, under the banner: company, date and time, what it is, how it was paid.
struct SummaryCard: View {
    let result: ReceiptResult
    var cardNickname: String?
    @State private var showingTips = false

    var body: some View {
        let style = BannerStyle.of(result.banner)
        VStack(spacing: 0) {
            row("Company") {
                if let store = result.store {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.name)
                            if let romaji = store.romaji {
                                Text(romaji).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if !store.confident { checkTag }
                    }
                } else {
                    missing("Not found")
                }
            }
            Divider()
            row("Date") {
                if let best = result.date.best {
                    HStack(spacing: 6) {
                        Text([DateRow.format(best.date), best.time].compactMap { $0 }.joined(separator: "  "))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 4)
                            .background(dateHighlight, in: RoundedRectangle(cornerRadius: 4))
                        if result.date.confidence == .low { checkTag }
                    }
                } else {
                    missing("Not found")
                }
            }
            Divider()
            row("What it is") {
                let found = result.categories.found
                if found.isEmpty {
                    missing("Not sure")
                } else {
                    Button { showingTips = true } label: {
                        HStack(spacing: 6) {
                            Text((result.categories.isMixed ? "Mixed: " : "") + found.map(\.label).joined(separator: " + "))
                                .multilineTextAlignment(.leading)
                            if found.contains(where: { $0.tip != nil }) {
                                Image(systemName: "lightbulb.max").foregroundStyle(.orange)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .sheet(isPresented: $showingTips) {
                        TipSheet(categories: found.filter { $0.tip != nil })
                            .presentationDetents([.medium, .large])
                    }
                }
            }
            Divider()
            row(result.payment.method == .card ? "Card" : "Paid with") { paidWith }
        }
        .font(.subheadline)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(style.border, lineWidth: 1))
    }

    @ViewBuilder
    private var paidWith: some View {
        let payment = result.payment
        switch payment.method {
        case .card:
            let parts = [payment.cardBrand, cardNickname].compactMap { $0 }
            if parts.isEmpty { missing("Card, brand not printed") } else { Text(parts.joined(separator: " – ")) }
        case .cash:
            Text("Cash")
        case .other:
            Text(payment.signals[.other]?.joined(separator: ", ") ?? "Other payment")
        case nil:
            HStack(spacing: 6) {
                missing("Not clear")
                checkTag
            }
        }
    }

    private func row<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 7)
    }

    private func missing(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary)
    }

    private var checkTag: some View {
        Text("Check")
            .font(.caption.bold())
            .foregroundStyle(BannerStyle.of(.yellow).text)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(BannerStyle.of(.yellow).fill, in: Capsule())
    }
}
