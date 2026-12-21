import Testing

@testable import ReadAloudKit

@Test func alignmentTiming() {
    let expected = "That censures falsely what they see aright".split(separator: " ").map(
        String.init
    )
    let heard = Array(expected.dropLast()) + ["arright"]
    let quirks = RecognizerQuirks(allowances: ["aright": ["arright"]])
    func check() -> SpokenWords.Check {
        SpokenWords.check(
            expected: expected,
            heard: heard,
            quirks: quirks,
            elisions: .none,
            numerals: nil
        )
    }
    #expect(check().pairs.count == expected.count)
    let samples = (0..<50).map { _ in
        let start = ContinuousClock.now
        let result = check()
        let elapsed = start.duration(to: .now)
        #expect(result.pairs.count == expected.count)
        return elapsed
    }.sorted()
    print("Median alignment time", (samples[24] + samples[25]) / 2)
}
