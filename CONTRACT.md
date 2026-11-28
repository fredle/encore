# Encore: frozen build contract

Three agents write this app in parallel and **nobody can compile** until CI.
Everything below is binding. Implement the declarations **exactly** as written
(names, labels, types, optionality, mutability). Do not add required
parameters, rename cases, or change access. If you need a helper, add it as a
`private`/`fileprivate` member or a new type in your own file. Never edit a
file you do not own.

Stack: Swift 5 language mode, iOS 17.0+, iPhone only, portrait, no packages.
Frameworks allowed: Foundation, SwiftUI, SpriteKit, AVFoundation, UIKit.
All files live in `ios/App/` (every `.swift` there is compiled into one module,
so type names must be unique across files - use only the names assigned here
or clearly prefixed private ones).

## File ownership

| File | Owner |
|---|---|
| `Tuning.swift`, `GameCore.swift` | CORE agent |
| `SoundEngine.swift`, `Haptics.swift` | AUDIO agent |
| `GameModel.swift`, `GameScene.swift`, `ContentView.swift`, `Palette.swift`, `Overlays.swift`, `App.swift` | UI agent |
| `Feedback.swift`, `PrivacyInfo.xcprivacy`, `Assets.xcassets`, `ios/project.yml`, `.github/` | factory - do not touch |

Reserved top-level type names (owner in brackets): `Tuning`, `SeededRNG`,
`CardKind`, `Card`, `Orb`, `TapSource`, `GameEvent`, `RunPhase`,
`RoundSummary`, `GameCore` [CORE]; `SoundEngine`, `Haptics` [AUDIO];
`GameModel`, `GameScene`, `ContentView`, `Palette`, `Screen`, and any view
type ending in `Overlay` or `View` [UI]. `FeedbackButton`, `FeedbackSheet`
exist already in `Feedback.swift`.

## Coordinates and time

- Logical field: width **360**, height `fieldHeight` chosen by the UI at run
  start (clamped 640...820) and constant for the whole run. Origin bottom-left,
  **y up** (same as SpriteKit). Orbs spawn above the top and fall toward y = 0.
- Fixed step: 60 ticks per second, 480 ticks per round. `tick` runs 0..<480
  within a round. All game logic is in ticks; nothing in CORE uses wall time,
  `Date`, or the system random generator.

## CORE: `Tuning.swift`

```swift
import Foundation

/// Every number a playtest might change. Values are starting guesses.
enum Tuning {
    static let ticksPerSecond = 60
    static let roundTicks = 480
    static let fieldWidth: Double = 360

    // Layers (layer index is 1-based and equals the round that introduced it)
    static func orbCount(layer: Int) -> Int          // 5 + layer, capped at 16
    static func orbRadius(layer: Int) -> Double      // 26 shrinking by 1 per layer, min 18
    static func fallTicks(layer: Int) -> Int         // 240 shrinking by 7 per layer, min 170
    static let spawnQuantum = 12                     // spawn ticks are multiples of this

    // Taps
    static let liveReach: Double = 14                // added to orb radius for live taps
    static let echoReach: Double = 14                // added to orb radius for echo taps (no card changes it)
    static func tapBudget(round: Int, extraTapsLevel: Int) -> Int   // orbCount(layer: round) + 3 + extraTapsPerLevel * level

    // Scoring
    static let comboWindowTicks = 18
    static let longComboPerLevel = 6
    static let comboCap = 10
    static let goldenValue = 5                       // level 2 of the card makes this 8
    static let leakPercent = 10
    static let leakPenaltyMin = 1
    static func leakPenalty(round: Int) -> Int       // max(leakPenaltyMin, ceil(quota * leakPercent / 100)), integer maths
    static let quotaTable: [Int]                     // [3, 8, 22, 34, 55, 85, 130, 200, 320, 460]
    static let quotaGrowthNum = 150
    static let quotaGrowthDen = 100
    static let quotaCap = 1_000_000_000_000_000
    static func quota(round: Int) -> Int             // quotaTable for rounds 1...10, then ceil(previous * 150 / 100), integer maths

    // Cards
    static let blastBaseRadius: Double = 40
    static let blastPerLevel: Double = 22
    static func echoGainHalves(level: Int) -> Int    // 2 + level: echo pops score x(1 + 0.5 * level)
    static func echoGainText(level: Int) -> String   // "1.5", "2", "2.5"
    static let safetyNetPerLevel = 4
    static let liveGainPerLevel = 1                  // liveGain(level:) = 1 + liveGainPerLevel * level
    static let extraTapsPerLevel = 3
    static let burstPopValue = 2                     // value of an orb popped by a burst rather than the tap itself
    static func safetyNet(level: Int) -> Int         // safetyNetPerLevel * level
    static let splitterChildValue = 2
    static let splitterChildSpeed: Double = 1.0
    static func maxLevel(_ kind: CardKind) -> Int
    static let cardEveryRounds = 2                   // offer after rounds 2, 4, 6, ...
}
```

