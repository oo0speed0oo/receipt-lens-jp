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
import ReceiptLensCore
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
    private let photoOutput = AVCapturePhotoOutput()
    /// Kept alive until its photo has been read.
    private var photoReader: PhotoReader?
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

    /// The photo button: takes one sharp photo (with the flash if the scene needs it) and reads it.
    /// Much clearer than video in low light. The photo stays in memory and is never saved.
    func takePhoto(completion: @escaping ([String]) -> Void) {
        guard cameraState == .running, !photoOutput.connections.isEmpty else {
            completion([])
            return
        }
        let settings = AVCapturePhotoSettings()
        // Apple: the mode must be in supportedFlashModes, or capturePhoto raises an exception.
        if photoOutput.supportedFlashModes.contains(.auto) { settings.flashMode = .auto }
        settings.photoQualityPrioritization = photoOutput.maxPhotoQualityPrioritization
        let reader = PhotoReader { [weak self] lines in
            Task { @MainActor in
                self?.photoReader = nil
                completion(lines)
            }
        }
        photoReader = reader
        let output = photoOutput
        FrameReader.sessionQueue.async { output.capturePhoto(with: settings, delegate: reader) }
    }

    /// Settings that help reading a receipt held close, especially in dim rooms.
    /// Each one is checked for support first, as Apple's documentation requires.
    nonisolated private static func tuneForReceipts(_ camera: AVCaptureDevice) {
        guard (try? camera.lockForConfiguration()) != nil else { return }
        defer { camera.unlockForConfiguration() }
        if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
        if camera.isAutoFocusRangeRestrictionSupported { camera.autoFocusRangeRestriction = .near }
        if camera.isLowLightBoostSupported { camera.automaticallyEnablesLowLightBoostWhenAvailable = true }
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
        let photoOutput = photoOutput
        FrameReader.sessionQueue.async {
            if session.inputs.isEmpty {
                Self.tuneForReceipts(camera)
                session.beginConfiguration()
                session.sessionPreset = .high
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                // Luma plane first, so brightness can be measured cheaply.
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
                output.setSampleBufferDelegate(frameReader, queue: FrameReader.frameQueue)
                if session.canAddInput(input) { session.addInput(input) }
                if session.canAddOutput(output) { session.addOutput(output) }
                if session.canAddOutput(photoOutput) {
                    session.addOutput(photoOutput)
                    // Set before the session starts (changing it later rebuilds the session).
                    photoOutput.maxPhotoQualityPrioritization = .quality
                }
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

    static func makeRequest() -> VNRecognizeTextRequest {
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
        let pieces = (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first.map { TextPiece(box: observation.boundingBox, text: $0.string) }
        }
        onLines?(joinIntoRows(pieces), isDark)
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
}

/// Reads the text in one photo. The photo is only held in memory while it is read.
nonisolated final class PhotoReader: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: ([String]) -> Void

    init(completion: @escaping ([String]) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let image = photo.cgImageRepresentation() else {
            completion([])
            return
        }
        let raw = photo.metadata[kCGImagePropertyOrientation as String] as? UInt32 ?? CGImagePropertyOrientation.right.rawValue
        let orientation = CGImagePropertyOrientation(rawValue: raw) ?? .right
        FrameReader.frameQueue.async {
            let request = FrameReader.makeRequest()
            let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
            guard (try? handler.perform([request])) != nil else {
                self.completion([])
                return
            }
            let pieces = (request.results ?? []).compactMap { observation in
                observation.topCandidates(1).first.map { TextPiece(box: observation.boundingBox, text: $0.string) }
            }
            self.completion(joinIntoRows(pieces))
        }
    }
}
