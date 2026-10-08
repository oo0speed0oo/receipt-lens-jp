import Foundation

/// One run through the quiz words. "Again" sends a card to the back; "Got it" removes it.
/// Nothing about the quiz is saved.
public struct QuizSession: Sendable, Equatable {
    public private(set) var remaining: [StudyWord]
    public private(set) var answered = 0

    public init(words: [StudyWord], shuffle: Bool = true) {
        let quizWords = words.filter(\.inQuiz)
        remaining = shuffle ? quizWords.shuffled() : quizWords
    }

    public var current: StudyWord? { remaining.first }
    public var isFinished: Bool { remaining.isEmpty }

    public mutating func answer(knewIt: Bool) {
        guard !remaining.isEmpty else { return }
        let card = remaining.removeFirst()
        answered += 1
        if !knewIt { remaining.append(card) }
    }
}