## CORE: `GameCore.swift`

```swift
import Foundation

/// Deterministic generator (SplitMix64). Same seed, same sequence, any device.
struct SeededRNG {
    init(seed: UInt64)
    mutating func next() -> UInt64
    /// Uniform in 0..<1
    mutating func unit() -> Double
    /// Uniform integer in the closed range
    mutating func int(in range: ClosedRange<Int>) -> Int
}

enum CardKind: String, CaseIterable, Hashable {
    case blast        // an orb popped by a tap bursts and pops orbs near it
    case aftershock   // orbs popped by a burst also burst (one more chain step per level); only offered once blast is owned
    case wideEchoes   // shown as "Safety Net": the first 2 * level orbs that would leak each round are caught
    case splitter     // a popped falling orb splits into 2 small orbs (3 at level 2), worth 2 points each
    case longCombo    // combo window lasts longer
    case golden       // about one orb in seven is golden and worth more
    case echoGain     // echo pops score x(1 + 0.5 * level)
    case liveGain     // your own pops score x(1 + liveGainPerLevel * level)
    case extraTaps    // +extraTapsPerLevel taps per round per level
}

struct Card: Identifiable, Equatable {
    let kind: CardKind
    /// Level this card would bring you to (1 if not owned yet)
    let level: Int
    let title: String      // short, e.g. "Blast"
    let detail: String     // one plain sentence saying what picking it does now
    let symbol: String     // SF Symbol name that exists on iOS 17
    var id: String { kind.rawValue }
}

struct Orb: Identifiable, Equatable {
    let id: Int            // unique within a round
    let layer: Int         // 1-based layer that introduced it; children keep the parent's layer
    var x: Double
    var y: Double
    let radius: Double
    let isGolden: Bool
    let isChild: Bool      // made by the splitter card
    let note: Int          // 0...14, scale degree for SoundEngine.pluck
}

enum TapSource: Equatable {
    case live
    case echo(round: Int)  // the round whose recording this tap comes from (1-based)
}

enum GameEvent {
    case orbSpawned(Orb)
    /// A tap landed at (x, y). `hit` is false when it touched nothing.
    case tap(x: Double, y: Double, source: TapSource, hit: Bool)
    /// A live tap was refused because the round's tap budget is spent.
    case tapRefused(x: Double, y: Double)
    /// `byBlast` is true when a burst popped it rather than a tap. `combo` is the combo count after this pop.
    case orbPopped(orb: Orb, source: TapSource, points: Int, combo: Int, byBlast: Bool)
    case blast(x: Double, y: Double, radius: Double, source: TapSource)
    case orbLeaked(orb: Orb, penalty: Int)
}

enum RunPhase: Equatable {
    case playing
    /// The round finished at or above quota. `offersCard` says a card must be picked before the next round.
    case roundCleared(offersCard: Bool)
    case gameOver
}

struct RoundSummary: Equatable {
    let round: Int
    let score: Int         // points this round, never below 0
    let quota: Int
    let pops: Int
    let livePops: Int
    let echoPops: Int
    let leaks: Int
    let bestCombo: Int
    let tapsUsed: Int
    var cleared: Bool { score >= quota }
    var shortfall: Int { max(0, quota - score) }
}

struct GameCore {
    init(seed: UInt64, fieldHeight: Double)

    let seed: UInt64
    let fieldHeight: Double

    private(set) var round: Int            // 1-based; starts at 1
    private(set) var tick: Int             // 0..<Tuning.roundTicks while playing
    private(set) var phase: RunPhase       // starts .playing
    private(set) var orbs: [Orb]           // orbs currently falling
    private(set) var roundScore: Int       // this round so far, never below 0
    private(set) var totalScore: Int       // sum of finished rounds' scores (the current round is added when it ends)
    private(set) var combo: Int            // current combo count, 0 when broken
    private(set) var tapsLeft: Int         // live taps left this round
    private(set) var history: [RoundSummary]   // finished rounds, oldest first

    var quota: Int { get }                 // quota of the current round
    var tapBudget: Int { get }             // taps the current round started with
    var echoCount: Int { get }             // round - 1
    func level(of kind: CardKind) -> Int   // 0 when not owned

    /// Apply a live tap right now, at the current tick. Returns what happened.
    /// Does nothing (returns []) unless phase == .playing. When tapsLeft == 0 returns [.tapRefused].
    mutating func liveTap(x: Double, y: Double) -> [GameEvent]

    /// Advance one tick: spawn orbs due this tick, replay echo taps recorded for this tick,
    /// move orbs, resolve leaks. When the round's last tick has run, appends a RoundSummary
    /// to `history`, adds the round score to totalScore, and sets phase to
    /// .roundCleared(offersCard:) or .gameOver. Does nothing unless phase == .playing.
    mutating func step() -> [GameEvent]

    /// Three distinct cards for the pick after the current (just cleared) round.
    /// Deterministic for (seed, round, owned cards). Empty when no pick is due.
    func cardOffer() -> [Card]

    /// From .roundCleared: start the next round, applying `picked` (must be one of
    /// cardOffer()'s kinds when a card was offered; pass nil when none was offered).
    /// Ignored in any other phase.
    mutating func beginNextRound(picked: CardKind?)
}
```

