//
//  SettingsView.swift
//  ReceiptLens
//
//  Step 6: the owner's words, built-in words on/off, card nicknames, export and import.
//

import ReceiptLensCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var editingWord: WordRule?
    @State private var editingNickname: CardNickname?
    @State private var editingStudyWord: StudyWord?
    @State private var exporting = false
    @State private var importing = false
    @State private var pendingImport: UserSettings?
    @State private var message: String?
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            Form {
                if let error = store.saveError {
                    Text(error).foregroundStyle(.red)
                }
                studySection
                if #available(iOS 18.0, *) {
                    AppleTranslationSection()
                }
                Section {
                    Toggle("Always show all receipt lines", isOn: Binding(
                        get: { store.settings.showAllLines },
                        set: { on in store.update { $0.showAllLines = on } }
                    ))
                } header: {
                    Text("Scan screen")
                } footer: {
                    Text("Off: the scan screen shows only the banner and the summary, so you can see the receipt. Tap “Show all lines” on a scan to see them once.")
                }
                wordsSection
                nicknamesSection
                Section {
                    NavigationLink("Built-in words") { BuiltInWordsView() }
                } footer: {
                    Text("Turn off a built-in word that causes wrong results.")
                }
                backupSection
                Section {
                } footer: {
                    Text("Only these settings are saved on this iPhone. Receipts, photos and camera pictures are never saved or sent anywhere.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $editingWord) { word in
                WordEditor(word: word, isNew: !store.settings.words.contains { $0.id == word.id }) { saved in
                    store.update { settings in
                        if let index = settings.words.firstIndex(where: { $0.id == saved.id }) {
                            settings.words[index] = saved
                        } else {
                            settings.words.append(saved)
                        }
                    }
                }
            }
            .sheet(item: $editingStudyWord) { word in
                StudyWordEditor(word: word) { saved in
                    store.update { settings in
                        if let index = settings.studyWords.firstIndex(where: { $0.id == saved.id }) {
                            settings.studyWords[index] = saved
                        } else {
                            settings.studyWords.append(saved)
                        }
                    }
                }
            }
            .sheet(item: $editingNickname) { nickname in
                NicknameEditor(nickname: nickname, brands: AppConfig.rules.cardBrands) { saved in
                    store.update { settings in
                        if let index = settings.cardNicknames.firstIndex(where: { $0.id == saved.id }) {
                            settings.cardNicknames[index] = saved
                        } else {
                            settings.cardNicknames.append(saved)
                        }
                    }
                }
            }
            .fileExporter(isPresented: $exporting, document: SettingsDocument(settings: store.settings),
                          contentType: .json, defaultFilename: "receipt-lens-settings") { result in
                if case .failure(let error) = result { message = "Export failed: \(error.localizedDescription)" }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                readImport(result)
            }
            .alert("Replace your settings?", isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } })) {
                Button("Replace", role: .destructive) {
                    if let pendingImport { store.replace(with: pendingImport) }
                    pendingImport = nil
                }
                Button("Cancel", role: .cancel) { pendingImport = nil }
            } message: {
                if let pendingImport {
                    Text("The file has \(pendingImport.studyWords.count) study words, \(pendingImport.words.count) words, \(pendingImport.disabledDefaults.count) turned-off words and \(pendingImport.cardNicknames.count) card nicknames. Your current settings will be replaced.")
                }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog("Remove all your study words, words, turned-off words and card nicknames?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset to built-in rules", role: .destructive) { store.replace(with: UserSettings()) }
            }
        }
    }

    private var studySection: some View {
        Section {
            ForEach(store.settings.studyWords) { word in
                Button { editingStudyWord = word } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(word.jp).foregroundStyle(.primary)
                            Text([word.reading, word.en].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if word.inQuiz {
                            Text("In quiz").font(.caption.bold()).foregroundStyle(.purple)
                        }
                    }
                }
            }
            .onDelete { offsets in store.update { $0.studyWords.remove(atOffsets: offsets) } }
            NavigationLink { GlossaryPicker() } label: {
                Label("Add from the receipt glossary", systemImage: "text.book.closed")
            }
            Button { editingStudyWord = StudyWord(jp: "", reading: "", en: "") } label: {
                Label("Add your own study word", systemImage: "plus")
            }
        } header: {
            Text("Study words")
        } footer: {
            Text("Study words are underlined in purple on scans. Tap one to see its meaning and add it to the quiz.")
        }
    }

    private var wordsSection: some View {
        Section {
            ForEach(store.settings.words) { word in
                Button { editingWord = word } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(word.text).foregroundStyle(.primary)
                        Text(describe(word)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in store.update { $0.words.remove(atOffsets: offsets) } }
            Button { editingWord = WordRule(text: "") } label: {
                Label("Add a word", systemImage: "plus")
            }
        } header: {
            Text("My words")
        } footer: {
            Text("A word you add is used on the next scan.")
        }
    }

    private var nicknamesSection: some View {
        Section {
            ForEach(store.settings.cardNicknames) { nickname in
                Button { editingNickname = nickname } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nickname.nickname).foregroundStyle(.primary)
                        Text("\(nickname.brand ?? "Any brand") ending \(nickname.last4)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete { offsets in store.update { $0.cardNicknames.remove(atOffsets: offsets) } }
            Button { editingNickname = CardNickname(brand: nil, last4: "", nickname: "") } label: {
                Label("Add a card nickname", systemImage: "plus")
            }
        } header: {
            Text("Card nicknames")
        } footer: {
            Text("Shown on the blue banner when the receipt prints the card's last 4 digits. Only the last 4 digits are kept, never the full number.")
        }
    }

    private var backupSection: some View {
        Section {
            Button("Export settings") { exporting = true }
            Button("Import settings") { importing = true }
            Button("Reset to built-in rules", role: .destructive) { confirmingReset = true }
        } header: {
            Text("Backup and sharing")
        } footer: {
            Text("Export saves your settings as a JSON file you can keep or send to the team. Import replaces your settings with a file.")
        }
    }

    private func describe(_ word: WordRule) -> String {
        var parts: [String] = []
        if let payment = word.payment {
            parts.append("\(paymentName(payment)), \(word.strong ? "strong" : "weak")")
        }
        if let id = word.categoryID, let category = AppConfig.rules.categories.first(where: { $0.id == id }) {
            parts.append(category.label)
        }
        if let english = word.english, !english.isEmpty {
            parts.append("“\(english)”")
        }
        return parts.joined(separator: " · ")
    }

    private func readImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            pendingImport = try UserSettings.load(from: Data(contentsOf: url))
        } catch {
            message = "That file could not be imported. It must be a Receipt Lens settings file. (\(error.localizedDescription))"
        }
    }
}

