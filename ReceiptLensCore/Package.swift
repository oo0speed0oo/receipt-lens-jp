// swift-tools-version: 6.0
// ReceiptLensCore: pure functions from lines of receipt text to a result.
// No UI, no camera, no network. Run the tests on the Mac with `swift test`.

import PackageDescription

let package = Package(
    name: "ReceiptLensCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "ReceiptLensCore", targets: ["ReceiptLensCore"]),
        // Mac-only tool that checks the rules against the photos in samples/ (Step 9).
        .executable(name: "receipt-check", targets: ["ReceiptCheck"]),
    ],
    targets: [
        .target(name: "ReceiptLensCore"),
        .executableTarget(name: "ReceiptCheck", dependencies: ["ReceiptLensCore"]),
        .testTarget(name: "ReceiptLensCoreTests", dependencies: ["ReceiptLensCore"]),
    ]
)
