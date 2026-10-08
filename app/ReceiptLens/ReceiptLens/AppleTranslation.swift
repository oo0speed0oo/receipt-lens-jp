//
//  AppleTranslation.swift
//  ReceiptLens
//
//  Optional full tier (iOS 18 and up): Apple's Translation framework fills in lines the glossary
//  does not know. It uses on-device models that iOS downloads once, after the person approves
//  (WWDC24 "Meet the Translation API"). The core app never depends on it (CLAUDE.md rule 4).
//  Translations stay in memory only.
//

import SwiftUI
import Translation

private let japanese = Locale.Language(identifier: "ja")
private let english = Locale.Language(identifier: "en")

/// Invisible view that translates `lines` (Japanese) into English when the language pair is
/// already downloaded. It never starts a download itself, so no prompt appears during a scan.
@available(iOS 18.0, *)
struct LineTranslationRunner: View {
    let lines: [String]
    @Binding var results: [String: String]
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .translationTask(configuration) { session in
                let pending = lines.filter { results[$0] == nil }
                guard !pending.isEmpty else { return }
                let requests = pending.map { TranslationSession.Request(sourceText: $0, clientIdentifier: $0) }
                guard let responses = try? await session.translations(from: requests) else { return }
                for response in responses {
                    if let line = response.clientIdentifier {
                        results[line] = response.targetText
                    }
                }
            }
            .task(id: lines) {
                guard !lines.isEmpty, await isInstalled() else { return }
                if configuration == nil {
                    configuration = .init(source: japanese, target: english)
                } else {
                    configuration?.invalidate()
                }
            }
    }
}

@available(iOS 18.0, *)
private func isInstalled() async -> Bool {
    if case .installed = await LanguageAvailability().status(from: japanese, to: english) { return true }
    return false
}

/// Settings section: shows whether Japanese to English is downloaded and offers the download.
@available(iOS 18.0, *)
struct AppleTranslationSection: View {
    @State private var status: LanguageAvailability.Status?
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        Section {
            switch status {
            case .installed:
                Label("Japanese to English is downloaded", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .supported:
                Button("Download Japanese to English") {
                    if configuration == nil {
                        configuration = .init(source: japanese, target: english)
                    } else {
                        configuration?.invalidate()
                    }
                }
            case .unsupported:
                Text("Not available on this iPhone.")
                    .foregroundStyle(.secondary)
            default:
                ProgressView()
            }
        } header: {
            Text("Full-sentence translation")
        } footer: {
            Text("Uses Apple's translation on this iPhone for lines the receipt glossary does not know. They are marked with 🌐 because machine translation can be wrong. iOS asks before downloading the language.")
        }
        .task { await refresh() }
        .translationTask(configuration) { session in
            // Shows Apple's download sheet if the language is not on the phone yet.
            try? await session.prepareTranslation()
            await refresh()
        }
    }

    private func refresh() async {
        status = await LanguageAvailability().status(from: japanese, to: english)
    }
}

/// Main-menu setup step 2: download Japanese to English for full-sentence translation.
@available(iOS 18.0, *)
struct TranslationSetupRow: View {
    @State private var status: LanguageAvailability.Status?
    @State private var configuration: TranslationSession.Configuration?

    var body: some View {
        Button {
            guard status == .supported else { return }
            if configuration == nil {
                configuration = .init(source: japanese, target: english)
            } else {
                configuration?.invalidate()
            }
        } label: {
            setupRow(number: 2, title: "Download Japanese translation", detail: detail, done: status == .installed)
        }
        .disabled(status != .supported)
        .task { await refresh() }
        .translationTask(configuration) { session in
            // Shows Apple's download sheet if the language is not on the phone yet.
            try? await session.prepareTranslation()
            await refresh()
        }
    }

    private var detail: String {
        switch status {
        case .installed: "Ready. Lines the dictionary does not know are translated on this iPhone."
        case .supported: "Tap to download (once). Then translation works on this iPhone."
        case .unsupported: "Not available on this iPhone. The app works without it."
        default: "Checking…"
        }
    }

    private func refresh() async {
        status = await LanguageAvailability().status(from: japanese, to: english)
    }
}