func paymentName(_ method: PaymentMethod) -> String {
    switch method {
    case .card: "Credit card (blue)"
    case .cash: "Cash (red)"
    case .other: "Other payment (green)"
    }
}

// MARK: - Word editor

private struct WordEditor: View {
    @State var word: WordRule
    let isNew: Bool
    let onSave: (WordRule) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Japanese word, as printed", text: $word.text)
                } footer: {
                    Text("Copy it exactly as it appears on receipts.")
                }
                Section {
                    Picker("Payment", selection: $word.payment) {
                        Text("None").tag(PaymentMethod?.none)
                        ForEach(PaymentMethod.allCases, id: \.self) { method in
                            Text(paymentName(method)).tag(PaymentMethod?.some(method))
                        }
                    }
                    if word.payment != nil {
                        Toggle("Strong signal", isOn: $word.strong)
                    }
                } footer: {
                    Text("A strong word counts 2, a weak word 1. Card and cash still need two different words before the banner turns blue or red.")
                }
                Section {
                    Picker("Category", selection: $word.categoryID) {
                        Text("None").tag(String?.none)
                        ForEach(AppConfig.rules.categories, id: \.id) { category in
                            Text(category.label).tag(String?.some(category.id))
                        }
                    }
                }
                Section {
                    TextField("English meaning (optional)", text: Binding(get: { word.english ?? "" }, set: { word.english = $0 }))
                } footer: {
                    Text("Shown instead of the Japanese word on the scan screen.")
                }
            }
            .navigationTitle(isNew ? "Add a word" : "Edit word")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        word.text = word.text.trimmingCharacters(in: .whitespaces)
                        onSave(word)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
    }

    private var canSave: Bool {
        let hasText = !word.text.trimmingCharacters(in: .whitespaces).isEmpty
        let hasMeaning = word.payment != nil || word.categoryID != nil || !(word.english ?? "").trimmingCharacters(in: .whitespaces).isEmpty
        return hasText && hasMeaning
    }
}

