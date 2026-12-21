import Foundation
import ReadAlign

private struct AlignmentSpellings {
    private let normalize: (String) -> String
    private var values: [String: String] = [:]
    private var remainingBytes = 16_384

    init(normalize: @escaping (String) -> String) {
        self.normalize = normalize
    }

    mutating func spelling(_ word: String) -> String {
        if let known = values[word] { return known }
        let result = normalize(word)
        let bytes = word.utf8.count + result.utf8.count
        if bytes <= remainingBytes {
            remainingBytes -= bytes
            values[word] = result
        }
        return result
    }
}

/// Decides whether recognized words faithfully represent the printed words.
public enum SpokenWords {
    /// The alignment between written and heard words and the aligned pairs accepted.
    public struct Check: Sendable {
        /// Every pair made by the aligner, including refused pairs.
        public let matches: [WordMatch]

        /// Indices into ``matches`` that count as faithfully spoken.
        public let faithful: Set<Int>

        /// Creates a check from aligner matches and indices into `matches` that passed.
        ///
        /// - Precondition: Every index in `faithful` exists in `matches`.
        public init(matches: [WordMatch], faithful: Set<Int>) {
            self.matches = matches
            self.faithful = faithful
        }

        /// Maps each accepted written-word index to the first heard index in its match.
        public var pairs: [Int: Int] {
            faithful.reduce(into: [Int: Int]()) { result, index in
                let match = matches[index]
                for word in match.expected { result[word] = match.heard.lowerBound }
            }
        }
    }

    /// Aligns heard words with expected words and applies explicit recognizer quirks.
    ///
    /// `SpokenLineTracker.closeSimilarityThreshold` decides which words may be compared;
    /// acceptance still requires a faithful spelling, the full form `elisions` gives for an
    /// elided one, a number `numerals` reads as what was printed, or an explicit quirk. A
    /// listed full form or quirk also pairs its words however unlike they look.
    public static func check(
        expected: [String],
        heard: [String],
        quirks: RecognizerQuirks,
        elisions: Elisions,
        numerals: Numerals?
    ) -> Check {
        check(
            printed: (expected, nil),
            heard: heard,
            quirks: quirks,
            elisions: elisions,
            numerals: numerals
        )
    }

    static func check(
        printed: (words: [String], previous: String?),
        heard: [String],
        quirks: RecognizerQuirks,
        elisions: Elisions,
        numerals: Numerals?,
        normalize: @escaping (String) -> String = TranscriptAligner.normalize
    ) -> Check {
        let (expected, previous) = printed
        var spellings = AlignmentSpellings(normalize: normalize)
        let matches = TranscriptAligner.pair(
            expected: expected,
            heard: heard,
            threshold: SpokenLineTracker.closeSimilarityThreshold,
            equivalent: { written, said, preceding in
                let printedWord = spellings.spelling(written)
                let heardWord = spellings.spelling(said)
                let before = (preceding ?? previous).map { spellings.spelling($0) }
                return quirks.allowsNormalized(heardWord, printed: printedWord, after: before)
                    || elisions.allowsNormalized(heardWord, printed: printedWord)
            },
            numerals: numerals
        )
        var faithful: Set<Int> = []
        for (index, match) in matches.enumerated() {
            let said = heard[match.heard].joined(separator: " ")
            let written = expected[match.expected].joined(separator: " ")
            let before =
                match.expected.lowerBound > 0 ? expected[match.expected.lowerBound - 1] : previous
            if SpokenLineTracker.isFaithful(
                said,
                to: written,
                elisions: elisions,
                numerals: numerals
            )
                || quirks.allows(
                    heard[match.heard].joined(),
                    forWritten: expected[match.expected].joined(),
                    after: before
                )
            {
                faithful.insert(index)
            }
        }
        return Check(matches: matches, faithful: faithful)
    }
}