### CORE rules (implement precisely)

1. **Layers.** Layer L's orb definitions (spawn tick, x, radius, fall speed)
   depend only on `(seed, L, fieldHeight)` and never on cards, so a layer falls
   identically every round. Spawn ticks are multiples of `spawnQuantum` in
   `0...(roundTicks - fallTicks(L) - 12)`. x keeps the whole orb on the field
   with a 12-unit margin. Two orbs of the same layer spawning within 24 ticks
   must be at least 2.5 radii apart in x (re-roll up to 12 times, then accept).
   An orb spawns at `y = fieldHeight + radius` and falls
   `(fieldHeight + radius) / fallTicks(L)` units per tick, so it reaches y = 0
   after `fallTicks(L)` ticks. Round R spawns layers 1...R.
2. **Golden** is decided per base orb by a hash of `(seed, orb id)`, about one
   in seven, and only counts while the golden card is owned (`isGolden` false
   otherwise). Children are never golden.
3. **Note.** `note = column + 5 * ((layer - 1) % 3)` where
   `column = min(4, Int(x / 72))`, giving 0...14.
4. **Order within `step()`**: replay echo taps recorded at this tick (rounds in
   ascending order, taps in recorded order), then spawn orbs due at this tick,
   then move every orb, then leak any orb with `y <= 0`, then advance `tick`;
   if `tick == roundTicks` finish the round (orbs still falling are dropped
   with no penalty). Echoes go first because a live tap recorded at tick t was
   made before `step(t)` ran, so this is the only order in which the echo sees
   exactly the orbs the live tap saw.
