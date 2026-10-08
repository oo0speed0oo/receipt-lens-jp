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
    /// True when the picture is too dark to read well.
    @Published private(set) var isDark = false
    @Published private(set) var torchOn = false
    private(set) var hasTorch = false
    /// True when Vision lists ja-JP as a language it can read on this phone.
    let japaneseSupported: Bool

    let session = AVCaptureSession()
    private let frameReader = FrameReader()
    private var camera: AVCaptureDevice?

    init() {
        japaneseSupported = FrameReader.supportsJapanese()
        frameReader.onLines = { [weak self] lines, isDark in
            Task { @MainActor in
                self?.lines = lines
                self?.isDark = isDark
            }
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
        torchOn = false
    }

    /// While paused, frames are not read, so the lines on screen stay as they are (auto-hold and freeze).
    func setPaused(_ paused: Bool) {
        frameReader.isPaused = paused
    }

    /// The light button: turns the camera torch on or off.
    func toggleTorch() {
        guard let camera, camera.hasTorch, camera.isTorchAvailable, (try? camera.lockForConfiguration()) != nil else { return }
        defer { camera.unlockForConfiguration() }
        let turnOn = camera.torchMode != .on
        camera.torchMode = turnOn ? .on : .off
        torchOn = turnOn
    }

    private func configureAndRun() {
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: camera)
        else {
            cameraState = .unavailable
            return
        }
        self.camera = camera
        hasTorch = camera.hasTorch
        let session = session
        let frameReader = frameReader
        FrameReader.sessionQueue.async {
            if session.inputs.isEmpty {
                session.beginConfiguration()
                session.sessionPreset = .high
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                // Luma plane first, so brightness can be measured cheaply.
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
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

    /// Called on the frame queue with the lines read, top to bottom, and whether the picture is dark.
    var onLines: (([String], Bool) -> Void)?
    /// Set from the main thread; read on the frame queue. A stale read only skips or reads one extra frame.
    var isPaused = false

    /// Average brightness (0 to 255) below which the picture counts as dark. Check on a real phone.
    private let darkThreshold: Double = 45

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
        guard !isPaused, now.timeIntervalSince(lastRead) >= minimumInterval,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        lastRead = now

        let request = Self.makeRequest()
        // The back camera delivers frames sideways; .right makes them upright for a phone held in portrait.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right)
        let isDark = Self.averageBrightness(of: pixelBuffer) < darkThreshold
        guard (try? handler.perform([request])) != nil else { return }
        onLines?(Self.rows(from: request.results ?? []), isDark)
    }

    /// Samples the brightness (luma) plane on a coarse grid. Nothing is kept.
    static func averageBrightness(of pixelBuffer: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard CVPixelBufferGetPlaneCount(pixelBuffer) > 0,
              let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)
        else { return 255 }
        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        var total = 0
        var count = 0
        for y in stride(from: 0, to: height, by: 16) {
            for x in stride(from: 0, to: width, by: 16) {
                total += Int(bytes[y * rowBytes + x])
                count += 1
            }
        }
        return count == 0 ? 255 : Double(total) / Double(count)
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
