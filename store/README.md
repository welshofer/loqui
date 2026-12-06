# App Store materials

Everything needed for the App Store listing of **Loqui: Speak Latin** (`com.welshofer.loqui`).

| Item | Where |
|---|---|
| Store text (name, subtitle, description, keywords, promo text, URLs) | `metadata/` (format used by the `asc` CLI) |
| Categories | `metadata/categories.json`: Education, then Reference |
| Age rating answers | `metadata/age-rating.json`: everything None / No, rating 4+ |
| Screenshots, ready to upload | `screenshots/framed/` (iPhone 6.9″ 1320×2868, iPhone Duo 1398×2034, iPad 13″ 2064×2752) |
| Raw screenshots | `screenshots/raw/` |
| Privacy policy | https://welshofer.github.io/loqui/privacy.html (source: `../docs/privacy.html`) |
| Support / marketing page | https://welshofer.github.io/loqui/ (source: `../docs/index.html`) |

## Regenerating screenshots

Debug builds accept launch arguments that load sample progress and open a screen directly:
`-DemoData YES`, `-UITab <tab>`, `-UIScreen lesson:9 | practice:9 | word:amo | reading:<id> | grammar:<id> | speak:<phrase>`,
`-UIExercise build`, `-DemoHeard "<text>"`. None of this is compiled into release builds.

```sh
xcodebuild -project Loqui.xcodeproj -scheme Loqui -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' -derivedDataPath build/DerivedData build
store/capture.sh <iphone-udid> iphone
SCREEN=1 store/capture.sh <iphone-duo-udid> iphone-duo   # the Duo simulator has two displays
store/capture.sh <ipad-pro-13-udid> ipad
swift store/frame.swift
```

## App Privacy answers

- Data collection: **No, we do not collect data from this app.** That gives the label "Data Not Collected".
- Tracking: none. The privacy manifest (`Loqui/Resources/PrivacyInfo.xcprivacy`) declares no tracking and no collected data. It lists one required-reason API: UserDefaults (CA92.1, the app's own settings).

## Other answers

- Price: Free, all territories.
- Export compliance: the app uses no non-exempt encryption (`ITSAppUsesNonExemptEncryption = NO` is in Info.plist).
- Content rights: no third-party content. The Latin texts are public domain. English translations and all other content are original.
- Sign-in required: no. No demo account is needed.

## Notes for App Review

> Loqui is a free, offline Latin course. It has no accounts, ads, purchases or network services.
> The microphone and speech recognition are used only in speaking practice (the microphone buttons, for example in Phrases or "Say it" on Today), to compare what the learner says with a Latin phrase. Audio and transcripts are not stored. Recognition runs on device when supported.
> iOS has no Latin voice, so the app speaks Latin with an Italian system voice using a respelling; this is intentional.
