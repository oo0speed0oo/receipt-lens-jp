//
//  ContentView.swift
//  ReceiptLens
//
//  The scan screen: live camera behind, with the banner, lines and category on top.
//

import ReceiptLensCore
import SwiftUI

struct ContentView: View {
    @StateObject private var reader = TextReader()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let lines = Self.demoLines ?? reader.lines
        let result = lines.isEmpty ? nil : readReceipt(lines: lines, rules: AppConfig.rules, currentYear: Self.currentYear)

        ZStack {
            if Self.demoLines == nil {
                camera
            } else {
                Color.black.ignoresSafeArea()
            }
            VStack(spacing: 10) {
                BannerView(result: result)
                if lines.isEmpty {
                    // Leave the middle clear so the receipt can be lined up.
                    Spacer()
                } else {
                    LinesPanel(lines: lines, result: result)
                }
                HStack {
                    CategoryLabel(categories: result?.categories)
                    Spacer()
                }
                if !reader.japaneseSupported {
                    Text("Japanese reading is not supported on this phone")
                        .font(.footnote.bold())
                        .foregroundStyle(.red)
                }
            }
            .padding(12)
        }
        .onAppear { reader.start() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { reader.start() } else { reader.stop() }
        }
    }

    /// Debug builds only: launch with `-demo card`, `-demo cash` or `-demo unclear` to check the
    /// screen in the simulator, which has no camera. Made-up lines, not real receipts.
    private static let demoLines: [String]? = {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "demo") {
        case "card": return ["JR東日本", "2026年10月3日 09:12", "乗車券 ¥1,980", "合計 ¥1,980", "クレジット VISA", "承認番号 004512"]
        case "cash": return ["ランチ", "2026年10月5日 12:30", "弁当 ¥650", "ノート ¥220", "合計 ¥870", "現金 ¥1,000", "お釣り ¥130"]
        case "unclear": return ["領収書", "26/10/06", "合計 ¥500", "カード"]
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
}
