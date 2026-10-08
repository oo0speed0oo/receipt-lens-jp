import CoreGraphics

/// A piece of text read from the picture, with its box in Vision's normalized coordinates
/// (0 to 1, origin at the bottom left).
public struct TextPiece: Sendable {
    public var box: CGRect
    public var text: String

    public init(box: CGRect, text: String) {
        self.box = box
        self.text = text
    }
}

/// Joins pieces that sit at the same height (an item and its price) into one line,
/// and orders the lines from the top of the receipt down.
public func joinIntoRows(_ pieces: [TextPiece]) -> [String] {
    // A larger midY is higher on the receipt.
    let sorted = pieces.sorted { $0.box.midY > $1.box.midY }

    var rows: [[TextPiece]] = []
    for piece in sorted {
        if let first = rows.last?.first, abs(first.box.midY - piece.box.midY) < min(first.box.height, piece.box.height) / 2 {
            rows[rows.count - 1].append(piece)
        } else {
            rows.append([piece])
        }
    }
    return rows.map { row in
        row.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "  ")
    }
}