5. **A tap** at (x, y) hits the nearest orb whose centre is within
   `orb.radius + reach`; one tap pops at most one orb directly. Live taps are
   recorded as `(tick, x, y)` for this round whether they hit or not, and cost
   one of `tapsLeft`. Echo taps are free and are never re-recorded.
   **Echo layer limit:** an echo tap with source `.echo(round: k)` only sees
   orbs with `layer <= k` (splitter children carry their parent's layer).
   Orbs of newer layers are skipped when choosing the nearest orb, as if they
   were not there, so `.tap(... hit:)` is false when only newer orbs were in
   reach. Every blast and aftershock in a chain started by that echo tap skips
   them too. Live taps and the chains they start can pop any layer. The safety
   net (rule 9) is not a tap and is not limited: it catches any layer. So in
   round R the newest layer R can only be popped by the player (or caught by
   the net).
6. **Popping** an orb: remove it. Conductor rule: only LIVE pops (a tap, or a
   burst it set off) change the combo. On a live pop, combo becomes `combo + 1`
   if the previous live pop was within the combo window (`comboWindowTicks +
   longComboPerLevel * level`) else 1, and `m = min(combo, comboCap)`. An echo
   pop leaves the combo and its window untouched and uses `m = min(combo,
   comboCap)` if the window is still open, else `m = 1`. `step()` first sets
   combo to 0 once the window has passed, so `combo` is never stale. value is 1
   (golden: `goldenValue`, or 8 at golden level 2; splitter child:
   `splitterChildValue`; any other orb popped by a burst: `burstPopValue`).
   Live: `points = value * m * liveGain(level(liveGain))`. Echo: `points =
   value * m * echoGainHalves(level(echoGain)) / 2` with integer division (x1, x1.5, x2, x2.5). A blast-popped orb uses the
   source of the tap that started the chain. Add points to roundScore. The
   `combo` in `.orbPopped` is the combo the pop scored at (before the cap).
7. **Blast** (card owned): an orb popped directly by a tap emits `.blast` at
   its centre with radius `blastBaseRadius + blastPerLevel * (level - 1)` and
   pops every orb whose centre is within `radius + orb.radius`, nearest first,
   each as a pop with `byBlast: true`. With aftershock level A, orbs popped by
   a blast also blast, up to A further chain steps. A chain started by an echo
   of round k only pops orbs with `layer <= k` (rule 5).
8. **Splitter** (card owned): a non-child orb that is popped (by tap or blast)
   spawns children (2, or 3 at level 2) after the pop is scored: radius 0.6x,
   same y, x offset evenly within +/- 0.9 radius (clamped to the field),
   falling `splitterChildSpeed` (1.0) times as fast as the parent, emitted as
   `.orbSpawned`. Children do not split and are not popped by the blast that
   created them. A child that reaches y <= 0 is removed silently: no penalty,
   no combo break, no event.
9. **Leak** (a non-child orb at y <= 0, in array order): if the safety net
   (`wideEchoes`) still has catches left this round (`safetyNet(level)` per
   round, reset at round start), use one: pop the orb as a normal pop (rule 6)
   with source `.echo(round: round - 1)` (`.live` in round 1), `byBlast:
   false`, no blast, no split, emitting `.orbPopped`. The net catches orbs of
   any layer, including the newest; the echo layer limit (rule 5) applies to
   taps and their chains only. Otherwise remove it,
   subtract `leakPenalty(round:)` from roundScore (floor 0), set combo to 0,
   emit `.orbLeaked` with that penalty.
10. **Round end**: cleared when `roundScore >= quota`. `offersCard` is true
    when `round % cardEveryRounds == 0` and at least one card is below max
    level. `cardOffer()` draws three distinct eligible kinds (fewer if fewer
    are eligible) from an RNG seeded by `(seed, round)`.
11. `beginNextRound` applies the pick, increments `round`, resets tick, orbs,
    roundScore, combo, sets `tapsLeft` to the new budget and phase to `.playing`.
12. Determinism: iterate arrays in a fixed order everywhere; never iterate a
    `Dictionary` or `Set` where the order can affect results.

## AUDIO: `SoundEngine.swift`

```swift
import AVFoundation

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()
    var isMuted: Bool                       // default false; persisted in UserDefaults key "muted"

    /// Configure the audio session (.ambient, mixes with others) and start the engine. Safe to call repeatedly.
    func start()
    func stop()

    /// A plucked note. `degree` 0...14 walks a major pentatonic scale over three octaves
    /// (0 = lowest). `volume` 0...1. `pan` -1 (left) ... 1 (right).
    func pluck(degree: Int, volume: Float, pan: Float)
    /// Low burst for a blast. `size` 0...1 scales loudness and depth.
    func burst(size: Float)
    func leak()          // short dull downward blip
    func refuse()        // dry tick when out of taps
    func roundClear()    // short rising chord
    func gameOver()      // falling phrase
    func cardPick()      // bright confirm
}
```

Rules: synthesise every sound into `AVAudioPCMBuffer`s once at `start()` (no
asset files). Play through a pool of at least 16 `AVAudioPlayerNode`s attached
to one `AVAudioEngine`, round-robin, so many pops can overlap without cutting
each other off noticeably. Everything must be safe when the engine fails to
start (silent no-ops, never crash). Handle interruption/route-change by
restarting lazily on the next call. Plucks should sound pleasant in large
numbers: soft attack, 300-500 ms decay, modest level so 20 at once do not clip.

## AUDIO: `Haptics.swift`

```swift
import UIKit

@MainActor
final class Haptics {
    static let shared = Haptics()
    var isEnabled: Bool                     // default true; persisted in UserDefaults key "haptics"
    func prepare()
    func pop(combo: Int)    // live pop: light, getting crisper as combo rises
    func burst()            // blast: medium/heavy
    func leak()             // soft thud
    func refuse()           // out of taps: rigid tick
    func roundClear()       // success notification
    func gameOver()         // error notification
    func select()           // card picked / button
}
```

Use `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` /
`UISelectionFeedbackGenerator` only. Rate-limit `pop` and `burst` to at most
one every 30 ms so a chain does not buzz continuously.

## UI: behaviour

- `App.swift` keeps `@main struct EncoreApp: App` showing `ContentView()`.
- `GameModel` is a `@MainActor final class ... : ObservableObject` that owns
  the `GameCore`, the `GameScene`, and the published state SwiftUI needs
  (`screen`, score, quota, round, combo, taps left, card offer, last summary,
  best score/round in `UserDefaults`).
- `enum Screen { case title, playing, cardPick, gameOver }`.
- `GameScene: SKScene` renders the field with `scaleMode = .aspectFit` on a
  scene sized `360 x fieldHeight`, steps the core with a fixed-timestep
  accumulator in `update(_:)` (cap catch-up at 5 steps per frame), forwards
  touches to `core.liveTap` in logical coordinates, and turns `GameEvent`s
  into nodes, sound and haptics.
- Between rounds: a short "ENCORE xN" banner (about 0.9 s), then the next
  round starts by itself, or the card pick appears when one is due.
- Echo taps draw a ring in that echo's colour; orbs are tinted by layer with
  the newest layer brightest; golden orbs are clearly gold.
- HUD: round score against quota as a bar that visibly fills, round number,
  combo, remaining taps as pips, a faint line at the bottom where orbs leak.
- Game over: total score, round reached, best, the "if only" line built from
  the last `RoundSummary` (e.g. "12 short of round 9's quota - 3 orbs leaked"),
  a large Play Again button. Restart must take under two seconds.
- Title: name, one line of how to play, Play, best score, sound and haptics
  toggles, and `FeedbackButton()` (from `Feedback.swift`) reachable here.
- Sound mapping: live pop `pluck(degree: orb.note, volume: 0.9, pan: from x)`;
  echo pop the same at volume about 0.45; blast `burst`; leak `leak`; refused
  tap `refuse`; round cleared `roundClear`; run over `gameOver`.
- The app must pause stepping when not active (scene phase) and must not
  crash if any audio or haptic call fails.
