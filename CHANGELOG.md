# Changelog

ReadAloudKit checks a reading aloud of a printed text against that text: which written
words were said, where in the text the reader is, and when each word sounds in a
recorded narration.

## 0.10.0

### Fixed

- A hearing table may vouch for a spelling with a figure that stands for two written
  words, such as `fall4` for "fall for": both words are now accepted. This needs
  ReadAlign 0.33.0, which this version requires.

### Upgrading

- No code changes. Hearing tables need no change.

## 0.9.0

### Added

- An allowance in a hearing table can hold only at the start of a check: give it an
  empty `after`. It accepts the first word of a take graded on its own, and not the
  same word after any other written word. `allows` without `after` asks about that
  start.

### Upgrading

- Hearing tables need no change. A table that scopes an allowance this way is safe
  for older versions: they apply it nowhere, so a reading that needs it is refused
  there, but no other reading is accepted.

## 0.8.1

### Changed

- When matching speech to printed text, ReadAloudKit now reuses each normalized
  spelling for the duration of one alignment. Matches and scores stay the same.
  You can keep your existing code and hearing tables.

## 0.8.0

### Changed

- `ReadingFallback` now lets you check a whole gap between accepted words, even
  when the recogniser split one word or joined several. A gap without speech
  cannot earn credit.

### Fixed

- A spelling rule conditioned on the previous word now works at the start of
  a gap, even when the first pass already accepted that previous word.

### Upgrading

- Replace the `accepts` predicate with an `accepted` callback. It receives a gap
  with printed words (`expected`), spoken words (`heard`) and aligned pairs
  (`matches`). Return a set of printed word indices instead of a Boolean.
  All indices start at zero in the original lists and keep their values inside
  the gap. The tracker ignores indices outside the gap.
  To keep a one-to-one rule, iterate over `gap.matches` and compare the words
  at each pair of indices. You can also credit words without an aligned pair.
  For example, for “blue sea bird” heard as “blue seaburd”, the callback can
  return indices 1 and 2 after checking the joined spelling.
- If you do not use `ReadingFallback`, no changes are needed.

## 0.7.0

### Added

- Pass a `ReadingFallback` to `SpokenLineTracker` to retry incomplete readings in
  `progress`. The second pass keeps accepted pairs and realigns the gaps between
  them. It leaves `corrected` unchanged. Call `SpokenWords.Check.refined` to use
  this alignment directly.

- `RecognizerQuirks` accepts an optional `letterReplacements` table. It compares both
  spellings using the supplied lowercase letters while preserving the original text.

### Changed

- `SpokenWords.check` keeps word boundaries when comparing multiword number readings.
- If you pass a tracker or quirks initializer as a function, use a closure to
  supply the new optional arguments. Direct calls can omit them.

## 0.6.0

### Added

- A number counts as said whichever way it is written: printed `twelve dollars` heard as
  `$12`, printed `mil novecientos noventa y seis` heard as `1996`, printed `„25. maj”`
  heard as `dvadeset peti`. A reader who says a different number is not credited, and
  neither is one whose recogniser wrote figures for words when no language is given.
  How a language says a number is ReadAlign's `numbers.yaml`; `eng`, `spa` and `srp` are
  there.

### Changed

- `SpokenLineTracker(line:…)`, `SpokenLineTracker(lines:…)`, `SpokenWords.check` and
  `SpokenLineTracker.isFaithful` take `numerals` with no default, as they take
  `elisions`: pass `Numerals(language:)` from ReadAlign for the language of the lines,
  or `nil` for a language it does not describe.

  Before:

  ```swift
  SpokenLineTracker(lines: lines, quirks: quirks, elisions: elisions, tokenizer: tokenizer)
  ```

  After:

  ```swift
  let tracker = SpokenLineTracker(
      lines: lines,
      quirks: quirks,
      elisions: elisions,
      tokenizer: tokenizer,
      numerals: Numerals(language: "eng")
  )
  ```

