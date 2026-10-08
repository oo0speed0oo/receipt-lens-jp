//
//  SettingsStore.swift
//  ReceiptLens
//
//  Keeps the owner's settings (added words, turned-off words, card nicknames) in one JSON file
//  in Application Support. This is the only thing the app writes to disk (CLAUDE.md rule 2).
//

import Combine
import Foundation
import ReceiptLensCore

final class SettingsStore: ObservableObject {
    @Published private(set) var settings: UserSettings
    /// The built-in rules with the owner's edits applied. Scans use these.
    @Published private(set) var rules: Rules
    @Published private(set) var glossary: Glossary
    /// Shown in Settings if the file could not be saved.
    @Published var saveError: String?

    init() {
        let saved = (try? Data(contentsOf: Self.fileURL)).flatMap { try? UserSettings.load(from: $0) } ?? UserSettings()
        settings = saved
        (rules, glossary) = applying(saved, to: AppConfig.rules, glossary: AppConfig.glossary)
    }

    func update(_ change: (inout UserSettings) -> Void) {
        var copy = settings
        change(&copy)
        replace(with: copy)
    }

    func replace(with newSettings: UserSettings) {
        settings = newSettings
        (rules, glossary) = applying(newSettings, to: AppConfig.rules, glossary: AppConfig.glossary)
        save()
    }

    private func save() {
        do {
            let folder = Self.fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try settings.encoded().write(to: Self.fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            saveError = nil
        } catch {
            saveError = "Settings could not be saved: \(error.localizedDescription)"
        }
    }

    private static var fileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("settings.json")
    }
}
