import Foundation
import ReadAlign

private enum AllowanceCodingKeys: String, CodingKey {
    case after
    case heard
}

private struct PublishedQuirks: Decodable {
    let build: String
    let version: String
    let words: [String: [RecognizerQuirks.Allowance]]
}

/// Explicit spellings that one recognizer may return for particular written words.
///
/// Quirks repair a named build's repeatable transcription behavior; they are not
/// general rules of pronunciation or language.
public struct RecognizerQuirks: Sendable {
    /// One permitted heard spelling, optionally limited by the preceding written word.
    ///
    /// An empty `after` limits it to the start of a check, where no written word comes
    /// before: a take graded on its own begins there wherever it stands in the work.
    public struct Allowance: Decodable, Sendable, Hashable {
        /// Spelling returned by the recognizer.
        public let heard: String
        /// The preceding written word this allowance requires: `nil` for any, empty for
        /// none.
        public let after: String?

        /// Creates and normalizes one allowance.
        public init(heard: String, after: String? = nil) {
            self.heard = TranscriptAligner.normalize(heard)
            self.after = after.map(TranscriptAligner.normalize)
        }

        /// Decodes `{"heard": ..., "after": ...}`, reading past a field it does not know.
        public init(from decoder: Decoder) throws {
            let keyed = try decoder.container(keyedBy: AllowanceCodingKeys.self)
            self.init(
                heard: try keyed.decode(String.self, forKey: .heard),
                after: try keyed.decodeIfPresent(String.self, forKey: .after)
            )
        }
    }

    private let letterReplacements: [String: String]
    private let variants: [String: Set<Allowance>]

    /// A quirk set that permits no substitutions.
    public static let none = Self(allowances: [String: [Allowance]]())

    /// Creates quirks keyed by written spelling; keys and allowances are normalized.
    public init(allowances: [String: [Allowance]], letterReplacements: [String: String] = [:]) {
        self.letterReplacements = letterReplacements
        variants = allowances.reduce(into: [:]) { table, entry in
            table[TranscriptAligner.normalize(entry.key), default: []].formUnion(entry.value)
        }
    }

    /// Creates context-free quirks keyed by written spelling.
    public init(allowances: [String: [String]], letterReplacements: [String: String] = [:]) {
        self.init(
            allowances: allowances.mapValues { $0.map { Allowance(heard: $0) } },
            letterReplacements: letterReplacements
        )
    }

    /// Whether this set permits no recognizer substitutions.
    public var isEmpty: Bool { variants.isEmpty && letterReplacements.isEmpty }

    private func replacingLetters(_ word: String) -> String {
        word.map { letterReplacements[String($0)] ?? String($0) }.joined()
    }

    /// A published hearing table belongs to another recognizer build.
    public struct WrongBuild: Error, Equatable, CustomStringConvertible {
        /// The build the caller asked for.
        public let requested: String
        /// The build the table was published for.
        public let published: String
        public var description: String {
            "the hearing table was published for \(published), not \(requested)"
        }
    }

    /// Decodes the hearing table the server publishes for one recognizer build.
    ///
    /// The document is `{"build": ..., "version": ..., "words": {written: [allowance]}}`,
    /// each allowance `{"heard": ..., "after": ...}` with `after` optional. A missing
    /// field, another shape or another type is refused, and so is a table published for
    /// another build. A field the table does not know is read past, at any depth, so that
    /// a field the server adds later does not stop a build already installed. A key
    /// repeated within one object keeps one of its values; which one is not promised and
    /// may differ between ports. The table is read as UTF-8, with or without a byte order
    /// mark.
    ///
    /// This rests on a contract with the server: it may add a field, but never one that
    /// changes the meaning of a field read here, such as one that narrows an allowance,
    /// and it never renames or drops a field. An allowance whose `after` is misspelt is
    /// read as an allowance with no `after`, allowed after any word.
    ///
    /// An empty `after` holds only at the start of a check. A build that reads it as a
    /// word compares it with the word before and finds no match anywhere, so a table may
    /// serve it to builds that predate it: they lose the allowance, but never widen it.
    ///
    /// - Throws: ``NotUTF8`` for text in another encoding, `DecodingError` for another
    ///   shape, or ``WrongBuild``.
    public static func decode(_ data: Data, build: String) throws -> Self {
        let text = try ServedText.utf8(data)
        let published = try JSONDecoder().decode(PublishedQuirks.self, from: text)
        guard published.build == build else {
            throw WrongBuild(requested: build, published: published.build)
        }
        return Self(allowances: published.words)
    }

    /// Reports whether `heard` is an explicit allowance for `written` in this context.
    ///
    /// `preceding` is the written word just before `written`, `nil` when none is.
    public func allows(
        _ heard: String,
        forWritten written: String,
        after preceding: String? = nil
    )
        -> Bool
    {
        guard !isEmpty else { return false }
        return allowsNormalized(
            TranscriptAligner.normalize(heard),
            printed: TranscriptAligner.normalize(written),
            after: preceding.map(TranscriptAligner.normalize)
        )
    }

    func allowsNormalized(_ said: String, printed: String, after company: String?) -> Bool {
        if !letterReplacements.isEmpty, printed != said,
            replacingLetters(printed) == replacingLetters(said)
        {
            return true
        }
        guard let allowed = variants[printed] else { return false }
        let before = company ?? ""
        return allowed.contains { $0.heard == said && ($0.after == nil || $0.after == before) }
    }
}