- `WordTokenizer` keeps figures in a word, wherever they stand, with a punctuation mark
  between two figures and a currency sign, `%` or `‰` beside them: `4.30`, `$12`, `10%`,
  `21st` are one word each. Before, figures were not part of any word and a printed
  number in figures could not be said at all. A line with figures now has more words, so
  its word indices and `lineLengths` change, and a `NarrationAlignment` built before
  0.6.0 from text with figures is refused with `wordCountMismatch` until it is built
  again. Where `numerals` is `nil`, printed figures are credited only to the same
  figures, so a reader who says `twelve` for a printed `12` does not finish the line.
- `TranscriptAligner.timings` takes no numerals: a narrator who says a printed number in
  words leaves it unmatched, and it is given time as unmatched words are.
- ReadAlign 0.25.0 changes what counts as the same word, and quirks and elisions reach
  it through `equivalent`: `$12` is no longer `12`, `COVID-19` is no longer a heard
  `COVID`, and a quirk keyed by the letters of a word with figures no longer applies.
  Its notes list the rest.
- `SpokenWords.check` no longer takes `threshold`; it compares words at the tracker's
  close-similarity threshold, which was its default and which no caller changed.
- The package now needs ReadAlign 0.25.0 or later, where numbers are read.

## 0.5.0

### Changed

- `SpokenLineTracker` counts printed words as said when the recogniser wrote any number
  of them as one word: "I am a nurse at the hospital." heard as "I am anurseat the
  hospital.", or "Dobro jutro, kako ste danas?" heard as "Dobrojutrokakostedanas?". The
  heard word must be those printed words written together, letter for letter and in
  order; case, punctuation and accents on Latin letters are ignored, as in every match,
  and no other letter may differ. Before, three or more printed words written as one
  came back as missed unless the `RecognizerQuirks` hearing table listed them.
- The package now needs ReadAlign 0.24.0 or later, where this match lives. The API is
  unchanged; only checks change, and only where a recogniser wrote three or more words
  as one.

## 0.4.0

### Added

- `SpokenLineTracker.corrected(_:)`: a transcript with the tracker's hearing table
  applied, the answer a recogniser gives once it carries its own table. Every span the
  table lets stand for printed words comes back in the printed spelling; the rest,
  case and punctuation included, stays as heard. A full form the work lists for an
  elided spelling is left as heard, since saying it already counts as saying the
  printed word. Call it with the table of the build that heard the transcript, then
  check the result with `RecognizerQuirks.none`, as you would a transcript from a
  server that applies its own table.

## 0.3.0

The updated examples below include the `numerals` argument required since 0.6.0.
Omit it when targeting 0.3.0 through 0.5.0.

Two JSON documents your server may publish are read here: a *narration alignment*, the
start and end time of every word in a recorded reading, and a *hearing table*, the
spellings one speech-recognition model build is known to write for particular words
(a modern spelling for an old one, say). `RecognizerQuirks` holds a hearing table.

### Added

- `Elisions`: the elided spellings your text prints, words with a letter left out such
  as `tatter’d`, each with the full forms a recogniser writes for it, such as
  `tattered`. Any of a spelling's full forms counts as saying it. `Elisions.none` lists
  no elision.
- `PublishedAlignment`: a narration alignment together with the version string it was
  published under.
- `UnknownStageState`, thrown by `StageState(stored:)`; see Changed.
- `NotUTF8`, thrown when a narration alignment or hearing table is not UTF-8 text. A
  byte order mark at the start is accepted. A second byte order mark, a lone surrogate
  escaped in a string, and a control character written raw inside a string are refused
  with a `DecodingError`, as JSON forbids them.

### Changed

- `StageState`, where one stage of a staged reading drill stands, is restored from its
  stored number by `StageState(stored:)`, which now throws `UnknownStageState` for a
  number other than 0, 1 or 2, such as one a newer version of your app wrote. It used
  to crash the app; what to show instead is now your decision.

  Before:

  ```swift
  let stage = StageState(stored: raw)
  ```

  After:

  ```swift
  let stage = try StageState(stored: raw)
  ```

