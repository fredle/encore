# Encore

Tap the falling orbs, then play again alongside every earlier you.

Encore is a one-thumb, portrait arcade game for iPhone. Each round lasts eight seconds. Every round adds a new layer of falling orbs, and each of your earlier taps comes back as a translucent echo that taps again at the same moment and place. You only have to play the newest layer and patch whatever the echoes miss.

How a round works:

- Round 1 has six orbs. Tap them before they reach the bottom.
- Each later round adds a layer on top of the earlier ones. Earlier layers fall exactly as they did before.
- You have a limited number of taps per round, shown as pips.
- Pops in quick succession build a combo. An orb that reaches the bottom costs points and breaks the combo.
- Each round has a quota that rises about 1.5 times per round. A round that finishes below its quota ends the run.
- After every second round you pick one of three upgrade cards.

See SPEC.md for the game design and CONTRACT.md for the code boundaries between files.

## Status

A prototype, distributed through TestFlight to internal testers only. It is not on the App Store.

## How it is built

The app is written in SwiftUI and SpriteKit.

The Xcode project is not checked in. `ios/project.yml` is read by XcodeGen, and `.github/workflows/ios.yml` runs on a GitHub macOS runner to generate the project, compile the app and upload it to TestFlight. No Mac is needed. The upload step signs the build with Apple's cloud-managed signing and needs the App Store Connect key secrets set on the repository. Without those secrets the workflow still compiles the app but skips the upload.

## Where data lives

The best score, the best round, and the sound and haptics settings are stored on the phone in UserDefaults.

The app also keeps a play-data log on the phone: one record for each of the most recent 500 runs, in a JSON file in the app's Application Support folder. A record holds game statistics only: app version and build, run number, start time, the run's seed, round-by-round scores, quotas, pops, leaks, combos and taps, the upgrade cards offered and picked, how the run ended, how many times it was paused, and how quickly Play Again was tapped after a game over. It holds no personal data, no name, no account and no device identifier. The code is in `ios/App/RunLog.swift`.

The title screen shows how many runs are logged, with an Export button and a Clear button. Export writes a text file (a short header with the app version, device model such as "iPhone" and iOS version, then one line per run and the full JSON) and opens the system share sheet. Clear deletes the log after a confirmation.

## Privacy

There are no accounts, no analytics, no tracking and no ads.

The play-data log never leaves the phone by itself: the app does not upload it anywhere. It leaves the device only if the player taps Export and chooses to share the file themselves. It can be cleared at any time from the title screen.

The only network request is the optional "What would make this better?" feedback note. It sends the app name, the app version, the platform (iOS) and the text the person typed, and nothing else.

## Tuning

Every number a playtest might change lives in `ios/App/Tuning.swift`: orb counts, fall speeds, tap budgets, scoring, quotas and card strengths. That file is the one place to change game numbers.
