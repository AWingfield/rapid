# Ràpid

Ràpid is a quick-fire flash card game for learning Catalan from zero. Answer fast and build a human tower. iPhone, SwiftUI, open source.

v1 teaches Central (Barcelona) Catalan to English speakers: 57 levels, 1,140 words, phrases and verb forms, fully offline.

## What's here

| Path | Holds |
| --- | --- |
| `Engine/` | The learning engine, pure Swift: FSRS scheduler adapter, grader, timer, card picker, wrong-answer picker, new-card gate. No UI or storage imports. |
| `Game/` | Game state: level progress, profile, punch cards, unlocks, daily goals, export and import. |
| `Store/` | SwiftData storage for the app. Builds empty on Linux. |
| `Content/` | `items.csv` (the deck), `DECK_VERSION`, and the generated `packs/*.json`. CC BY-SA 4.0, see `Content/LICENSE`. |
| `Tools/PackBuilder/` | Command-line tool: CSV in, checked JSON packs out. Writes nothing if any row fails. |
| `App/` | The SwiftUI app, its UI tests (`App/UITests`) and resources, including the privacy manifest. |
| `Tests/` | Swift Testing suites for Engine, PackBuilder and Game. |
| `docs/site/` | The privacy policy and support pages, published to GitHub Pages by `.github/workflows/pages.yml`. |
| `Art/` | Written art briefs. Every asset is made from these. |
| `Config/` | `Secrets.example.xcconfig`. Copy it to `Secrets.xcconfig` (gitignored) and fill in real values. |

## Build and test

Needs Swift 6 (Xcode 26 or later, or a Swift 6 toolchain on Linux).

```sh
swift test
```

## Changing the deck

1. Edit `Content/items.csv`.
2. Bump `Content/DECK_VERSION` if the change should reach existing installs.
3. Run `swift run PackBuilder`. It checks every row and rewrites `Content/packs/`.

`swift run PackBuilder --check` writes nothing and fails if the packs are out of date. CI runs it.

Card ids never change once shipped. A card removed from the CSV is hidden on devices, never deleted, so its history survives.

## Running the app

On a Mac with Xcode 27 (App Store uploads need the iOS 27 SDK from April 2027): copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig`, set your bundle id and team id, open `Rapid.xcodeproj` and press Run. If you edit `project.yml`, run `xcodegen` to regenerate the project.

Without a Mac: the TestFlight workflow builds on GitHub's Macs and uploads to TestFlight on every push to `main`, or on demand from the Actions tab. It needs the repository secrets listed at the top of `.github/workflows/testflight.yml`.

## Secrets

The app has no server and sends nothing. What it needs:

- To build: your bundle id and team id in `Config/Secrets.xcconfig`.
- For TestFlight uploads: the five App Store Connect repository secrets listed in `.github/workflows/testflight.yml`.
- Optional: `REPORTS_EMAIL` (the Report a mistake button opens Mail with this address) and `REPO_URL` (a link in Settings). Leave them out and those buttons are hidden.

No real email address, account name or URL belongs in this repository.

## Licences

- Code: MIT, see `LICENSE`.
- Deck (`Content/`): CC BY-SA 4.0, see `Content/LICENSE`. Word frequency ranks come from wordfreq.

## The name

Ràpid is Catalan for fast. The name, castell art and copy are this project's own; the timed four-choice mechanic is common to many quiz games.

## Contributing

See `CONTRIBUTING.md`. Commits need a DCO sign-off.