- `NarrationAlignment.sonnet: Int` is now `piece: String`, and the JSON key `sonnet` is
  now `piece`: a text names its pieces by ids of its own, and a play or a book of poems
  has no sonnet numbers.

  Before:

  ```swift
  NarrationAlignment(sonnet: 18, duration: 4, words: words, recording: recording)
  ```

  ```json
  {"sonnet": 18, "duration": 4, "words": [...]}
  ```

  After:

  ```swift
  NarrationAlignment(piece: "18", duration: 4, words: words, recording: recording)
  ```

  ```json
  {"piece": "18", "duration": 4, "words": [...]}
  ```

- `SpokenLineTracker` keeps the tokenizer it was created with, as `tokenizer`, and
  `progress(heard:)` splits the transcript with it. `progress(heard:tokenizer:)` is
  removed: a transcript split by another rule than the printed lines cannot be matched
  against them word for word.

  Before:

  ```swift
  let tracker = SpokenLineTracker(lines: lines, tokenizer: tokenizer)
  let progress = tracker.progress(heard: transcript, tokenizer: tokenizer)
  ```

  After:

  ```swift
  let tracker = SpokenLineTracker(
      lines: lines,
      quirks: .none,
      elisions: .none,
      tokenizer: tokenizer,
      numerals: nil
  )
  let progress = tracker.progress(heard: transcript)
  ```

- No argument defaults to English or to Latin script any more, so the same code serves
  texts in other languages. These now take a `tokenizer` with no default:
  `SpokenLineTracker(line:…)`, `SpokenLineTracker(lines:…)`,
  `SpokenLineTracker.wordsPerLine(of:tokenizer:)`,
  `NarrationAlignment.timings(for:tokenizer:)` and
  `NarrationTimeline.estimate(for:duration:tokenizer:weighting:)`. The estimate also
  takes its `weighting`, the language's rule for how long each word takes to say, with
  no default, and `TranscriptAligner.timings` gains a required `weighting`. The English
  weighting that used to be the default is `EnglishSyllableWeighting()` from ReadAlign;
  to name it, add readalign-swift to your package and `import ReadAlign`.

  Before:

  ```swift
  SpokenLineTracker(lines: lines)
  NarrationTimeline.estimate(for: passage, duration: duration)
  TranscriptAligner.timings(for: words, heard: heard, duration: duration)
  ```

  After:

  ```swift
  let tokenizer = WordTokenizer(interiorMarks: CharacterSet(charactersIn: text.interiorMarks))
  let tracker = SpokenLineTracker(
      lines: lines,
      quirks: quirks,
      elisions: Elisions(fullForms: text.elisions),
      tokenizer: tokenizer,
      numerals: nil
  )
  let timings = NarrationTimeline.estimate(
      for: passage,
      duration: duration,
      tokenizer: tokenizer,
      weighting: EnglishSyllableWeighting()
  )
  ```

  `TranscriptAligner.timings` takes its weighting the same way:
  `TranscriptAligner.timings(for: words, heard: heard, duration: duration, weighting: EnglishSyllableWeighting())`.

  `text` is a placeholder for the data published with your text, which neither this
  library nor workcorpus supplies: `text.interiorMarks` is a `String` of the marks its
  script keeps inside a word, such as `"'’-"` for English, and `text.elisions` is a
  `[String: [String]]` from each elided spelling to its full forms, such as
  `["tatter’d": ["tattered"]]`.

- `SpokenLineTracker(line:…)` and `SpokenLineTracker(lines:…)` take `quirks` with no
  default, as they take `tokenizer` and `elisions`. Pass the `RecognizerQuirks` read from
  the hearing table for your recogniser, or `.none` if you have none.
- An elided spelling counts as said only when the heard word is one of the full forms
  you pass for it as `Elisions`. `SpokenLineTracker(line:…)`,
  `SpokenLineTracker(lines:…)`, `SpokenWords.check` and `SpokenLineTracker.isFaithful`
  take `elisions`. The library no longer restores one or two of the vowels `aeiou` at
  an apostrophe on its own: that rule only held for English.

  Before:

  ```swift
  SpokenLineTracker.isFaithful("tattered", to: "tatter’d")
  ```

  After:

  ```swift
  SpokenLineTracker.isFaithful(
      "tattered",
      to: "tatter’d",
      elisions: Elisions(fullForms: ["tatter’d": ["tattered"]]),
      numerals: nil
  )
  ```

