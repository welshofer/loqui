# Loqui

An iPhone and iPad app for learning to **speak** Latin.

## Features

- **19 lessons**, from first greetings through all five declensions, every verb tense, pronouns and irregular verbs. Each lesson has grammar notes, vocabulary and example sentences.
- **Practice sessions:** multiple choice, listening, building translations from tiles, typing Latin, grammar drills and speaking aloud. Missed questions come back at the end.
- **Text-to-speech** for every word, phrase, table and text, in Classical or Ecclesiastical pronunciation.
- **Speaking practice** with per-word pronunciation scoring.
- **Spaced-repetition review** of about 270 vocabulary words.
- **Dictionary** with full generated declension and conjugation tables. Searching an inflected form finds its headword.
- **Grammar reference** and a pronunciation guide.
- **Phrasebook** with about 95 everyday phrases and famous sayings.
- **Reader** with tap-to-look-up words: graded stories, Caesar, Catullus, Horace and the Pater Noster.

## How speech works

iOS has no Latin voice or Latin speech recognizer. Loqui respells Latin into Italian orthography (with computed stress) and speaks it with an Italian system voice. For a better voice, download an Enhanced or Premium Italian voice in Settings › Accessibility › Spoken Content › Voices.

Speaking practice uses the Italian speech recognizer and compares what it heard to the target phonetically, so scores are approximate.

## Building

Requires Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen). Targets iOS 18+.

```sh
xcodegen generate
open Loqui.xcodeproj
```

Set your development team under Signing & Capabilities, then run on a device or simulator. Run `xcodegen generate` again after adding or removing files.

Run the tests:

```sh
xcodebuild test -project Loqui.xcodeproj -scheme Loqui \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```
