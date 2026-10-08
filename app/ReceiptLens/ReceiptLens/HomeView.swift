//
//  HomeView.swift
//  ReceiptLens
//
//  The main menu shown when the app opens: start scanning, a short setup list
//  (cards, Japanese translation), the quiz and settings. The camera only runs on the scan screen.
//

import ReceiptLensCore
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var scanning = false
    @State private var showingQuiz = false
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { scanning = true } label: {
                        Label("Start scanning", systemImage: "camera.viewfinder")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity, minHeight: 64)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } footer: {
                    Text("Point the camera at a Japanese receipt. It shows how it was paid, the date, the company and what it is.")
                }

                Section {
                    NavigationLink { CardsView() } label: {
                        setupRow(number: 1, title: "Add your cards",
                                 detail: store.settings.cardNicknames.isEmpty
                                     ? "Name your cards so receipts show which one was used"
                                     : "\(store.settings.cardNicknames.count) saved",
                                 done: !store.settings.cardNicknames.isEmpty)
                    }
                    if #available(iOS 18.0, *) {
                        TranslationSetupRow()
                    } else {
                        setupRow(number: 2, title: "Japanese translation",
                                 detail: "Needs iOS 18. The app works without it, using its receipt dictionary.",
                                 done: false)
                    }
                } header: {
                    Text("Set up")
                }

                Section {
                    Button { showingQuiz = true } label: {
                        Label("Study quiz", systemImage: "graduationcap")
                    }
                    Button { showingSettings = true } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                } footer: {
                    Text("Everything happens on this iPhone. Receipts and photos are never saved or sent anywhere.")
                }
            }
            .navigationTitle("Receipt Lens")
        }
        .fullScreenCover(isPresented: $scanning) { ContentView() }
        .fullScreenCover(isPresented: $showingQuiz) { QuizView() }
        .sheet(isPresented: $showingSettings) { SettingsView() }
    }
}

/// One numbered setup step with a checkmark when it is done.
func setupRow(number: Int, title: String, detail: String, done: Bool) -> some View {
    HStack(spacing: 12) {
        Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
            .font(.title2)
            .foregroundStyle(done ? Color.green : Color.accentColor)
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.primary)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
    .padding(.vertical, 2)
}

/// Card nicknames on their own page, reached from the main menu.
struct CardsView: View {
    @EnvironmentObject private var store: SettingsStore
    @State private var editing: CardNickname?

    var body: some View {
        List {
            Section {
                ForEach(store.settings.cardNicknames) { nickname in
                    Button { editing = nickname } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(nickname.nickname).foregroundStyle(.primary)
                            Text("\(nickname.brand ?? "Any brand") ending \(nickname.last4)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in store.update { $0.cardNicknames.remove(atOffsets: offsets) } }
                Button { editing = CardNickname(brand: nil, last4: "", nickname: "") } label: {
                    Label("Add a card", systemImage: "plus")
                }
            } footer: {
                Text("When a receipt prints the card's last 4 digits (like ****1234), the blue banner shows the name you give it. Only the last 4 digits are kept, never the full number.")
            }
        }
        .navigationTitle("Your cards")
        .sheet(item: $editing) { nickname in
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
    }
}
