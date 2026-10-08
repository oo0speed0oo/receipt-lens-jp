//
//  QuizView.swift
//  ReceiptLens
//
//  Step 7: the quiz, on its own screen so it never covers the scan banner.
//  Flash cards from the study words marked "in quiz". Scores are not saved.
//

import ReceiptLensCore
import SwiftUI

struct QuizView: View {
    @EnvironmentObject private var store: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var session: QuizSession?
    @State private var showingAnswer = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if let session {
                    if let card = session.current {
                        Text("\(session.remaining.count) left")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        cardView(card)
                        Spacer()
                        buttons
                    } else {
                        finished(answered: session.answered)
                    }
                }
            }
            .padding()
            .navigationTitle("Quiz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } }
            }
            .onAppear(perform: restart)
        }
    }

    private func cardView(_ card: StudyWord) -> some View {
        VStack(spacing: 14) {
            Text(card.jp)
                .font(.system(size: 44, weight: .bold))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
            if showingAnswer {
                if !card.reading.isEmpty {
                    Text(card.reading)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                Text(card.en)
                    .font(.title2.bold())
                    .foregroundStyle(.purple)
                    .multilineTextAlignment(.center)
            } else {
                Text("What does it mean?")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 240)
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .onTapGesture { showingAnswer = true }
    }

    @ViewBuilder
    private var buttons: some View {
        if showingAnswer {
            HStack(spacing: 12) {
                Button { answer(knewIt: false) } label: {
                    Text("Again").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button { answer(knewIt: true) } label: {
                    Text("Got it").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
            }
            .controlSize(.large)
        } else {
            Button { showingAnswer = true } label: {
                Text("Show answer").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private func finished(answered: Int) -> some View {
        Spacer()
        if answered == 0 {
            Text("No words in the quiz yet")
                .font(.title3.bold())
            Text("On a scan, tap a word underlined in purple and choose “Add to quiz”. Or add study words in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        } else {
            Text("All done!")
                .font(.largeTitle.bold())
            Button("Start again", action: restart)
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .controlSize(.large)
        }
        Spacer()
    }

    private func answer(knewIt: Bool) {
        session?.answer(knewIt: knewIt)
        showingAnswer = false
    }

    private func restart() {
        session = QuizSession(words: store.settings.studyWords)
        showingAnswer = false
    }
}
