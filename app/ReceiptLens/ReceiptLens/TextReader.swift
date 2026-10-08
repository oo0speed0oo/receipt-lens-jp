//
//  TextReader.swift
//  ReceiptLens
//
//  Runs the camera and reads text from each frame with Apple's Vision framework,
//  on the phone. Frames and recognized text are kept in memory only: nothing is
//  written to disk or logged (CLAUDE.md rules 1 and 2).
//

import AVFoundation
import Combine
import Vision

/// What the screen shows: the camera state and the latest lines read.
final class TextReader: ObservableObject {
    enum CameraState {
        case starting
        case running
        case denied
        case unavailable
    }

    @Published private(set) var cameraState: CameraState = .starting
    @Published private(set) var lines: [String] = []
    /// True when Vision lists ja-JP as a language it can read on this phone.
    let japaneseSupported: Bool

    let session = AVCaptureSession()
    private let frameReader = FrameReader()

    init() {
        japaneseSupported = FrameReader.supportsJapanese()
        frameReader.onLines = { [weak self] lines in
            Task { @MainActor in self?.lines = lines }
        }
    }

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { self.configureAndRun() } else { self.cameraState = .denied }
                }
            }
        default:
            cameraState = .denied
        }
    }

    func stop() {
        let session = session
        FrameReader.sessionQueue.async { session.stopRunning() }
    }

    private func configureAndRun() {
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: camera)
        else {
            cameraState = .unavailable
            return
        }
        let session = session
        let frameReader = frameReader
        FrameReader.sessionQueue.async {
            if session.inputs.isEmpty {
                session.beginConfiguration()
                session.sessionPreset = .high
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(frameReader, queue: FrameReader.frameQueue)
                if session.canAddInput(input) { session.addInput(input) }
                if session.canAddOutput(output) { session.addOutput(output) }
                session.commitConfiguration()
            }
            session.startRunning()
            let running = session.isRunning
            Task { @MainActor in self.cameraState = running ? .running : .unavailable }
        }
    }
}

/// Receives camera frames on a background queue and turns them into lines of text.
nonisolated final class FrameReader: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    static let sessionQueue = DispatchQueue(label: "ReceiptLens.session")
    static let frameQueue = DispatchQueue(label: "ReceiptLens.frames")

    /// Called on the frame queue with the lines read, top to bottom.
    var onLines: (([String]) -> Void)?

    /// Read at most a few frames a second; accurate Japanese reading is slow.
    private let minimumInterval: TimeInterval = 0.4
    private var lastRead = Date.distantPast

    static func supportsJapanese() -> Bool {
        let request = makeRequest()
        let languages = (try? request.supportedRecognitionLanguages()) ?? []
        return languages.contains("ja-JP")
    }

    private static func makeRequest() -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest()
        request.revision = VNRecognizeTextRequestRevision3
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ja-JP", "en-US"]
        request.usesLanguageCorrection = true
        return request
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = Date()
        guard now.timeIntervalSince(lastRead) >= minimumInterval,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        lastRead = now

        let request = Self.makeRequest()
        // The back camera delivers frames sideways; .right makes them upright for a phone held in portrait.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right)
        guard (try? handler.perform([request])) != nil else { return }
        onLines?(Self.rows(from: request.results ?? []))
    }

    /// Joins pieces of text that sit at the same height (an item and its price) into one line,
    /// and orders the lines from the top of the receipt down.
    static func rows(from observations: [VNRecognizedTextObservation]) -> [String] {
        let pieces = observations.compactMap { observation -> (box: CGRect, text: String)? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return (observation.boundingBox, text)
        }
        // Vision boxes start at the bottom left, so a larger midY is higher on the receipt.
        let sorted = pieces.sorted { $0.box.midY > $1.box.midY }

        var rows: [[(box: CGRect, text: String)]] = []
        for piece in sorted {
            if let last = rows.last?.first, abs(last.box.midY - piece.box.midY) < min(last.box.height, piece.box.height) / 2 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows.map { row in
            row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ")
        }
    }
}
