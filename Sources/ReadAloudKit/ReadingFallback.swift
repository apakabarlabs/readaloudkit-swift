import ReadAlign

/// A second comparison used only after the strict reading has failed.
public struct ReadingFallback: Sendable {
    private let quirks: RecognizerQuirks
    private let numerals: Numerals?
    private let accepts: @Sendable (Int, String, String) -> Bool

    /// The predicate receives a printed word index and the two aligned spellings.
    public init(
        quirks: RecognizerQuirks,
        numerals: Numerals?,
        accepts: @escaping @Sendable (Int, String, String) -> Bool
    ) {
        self.quirks = quirks
        self.numerals = numerals
        self.accepts = accepts
    }

    func progress(
        expected: [String],
        heard: [String],
        elisions: Elisions,
        first: SpokenWords.Check
    ) -> SpokenLineTracker.Progress {
        let second = first.refined(
            expected: expected,
            heard: heard,
            quirks: quirks,
            elisions: elisions,
            numerals: numerals
        )
        var checks = [WordCheck](repeating: .wrong, count: expected.count)
        for (index, match) in second.matches.enumerated() {
            if second.faithful.contains(index) {
                for word in match.expected { checks[word] = .correct }
            } else if match.expected.count == match.heard.count {
                for (word, other) in zip(match.expected, match.heard) {
                    checks[word] = .close
                    if accepts(word, expected[word], heard[other]) { checks[word] = .correct }
                }
            }
        }
        return SpokenLineTracker.Progress(checks: checks)
    }
}

extension SpokenWords.Check {
    /// Realigns only the gaps between faithful matches, without reusing a spoken word.
    public func refined(
        expected: [String],
        heard: [String],
        quirks: RecognizerQuirks,
        elisions: Elisions,
        numerals: Numerals?
    ) -> Self {
        var printed = 0
        var spoken = 0
        var result = [WordMatch]()
        var accepted = Set<Int>()
        func gap(to end: Int, before limit: Int) {
            guard printed < end, spoken < limit else { return }
            let part = SpokenWords.check(
                expected: Array(expected[printed..<end]),
                heard: Array(heard[spoken..<limit]),
                quirks: quirks,
                elisions: elisions,
                numerals: numerals
            )
            for (index, match) in part.matches.enumerated() {
                if part.faithful.contains(index) { accepted.insert(result.count) }
                result.append(
                    WordMatch(
                        expected: (printed + match.expected.lowerBound)..<(printed
                            + match.expected.upperBound),
                        heard: (spoken + match.heard.lowerBound)..<(spoken + match.heard.upperBound)
                    )
                )
            }
        }
        for index in faithful.sorted() {
            let match = matches[index]
            gap(to: match.expected.lowerBound, before: match.heard.lowerBound)
            accepted.insert(result.count)
            result.append(match)
            printed = match.expected.upperBound
            spoken = match.heard.upperBound
        }
        gap(to: expected.count, before: heard.count)
        return Self(matches: result, faithful: accepted)
    }
}
