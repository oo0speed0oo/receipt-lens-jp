//
//  ContentView.swift
//  ReceiptLens
//
//  Step 2: camera on top, the Japanese lines it reads underneath as plain text.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var reader = TextReader()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            camera
                .frame(maxHeight: .infinity)
            Text(reader.japaneseSupported ? "Japanese reading: supported on this phone" : "Japanese reading: NOT supported on this phone")
                .font(.footnote.bold())
                .foregroundStyle(reader.japaneseSupported ? Color.secondary : Color.red)
                .padding(.vertical, 6)
            linesList
                .frame(maxHeight: .infinity)
        }
        .onAppear { reader.start() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { reader.start() } else { reader.stop() }
        }
    }

    @ViewBuilder
    private var camera: some View {
        switch reader.cameraState {
        case .starting, .running:
            CameraPreview(session: reader.session)
                .ignoresSafeArea(edges: .top)
        case .denied:
            message("Camera access is off.\nOpen Settings > Receipt Lens and turn on Camera.")
        case .unavailable:
            message("The camera could not start.")
        }
    }

    private var linesList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if reader.lines.isEmpty {
                    Text("Point the camera at a receipt.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(reader.lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .background(Color(.secondarySystemBackground))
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
