import ReadAlign
import Testing
import os

@testable import ReadAloudKit

struct TrackerCases: Codable {
    let tests: [TrackerCase]
    let fallbacks: [FallbackCase]
    let corrections: [CorrectionCase]

    static var file: Self {
        get throws { try Cases.loadRefusingUnreadKeys("tracker_tests.yaml", as: Self.self) }
    }

    static var all: [TrackerCase] {
        get throws { try file.tests }
    }

    static var allCorrections: [CorrectionCase] {
        get throws { try file.corrections }
    }
}

struct CorrectionCase: NamedCase {
    let name: String
    let lines: [String]
    let quirks: [String: [AllowanceEntry]]?
    let interiorMarks: String
    let elisions: [String: [String]]?
    let heard: String
    let corrected: String

    private enum CodingKeys: String, CodingKey {
        case name, lines, quirks, elisions, heard, corrected
        case interiorMarks = "interior_marks"
    }
}

struct ExpectedAttempt: Codable, Sendable {
    let word: String
    let check: WordCheck
}

struct TrackerCase: NamedCase {
    let name: String
    let lines: [String]
    let quirks: [String: [AllowanceEntry]]?
    let interiorMarks: String
    let elisions: [String: [String]]?
    let language: String?
    let lineLengths: [Int]
    let heard: String?
    let checks: [WordCheck]?
    let complete: Bool?
    let allWrong: Bool?
    let attempts: [ExpectedAttempt]?
    let untried: [String]?

    private enum CodingKeys: String, CodingKey {
        case name, lines, quirks, elisions, language, heard, checks, complete, attempts, untried
        case interiorMarks = "interior_marks"
        case allWrong = "all_wrong"
        case lineLengths = "line_lengths"
    }

    var tracker: SpokenLineTracker {
        SpokenLineTracker(
            lines: lines,
            quirks: Cases.quirks(quirks),
            elisions: Cases.elisions(elisions),
            tokenizer: Cases.tokenizer(interiorMarks: interiorMarks),
            numerals: language.flatMap(Numerals.init(language:))
        )
    }
}

struct FallbackCase: NamedCase {
    struct Gap: Codable, Sendable {
        let printed: Int
        let spoken: Int
        let expected: [String]
        let heard: [String]
        let matches: [[Int]]
        let accept: [Int]
    }
    let name: String
    let line: String
    let heard: String
    let quirks: [String: [AllowanceEntry]]?
    let gaps: [Gap]
    let checks: [WordCheck]
}

struct SpokenLineTrackerTests {
    @Test(arguments: try TrackerCases.file.fallbacks)
    func checksGaps(_ sample: FallbackCase) {
        let starts = OSAllocatedUnfairLock(initialState: [Int]())
        let quirks = Cases.quirks(sample.quirks)
        let fallback = ReadingFallback(quirks: quirks, numerals: nil) { gap in
            starts.withLock { $0.append(gap.expected.startIndex) }
            guard
                let wanted = sample.gaps.first(where: { $0.printed == gap.expected.startIndex })
            else {
                Issue.record("Unexpected gap")
                return []
            }
            #expect(gap.heard.startIndex == wanted.spoken)
            #expect(Array(gap.expected) == wanted.expected)
            #expect(Array(gap.heard) == wanted.heard)
            let matches = gap.matches.map {
                [
                    $0.expected.lowerBound, $0.expected.upperBound, $0.heard.lowerBound,
                    $0.heard.upperBound
                ]
            }
            #expect(matches == wanted.matches)
            return Set(wanted.accept)
        }
        let tracker = SpokenLineTracker(
            line: sample.line,
            quirks: .none,
            elisions: .none,
            tokenizer: Cases.tokenizer(interiorMarks: ""),
            numerals: nil,
            fallback: fallback
        )
        #expect(tracker.progress(heard: sample.heard).checks == sample.checks)
        #expect(starts.withLock { $0 } == sample.gaps.map(\.printed))
    }

    @Test(arguments: try TrackerCases.all)
    func checksTheReading(_ example: TrackerCase) throws {
        let tracker = example.tracker
        #expect(tracker.lineLengths == example.lineLengths)
        if let untried = example.untried {
            #expect(tracker.untriedWordStates == (try untried.map(WordReadingState.named)))
        }
        guard let heard = example.heard else { return }
        let progress = tracker.progress(heard: heard)

        let checks = try #require(example.checks, "a heard case pins its checks")
        let complete = try #require(example.complete as Bool?, "and whether it is complete")
        let allWrong = try #require(example.allWrong as Bool?, "and whether it is all wrong")
        #expect(progress.checks == checks)
        #expect(progress.isComplete == complete)
        #expect(progress.isAllWrong == allWrong)
        if let attempts = example.attempts {
            #expect(
                tracker.attempts(in: progress)
                    == attempts.map { WordAttempt(word: $0.word, check: $0.check) }
            )
        }
    }

    @Test(arguments: try TrackerCases.allCorrections)
    func answersWithTheTableApplied(_ example: CorrectionCase) {
        let tracker = SpokenLineTracker(
            lines: example.lines,
            quirks: Cases.quirks(example.quirks),
            elisions: Cases.elisions(example.elisions),
            tokenizer: Cases.tokenizer(interiorMarks: example.interiorMarks),
            numerals: nil
        )

        #expect(tracker.corrected(example.heard) == example.corrected)
    }
}