- Decoding a `NarrationAlignment` throws `NarrationAlignment.TimingError`, naming the
  word and its printed line, for word times that cannot describe one recording read in
  order: a negative start, an end before its start, or a start before the previous
  word's. An alignment built in code is not checked.
- A narration alignment is read in the shape it is published in,
  `{"version": ..., "alignment": {...}}`, by `PublishedAlignment.decode(_:)`, which
  returns the version beside the alignment. `NarrationAlignment.decode(_:)`, which read
  a bare alignment, is removed.

  Before:

  ```swift
  let alignment = try NarrationAlignment.decode(data)
  ```

  After:

  ```swift
  let alignment = try PublishedAlignment.decode(data).alignment
  ```

- A hearing table is published for one recogniser build and read in the shape
  `{"build": ..., "version": ..., "words": {written: [{"heard": ..., "after": ...}]}}`:
  `build` is the recogniser build's name; `version` is a string that changes whenever
  the table does, required but not otherwise used by the library; each key of `words` is
  a word as printed, and each of its entries allows the recogniser to return `heard` for
  it, only where the printed word before it is `after`, or anywhere if `after` is left
  out. `RecognizerQuirks.decode(_:build:)` takes the name of the build your app ships, the
  same name the table was published under, and throws `RecognizerQuirks.WrongBuild` for
  a table published for another build. `decode(_:model:)`, its `UnknownModel` error, the
  table keyed by model and a bare heard string in place of `{"heard": ...}` are removed.

  Before:

  ```swift
  let quirks = try RecognizerQuirks.decode(data, model: "parakeet")
  ```

  After:

  ```swift
  let quirks = try RecognizerQuirks.decode(data, build: "parakeet-tdt-0.6b-v3-sherpa-int8")
  ```

  `"parakeet-tdt-0.6b-v3-sherpa-int8"` names one such build, the Parakeet TDT 0.6B v3
  model quantised to int8 and run by sherpa-onnx; pass the name of yours.

- Decoding a narration alignment or a hearing table throws for a missing field or a
  value of the wrong type, but skips a field it does not know, so that a field added to
  the documents later does not break an app already installed. A word's `line` outside
  the 32-bit integer range is refused. When a key repeats within one JSON object, one of
  its values is kept; which one is not promised and may differ from readaloudkit-kotlin.
- `NarrationAlignment.AlignmentError.wordMismatch` gives the printed line of the word on
  both sides, as `expectedLine` and `foundLine`, since a word can match in spelling and
  still sit on another line.
- Requires ReadAlign 0.17.0 or later, up from 0.13.1. Nothing ReadAloudKit uses from
  ReadAlign changed between those versions; the rise only matters if your app pins an
  older ReadAlign itself.

### Removed

- `WordTokenizer.latinScript`. Build the tokenizer from your text's data;
  `WordTokenizer(interiorMarks: CharacterSet(charactersIn: "'’-"))` is what it was.

### Fixed

- `WordTokenizer` tells a letter or a space by the base of a character, the scalar its
  combining marks sit on, rather than by its first scalar. A sign prepended to a letter,
  such as the Arabic number sign, no longer cuts that letter out of its word, and one
  prepended to a space leaves it a space.
- `WaveformEnvelope.make(from:bars:)` no longer traps when the number of bars times the
  number of samples outgrows `Int`.
- The README showed completeness as `faithful.count == matches.count`, which is true
  when a written word was not heard at all, because such a word makes no match. It
  now shows `SpokenLineTracker.progress(heard:).isComplete`.

## 0.2.0

- Exposed the passage, word tracking, narration timing, layout, progress, and
  waveform APIs for Swift package consumers.
- Updated the ReadAlign dependency to 0.13.1 and added generated API
  documentation.

## 0.1.0

- Carried out of the app that used to hold it, so that the rule deciding whether
  a word was said lives in one place and every side of a product answers the
  same way.
- No behaviour changed in the carrying: the sources and their 94 tests are as
  they were.
