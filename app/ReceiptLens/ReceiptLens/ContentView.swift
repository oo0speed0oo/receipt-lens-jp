//
//  ContentView.swift
//  ReceiptLens
//
//  The scan screen: live camera behind, with the banner, lines and category on top.
//  Step 5: auto-hold, the freeze and release button, the light button.
//

import ReceiptLensCore
import SwiftUI

struct ContentView: View {
    @StateObject private var reader = TextReader()
    @EnvironmentObject private var settings: SettingsStore
    @State private var showingSettings = false
    @State private var showingQuiz = false
    @Environment(\.scenePhase) private var scenePhase

    /// Locked on a receipt until the user taps X. The lines stay in memory only.
    @State private var heldLines: [String]?
    @State private var tracker = SteadinessTracker()
    /// Apple Translation results for the held receipt (iOS 18 and up). Memory only.
    @State private var machineTranslations: [String: String] = [:]

    var body: some View {
        let lines = heldLines ?? Self.demo?.lines ?? reader.lines
        let held = heldLines != nil
        let result = lines.isEmpty ? nil : readReceipt(lines: lines, rules: settings.rules, currentYear: Self.currentYear)
        let nickname = result.flatMap { cardNickname(for: $0.payment, lines: lines, nicknames: settings.settings.cardNicknames) }
        // Only blame the light when nothing clear was read.
        let isDark = !held && (Self.demo?.dark ?? reader.isDark) && !(result?.isReceipt ?? false)

        ZStack {
            if Self.demo == nil {
                camera
            } else {
                Color.black.ignoresSafeArea()
            }
            VStack(spacing: 10) {
                BannerView(result: result, isDark: isDark, cardNickname: nickname?.nickname)
                if let result, result.isReceipt, !isDark {
                    SummaryCard(result: result, cardNickname: nickname?.nickname)
                }
                if lines.isEmpty || isDark {
                    // Leave the middle clear so the receipt can be lined up.
                    Spacer()
                } else {
                    LinesPanel(lines: lines, result: result, glossary: settings.glossary, held: held,
                               machineTranslations: machineTranslations)
                        .background {
                            if #available(iOS 18.0, *), held {
                                LineTranslationRunner(lines: unknownLines(lines), results: $machineTranslations)
                            }
                        }
                }
                HStack(spacing: 10) {
                    CategoryLabel(categories: result?.isReceipt == true ? result?.categories : nil)
                    Spacer()
                    RoundButton(systemImage: "graduationcap", label: "Quiz", tint: .purple) {
                        showingQuiz = true
                    }
                    RoundButton(systemImage: "gearshape", label: "Settings") {
                        showingSettings = true
                    }
                    if reader.hasTorch || Self.demo != nil {
                        RoundButton(systemImage: reader.torchOn ? "lightbulb.fill" : "lightbulb",
                                    label: reader.torchOn ? "Turn light off" : "Turn light on",
                                    tint: reader.torchOn ? .orange : .primary,
                                    fill: reader.torchOn ? Color.orange.opacity(0.2) : Color(.systemBackground)) {
                            reader.toggleTorch()
                        }
                    }
                    if held {
                        RoundButton(systemImage: "xmark", label: "Release and scan again",
                                    tint: .red, fill: Color.red.opacity(0.12)) {
                            release()
                        }
                    } else {
                        RoundButton(systemImage: "pause.fill", label: "Freeze") {
                            hold(lines)
                        }
                        .disabled(lines.isEmpty)
                    }
                }
                if !reader.japaneseSupported {
                    Text("Japanese reading is not supported on this phone")
                        .font(.footnote.bold())
                        .foregroundStyle(.red)
                }
            }
            .padding(12)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
        // The quiz is its own full screen, so it never covers the scan banner.
        .fullScreenCover(isPresented: $showingQuiz) {
            QuizView()
        }
        .onChange(of: showingSettings || showingQuiz) { away in
            // No reading behind Settings or the quiz; carry on afterwards unless a receipt is held.
            reader.setPaused(away || heldLines != nil)
            if !away { tracker.reset() }
        }
        .onAppear {
            reader.start()
            if let demo = Self.demo, demo.held { heldLines = demo.lines }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { reader.start() } else { reader.stop() }
        }
        .onChange(of: reader.lines) { newLines in
            guard heldLines == nil else { return }
            let isReceipt = readReceipt(lines: newLines, rules: settings.rules, currentYear: Self.currentYear).isReceipt
            if tracker.update(lines: newLines, isReceipt: isReceipt, at: Date()) {
                hold(newLines)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    }

    private func hold(_ lines: [String]) {
        guard !lines.isEmpty else { return }
        heldLines = lines
        reader.setPaused(true)
    }

    /// Lines with Japanese the glossary does not know, normalized, for Apple Translation.
    private func unknownLines(_ lines: [String]) -> [String] {
        lines.map { translateLine($0, glossary: settings.glossary) }
            .filter(\.hasUnknownJapanese)
            .map(\.original)
    }

    private func release() {
        machineTranslations = [:]
        heldLines = nil
        tracker.reset()
        reader.setPaused(false)
    }

    /// Debug builds only: launch with `-demo card`, `-demo cash`, `-demo unclear`, `-demo menu` or
    /// `-demo dark` to check the screen in the simulator, which has no camera. Made-up lines, not real receipts.
    private static let demo: (lines: [String], held: Bool, dark: Bool)? = {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "demo") {
        case "card": return (["JR東日本", "2026年10月3日 09:12", "乗車券 ¥1,980", "合計 ¥1,980", "クレジット VISA", "************1234", "承認番号 004512"], true, false)
        case "cash": return (["ローソン 渋谷駅前店", "2026年10月5日 12:30", "弁当 ¥650", "ノート ¥220", "合計 ¥870", "現金 ¥1,000", "お釣り ¥130"], true, false)
        case "unclear": return (["領収書", "26/10/06", "合計 ¥500", "カード"], false, false)
        case "menu": return (["メニュー", "ラーメン 900"], false, false)
        case "dark": return (["..."], false, true)
        default: return nil
        }
        #else
        return nil
        #endif
    }()

    private static var currentYear: Int {
        Calendar(identifier: .gregorian).component(.year, from: Date())
    }

    @ViewBuilder
    private var camera: some View {
        switch reader.cameraState {
        case .starting, .running:
            CameraPreview(session: reader.session)
                .ignoresSafeArea()
        case .denied:
            message("Camera access is off.\nOpen Settings > Receipt Lens and turn on Camera.")
        case .unavailable:
            message("The camera could not start.")
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .foregroundStyle(.white)
    }
}

#Preview {
    ContentView()
        .environmentObject(SettingsStore())
}