// MARK: - Study words

private struct StudyWordEditor: View {
    @State var word: StudyWord
    let onSave: (StudyWord) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Japanese, as printed", text: $word.jp)
                TextField("Reading (optional), e.g. ryōshūsho", text: $word.reading)
                TextField("English meaning", text: $word.en)
                Toggle("In quiz", isOn: $word.inQuiz)
            }
            .navigationTitle("Study word")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        word.jp = word.jp.trimmingCharacters(in: .whitespaces)
                        word.en = word.en.trimmingCharacters(in: .whitespaces)
                        onSave(word)
                        dismiss()
                    }
                    .disabled(word.jp.trimmingCharacters(in: .whitespaces).isEmpty || word.en.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Pick study words from the receipt glossary.
private struct GlossaryPicker: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var search = ""

    var body: some View {
        List(filtered, id: \.jp) { entry in
            let added = store.settings.studyWords.contains { $0.jp == entry.jp }
            Button {
                store.update { settings in
                    if added {
                        settings.studyWords.removeAll { $0.jp == entry.jp }
                    } else {
                        settings.studyWords.append(StudyWord(entry))
                    }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.jp).foregroundStyle(.primary)
                        Text("\(entry.reading) · \(entry.en)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                        .foregroundStyle(.purple)
                }
            }
        }
        .searchable(text: $search, prompt: "Japanese, reading or English")
        .navigationTitle("Receipt glossary")
    }

    private var filtered: [GlossaryEntry] {
        let entries = AppConfig.glossary.entries
        guard !search.isEmpty else { return entries }
        return entries.filter {
            $0.jp.contains(search) || $0.reading.localizedCaseInsensitiveContains(search) || $0.en.localizedCaseInsensitiveContains(search)
        }
    }
}

// MARK: - Card nickname editor

struct NicknameEditor: View {
    @State var nickname: CardNickname
    let brands: [String]
    let onSave: (CardNickname) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Picker("Brand", selection: $nickname.brand) {
                    Text("Any brand").tag(String?.none)
                    ForEach(brands, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                Section {
                    TextField("Last 4 digits", text: $nickname.last4)
                        .keyboardType(.numberPad)
                        .onChange(of: nickname.last4) { value in
                            // Digits only, never more than 4.
                            let digits = String(value.filter { $0.isASCII && $0.isNumber }.prefix(4))
                            if digits != value { nickname.last4 = digits }
                        }
                } footer: {
                    Text("Only the last 4 digits. Never enter the full card number.")
                }
                TextField("Nickname, e.g. School Visa", text: $nickname.nickname)
            }
            .navigationTitle("Card nickname")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        nickname.nickname = nickname.nickname.trimmingCharacters(in: .whitespaces)
                        onSave(nickname)
                        dismiss()
                    }
                    .disabled(!CardNickname.isValidLast4(nickname.last4) || nickname.nickname.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Built-in words

private struct BuiltInWordsView: View {
    @EnvironmentObject private var store: SettingsStore

    var body: some View {
        Form {
            ForEach(PaymentMethod.allCases, id: \.self) { method in
                Section(paymentName(method)) {
                    ForEach(AppConfig.rules.payment[method]?.keywords ?? [], id: \.text) { keyword in
                        toggle(keyword.text, detail: keyword.weight >= 2 ? "strong" : "weak", key: WordKey.payment(method, keyword.text))
                    }
                }
            }
            ForEach(AppConfig.rules.categories, id: \.id) { category in
                Section(category.label) {
                    ForEach(category.keywords, id: \.self) { word in
                        toggle(word, detail: nil, key: WordKey.category(category.id, word))
                    }
                }
            }
        }
        .navigationTitle("Built-in words")
    }

    private func toggle(_ text: String, detail: String?, key: String) -> some View {
        Toggle(isOn: Binding(
            get: { !store.settings.disabledDefaults.contains(key) },
            set: { on in store.update { if on { $0.disabledDefaults.remove(key) } else { $0.disabledDefaults.insert(key) } } }
        )) {
            HStack {
                Text(text)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Export file

struct SettingsDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var settings: UserSettings

    init(settings: UserSettings) {
        self.settings = settings
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        settings = try UserSettings.load(from: data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try settings.encoded())
    }
}
