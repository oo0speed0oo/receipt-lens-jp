// receipt-check: runs the same text reading and rules as the app on the photos in samples/,
// on this Mac, and reports how many receipts got the expected banner.
//
// Name each photo with the expected answer first: card-01.jpg, cash-02.heic, other-03.png,
// check-04.jpg (yellow), not-05.jpg (not a receipt). Photos without one of these are read but not scored.
//
// Nothing is written to disk. Receipt text is printed only with --show-text.
//
//   swift run receipt-check [folder] [--show-text]

import Foundation
import ImageIO
import ReceiptLensCore
import Vision

let arguments = Array(CommandLine.arguments.dropFirst())
let showText = arguments.contains("--show-text")
let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let folder = arguments.first { !$0.hasPrefix("--") }.map { URL(fileURLWithPath: $0) } ?? repoRoot.appendingPathComponent("samples")

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let rules: Rules
do {
    rules = try Rules.load(from: Data(contentsOf: repoRoot.appendingPathComponent("config/rules.json")))
} catch {
    fail("config/rules.json could not be read: \(error)")
}
let currentYear = Calendar(identifier: .gregorian).component(.year, from: Date())

let expectedBanner: [String: Banner] = ["card": .blue, "cash": .red, "other": .green, "check": .yellow, "not": .gray]
let imageTypes: Set<String> = ["jpg", "jpeg", "png", "heic", "heif"]

guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    .filter({ imageTypes.contains($0.pathExtension.lowercased()) })
    .sorted(by: { $0.lastPathComponent < $1.lastPathComponent }),
    !files.isEmpty
else {
    fail("No photos found in \(folder.path). Put receipt photos (.jpg, .png or .heic) there.")
}

/// Reads the text in a photo the same way the app does, honoring the photo's orientation.
func readLines(_ url: URL) -> [String]? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { return nil }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    let rawOrientation = properties?[kCGImagePropertyOrientation] as? UInt32 ?? 1
    let orientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up

    let request = VNRecognizeTextRequest()
    request.revision = VNRecognizeTextRequestRevision3
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["ja-JP", "en-US"]
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
    guard (try? handler.perform([request])) != nil else { return nil }
    let pieces = (request.results ?? []).compactMap { observation in
        observation.topCandidates(1).first.map { TextPiece(box: observation.boundingBox, text: $0.string) }
    }
    return joinIntoRows(pieces)
}

func describe(_ date: DateResult) -> String {
    guard let best = date.best else { return "no date" }
    var text = String(format: "%04d-%02d-%02d", best.date.year, best.date.month, best.date.day)
    switch best.weekdayMatches {
    case true?: text += " wd-ok"
    case false?: text += " wd-NO"
    case nil: break
    }
    return date.confidence == .low ? text + " (check)" : text
}

var scored = 0
var correct = 0
var failures: [String] = []

print("file".padding(toLength: 28, withPad: " ", startingAt: 0), "expected", "got     ", "date              ", "category", separator: "  ")
for file in files {
    let name = file.lastPathComponent
    let prefix = String(name.prefix { $0 != "-" && $0 != "_" }).lowercased()
    let expected = expectedBanner[prefix]
    guard let lines = readLines(file) else {
        print(name, " could not be read")
        continue
    }
    let result = readReceipt(lines: lines, rules: rules, currentYear: currentYear)
    let reasonNote: String = switch result.payment.reason {
    case .clear: ""
    case .notPrinted: " [not printed]"
    case .conflict: " [conflict]"
    case .notEnough: " [not enough]"
    }
    let category = (result.categories.found.isEmpty ? "-" :
        (result.categories.isMixed ? "Mixed: " : "") + result.categories.found.map(\.id).joined(separator: "+")) + reasonNote
    var mark = ""
    if let expected {
        scored += 1
        if expected == result.banner {
            correct += 1
            mark = "OK"
        } else {
            mark = "WRONG"
            failures.append(name)
        }
    }
    print(String(name.prefix(28)).padding(toLength: 28, withPad: " ", startingAt: 0),
          (expected?.rawValue ?? "?").padding(toLength: 8, withPad: " ", startingAt: 0),
          result.banner.rawValue.padding(toLength: 8, withPad: " ", startingAt: 0),
          describe(result.date).padding(toLength: 18, withPad: " ", startingAt: 0),
          category, mark, separator: "  ")
    if showText || (mark == "WRONG" && arguments.contains("--show-failures")) {
        let signals = result.payment.signals.map { "\($0.key.rawValue): \($0.value.joined(separator: ", "))" }.sorted()
        print("    payment words found: \(signals.isEmpty ? "none" : signals.joined(separator: " | "))")
        for line in lines { print("    | \(line)") }
    }
}

print("")
if scored > 0 {
    print("Banner correct: \(correct) of \(scored) (\(correct * 100 / scored)%)")
    if !failures.isEmpty { print("Wrong: \(failures.joined(separator: ", "))") }
} else {
    print("No photo names start with card-, cash-, other-, check- or not-, so nothing was scored.")
}
