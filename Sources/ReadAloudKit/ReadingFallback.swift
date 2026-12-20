import ReadAlign

/// A second comparison used only after the strict reading has failed.
public struct ReadingFallback: Sendable {
    private let quirks: RecognizerQuirks
    private let numerals: Numerals?
    private let accepted: @Sendable (Gap) -> Set<Int>

    /// Words between faithful matches. All indices refer to the original word lists.
    public struct Gap: Sendable {
        public let expected: ArraySlice<String>
        public let heard: ArraySlice<String>
        public let matches: [WordMatch]
    }

    /// Return the printed indices to credit. Only indices inside this gap count.
    /// A gap with no heard words always fails without invoking the closure.
    public init(
        quirks: RecognizerQuirks,
        numerals: Numerals?,
        accepted: @escaping @Sendable (Gap) -> Set<Int>
    ) {
        self.quirks = quirks
        self.numerals = numerals
        self.accepted = accepted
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
        var printed = 0
        var spoken = 0
        var pending = [WordMatch]()
        func review(to end: Int, before limit: Int) {
            guard printed < end, spoken < limit else { return }
            let gap = Gap(
                expected: expected[printed..<end],
                heard: heard[spoken..<limit],
                matches: pending
            )
            for word in accepted(gap) where gap.expected.indices.contains(word) {
                checks[word] = .correct
            }
        }
        for (index, match) in second.matches.enumerated() {
            if second.faithful.contains(index) {
                review(to: match.expected.lowerBound, before: match.heard.lowerBound)
                pending.removeAll()
                for word in match.expected { checks[word] = .correct }
                printed = match.expected.upperBound
                spoken = match.heard.upperBound
            } else {
                pending.append(match)
                if match.expected.count == match.heard.count {
                    for word in match.expected { checks[word] = .close }
                }
            }
        }
        review(to: expected.count, before: heard.count)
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
                printed: (
                    Array(expected[printed..<end]), printed > 0 ? expected[printed - 1] : nil
                ),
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
