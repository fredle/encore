import SwiftUI
import Combine
import SpriteKit

enum Screen {
    case title, playing, cardPick, gameOver
}

/// A power-up the player owns this run, for the HUD row.
struct EncoreOwnedPower: Equatable, Identifiable {
    let kind: CardKind
    let level: Int
    var id: String { kind.rawValue }
}

/// Numbers the HUD shows. Published as one value so SwiftUI is told at most
/// once per frame, and only when something visible changed.
struct EncoreHUDValues: Equatable {
    var round: Int = 1
    var roundScore: Int = 0
    var quota: Int = 1
    var totalScore: Int = 0
    /// Combo to show, 0 when hidden.
    var combo: Int = 0
    var tapsLeft: Int = 0
    var tapBudget: Int = 0
    /// Round progress in 0...120 (one step per 4 ticks).
    var timeStep: Int = 0
    /// Echoes playing this round (round - 1).
    var echoCount: Int = 0
    /// Bit i set while echo i + 1 has just popped something.
    var echoBlink: UInt64 = 0
    /// Power-ups owned this run.
    var powers: [EncoreOwnedPower] = []
    /// Taps added by the Extra Taps card (drawn in the accent colour).
    var extraTaps: Int = 0
    /// Combo window left in 0...24, or -1 when the drain ring is hidden.
    var comboFill: Int = -1
}

/// Separate object so per-frame HUD updates only redraw the HUD view.
@MainActor
final class EncoreHUD: ObservableObject {
    @Published var values = EncoreHUDValues()
}

struct EncoreGameOverInfo: Equatable {
    let score: Int
    let round: Int
    let best: Int
    let isNewBest: Bool
    let ifOnly: String
    /// Plain sentence first: "Round 6 needed 50 points. You scored 38."
    let reason: String
    /// One tip chosen from the last round.
    let tip: String
}

// MARK: - One-time hints

/// Contextual hints, each shown once (saved in UserDefaults).
enum EncoreHint: String, CaseIterable {
    case tapOrbs
    case fillBar
    case leak
    case echoBanner
    case echoPop
    case newOrbs
    case tapsLow
    case cardPick
}

/// Where a caption sits: under the HUD, under the HUD with the goal bar lit, or above the pips.
enum EncoreHintAnchor: Equatable {
    case top
    case quota
    case pips
}

struct EncoreHintMessage: Equatable {
    let text: String
    let anchor: EncoreHintAnchor
    let seconds: Double
    let serial: Int
    /// The hint this came from; nil for tutorial callouts.
    let hint: EncoreHint?
}

// MARK: - Tutorial coach marks

enum EncoreCoachAction: Equatable {
    /// Resumes when the highlighted orb is tapped.
    case tapTarget
    case gotIt
    case tryAgain
    case play
}

enum EncoreCoachFocus: Equatable {
    case centered
    /// A spot in view coordinates and a ring radius in points.
    case point(CGPoint, CGFloat)
    case quotaBar
    case pips
}

struct EncoreCoachMark: Equatable {
    let text: String
    let focus: EncoreCoachFocus
    let action: EncoreCoachAction
    /// Layer colour of the ring; 0 means white.
    let ringLayer: Int
    let serial: Int
}

/// Owns the core and the scene and turns the core's phase changes into
/// screens. Never changes scores itself.
@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var screen: Screen = .title
    @Published private(set) var banner: String? = nil
    /// Extra lines under the "ENCORE ×N" banner.
    @Published private(set) var bannerLines: [String] = []
    @Published private(set) var cardOffer: [Card] = []
    @Published private(set) var lastSummary: RoundSummary? = nil
    @Published private(set) var gameOverInfo: EncoreGameOverInfo? = nil
    @Published private(set) var bestScore: Int = 0
    @Published private(set) var bestRound: Int = 0
    /// The caption showing now (one at a time).
    @Published private(set) var currentHint: EncoreHintMessage? = nil
    /// "BLAST ON" after a pick.
    @Published private(set) var toast: String? = nil
    /// First card pick ever: the heading adds "These are upgrades, not game modes."
    @Published private(set) var cardPickFirstTime: Bool = false
    /// Tutorial text shown above the cards.
    @Published private(set) var cardCoachText: String? = nil
    @Published private(set) var tutorialActive: Bool = false
    @Published private(set) var coach: EncoreCoachMark? = nil
    /// The pause card is up (back button, or the app went to the background).
    @Published private(set) var paused: Bool = false

    let hud: EncoreHUD
    let scene: GameScene
    /// The scene steps this in place.
    var core: GameCore

    /// Size of the view hosting the SpriteView, used to pick the field height.
    var viewSize: CGSize = .zero

    private(set) var isActive: Bool = true
    private(set) var transitionPending: Bool = false
    /// The tutorial froze play for a coach mark.
    private(set) var tutorialHold: Bool = false
    /// While holding for "tap the orb": the orb that must be tapped.
    private(set) var tutorialTapOrbId: Int? = nil
    /// Round 3 of the tutorial: the picked card, until its first visible effect.
    private(set) var tutorialCalloutKind: CardKind? = nil
    /// New-layer orbs get a pulsing halo this round.
    private(set) var emphasizeNewLayer: Bool = false
    private var runToken: Int = 0

    private var ownedPowers: [EncoreOwnedPower] = []
    private var seenHints: Set<EncoreHint> = []
    private var hintQueue: [EncoreHintMessage] = []
    private var hintSerial: Int = 0
    private var toastSerial: Int = 0
    private var coachSerial: Int = 0
    private var coachNext: (() -> Void)? = nil
    private var tutorialDone: Bool = false
    private var tutWaitFirstOrb: Bool = false
    private var tutEchoPending: Bool = false
    private var tutNewOrbPending: Bool = false

    private static let tutorialSeed: UInt64 = 0x5EED_E4C0_2E00_0001

    init() {
        hud = EncoreHUD()
        core = GameCore(seed: 1, fieldHeight: 720)
        scene = GameScene(fieldHeight: 720)
        let defaults = UserDefaults.standard
        bestScore = defaults.integer(forKey: "bestScore")
        bestRound = defaults.integer(forKey: "bestRound")
        tutorialDone = defaults.bool(forKey: "tutorialDone")
        let stored: [String] = defaults.stringArray(forKey: "hintsSeenIds") ?? []
        var loaded: Set<EncoreHint> = []
        for raw in stored {
            if let h = EncoreHint(rawValue: raw) {
                loaded.insert(h)
            }
        }
        seenHints = loaded
        scene.model = self
    }

    // MARK: Queries used by the scene

    /// True while the core should be stepped and live taps accepted.
    var canStep: Bool {
        return screen == .playing
            && isActive
            && !transitionPending
            && !tutorialHold
            && !paused
            && banner == nil
            && core.phase == .playing
    }

    static func fieldHeight(for size: CGSize) -> Double {
        guard size.width > 1, size.height > 1 else { return 720 }
        let h = 360.0 * Double(size.height) / Double(size.width)
        return min(820.0, max(640.0, h))
    }

    // MARK: Actions

    func setActive(_ active: Bool) {
        isActive = active
        // Coming back from the background lands on the pause card, not straight into play.
        if !active && !paused && (screen == .playing || screen == .cardPick) {
            paused = true
            RunLog.shared.paused()
        }
        if !active { RunLog.shared.appInactive() }
    }

    // MARK: Pause (back button)

    func pause() {
        guard !paused, screen == .playing || screen == .cardPick else { return }
        Haptics.shared.select()
        paused = true
        RunLog.shared.paused()
    }

    /// Continue exactly where play stopped: no catch-up steps.
    func resume() {
        guard paused else { return }
        Haptics.shared.select()
        scene.resetClock()
        paused = false
    }

    func pauseRestartRun() {
        Haptics.shared.select()
        paused = false
        RunLog.shared.endRun(.restarted)
        startRun()
    }

    /// Ends the run without recording anything (same as the existing title path).
    func pauseBackToTitle() {
        Haptics.shared.select()
        paused = false
        goToTitle()
    }

    func pauseSkipTutorial() {
        Haptics.shared.select()
        paused = false
        RunLog.shared.endRun(.skippedTutorial)
        finishTutorial()
    }

    /// The title's Play button: the tutorial the first time, a run after that.
    func playTapped() {
        if tutorialDone {
            startRun()
        } else {
            startTutorial()
        }
    }

    func startRun() {
        tutorialActive = false
        beginRun(seed: UInt64.random(in: UInt64.min...UInt64.max))
        onRoundStart()
    }

    /// "How to play": every one-time hint shows again, then a normal run starts.
    func startHowToPlay() {
        resetHints()
        startRun()
    }

    func startTutorial() {
        // The tutorial covers these, so they never double up afterwards.
        let covered: [EncoreHint] = [.tapOrbs, .fillBar, .echoBanner, .echoPop, .newOrbs, .tapsLow, .cardPick]
        for h in covered {
            seenHints.insert(h)
        }
        saveHints()
        tutorialActive = true
        beginRun(seed: GameModel.tutorialSeed)
        tutWaitFirstOrb = true
        tutEchoPending = false
        tutNewOrbPending = false
        tutorialCalloutKind = nil
        onRoundStart()
    }

    /// Skip (or the last card's Play): remember it and go straight into a normal run.
    func finishTutorial() {
        tutorialDone = true
        UserDefaults.standard.set(true, forKey: "tutorialDone")
        RunLog.shared.endRun(.finishedTutorial)
        startRun()
    }

    func goToTitle() {
        RunLog.shared.backToTitle()
        runToken += 1
        paused = false
        tutorialActive = false
        banner = nil
        bannerLines = []
        cardOffer = []
        transitionPending = false
        clearCoach()
        clearHints()
        toast = nil
        scene.clearField()
        screen = .title
    }

    func pick(_ card: Card) {
        guard screen == .cardPick else { return }
        RunLog.shared.cardPicked(card.kind)
        SoundEngine.shared.cardPick()
        Haptics.shared.select()
        let wasTutorial = tutorialActive
        advance(picked: card.kind)
        let level = core.level(of: card.kind)
        showToast(level <= 1 ? "\(card.title.uppercased()) ON" : "\(card.title.uppercased()) LEVEL \(level)")
        if wasTutorial {
            tutorialCalloutKind = card.kind
            if card.kind == .extraTaps {
                tutorialCalloutFired()
            }
        }
    }

    /// Called by the scene every frame after stepping; publishes only changes.
    func refreshHUD(shownCombo: Int, echoBlink: UInt64 = 0) {
        var v = EncoreHUDValues()
        v.round = core.round
        v.roundScore = core.roundScore
        v.quota = core.quota
        v.totalScore = core.totalScore + (core.phase == .playing ? core.roundScore : 0)
        v.combo = shownCombo
        v.tapsLeft = core.tapsLeft
        v.tapBudget = core.tapBudget
        v.timeStep = min(120, max(0, core.tick / 4))
        v.echoCount = core.echoCount
        v.echoBlink = echoBlink
        v.powers = ownedPowers
        v.extraTaps = Tuning.extraTapsPerLevel * core.level(of: .extraTaps)
        if shownCombo >= 3 && core.level(of: .longCombo) > 0 {
            let window = max(1, core.comboWindow)
            v.comboFill = min(24, max(0, (core.comboTicksLeft * 24) / window))
        } else {
            v.comboFill = -1
        }
        if v != hud.values {
            hud.values = v
        }
    }

    /// Called by the scene when the core's phase is no longer `.playing`.
    func coreLeftPlaying() {
        guard screen == .playing, !transitionPending else { return }
        let token = runToken
        // A coach mark raised on the round's last tick (an echo pop) must not
        // linger into the banner, the card pick or the next round.
        if core.phase != .playing && coach != nil {
            clearCoach()
        }
        switch core.phase {
        case .playing:
            return
        case .roundCleared(offersCard: let offersCard):
            transitionPending = true
            lastSummary = core.history.last
            RunLog.shared.roundEnded(core.history.last, tapBudget: core.tapBudget)
            SoundEngine.shared.roundClear()
            Haptics.shared.roundClear()
            if tutorialActive && core.round == 1 {
                // In place of the plain banner.
                showCoach("Round 2. Your round 1 taps will replay by themselves - that is your echo. It only pops the orbs it knows, so tap the NEW, brighter orbs yourself.",
                          focus: .centered, action: .gotIt, ringLayer: 0) { [weak self] in
                    self?.advance(picked: nil)
                }
                return
            }
            if tutorialActive && core.round >= 3 {
                showCoach("That is the whole game: tap new orbs, let your echoes handle the old ones, beat each round's goal, stack power-ups. Rounds get harder until you miss a goal.",
                          focus: .centered, action: .play, ringLayer: 0) { [weak self] in
                    self?.finishTutorial()
                }
                return
            }
            var lines: [String] = []
            if let s = core.history.last {
                lines.append(splitLine(s))
            }
            var seconds: Double = 0.9
            if core.round == 1 && isHintUnseen(.echoBanner) {
                lines.append("Round 2 - your round 1 taps replay. Just tap the NEW orbs.")
                markSeen(.echoBanner)
                seconds = 2.2
            }
            bannerLines = lines
            banner = "ENCORE ×\(core.round)"
            let nanos = UInt64(seconds * 1_000_000_000)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: nanos)
                self.afterBanner(token: token, offersCard: offersCard)
            }
        case .gameOver:
            transitionPending = true
            lastSummary = core.history.last
            RunLog.shared.roundEnded(core.history.last, tapBudget: core.tapBudget)
            if tutorialActive {
                showCoach("No problem - let's try that round again.",
                          focus: .centered, action: .tryAgain, ringLayer: 0) { [weak self] in
                    self?.retryRound()
                }
                return
            }
            SoundEngine.shared.gameOver()
            Haptics.shared.gameOver()
            recordGameOver()
            RunLog.shared.endRun(.gameOver)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                self.showGameOver(token: token)
            }
        }
    }

    // MARK: Hints

    /// True when `hint` has not been shown yet (always false during the tutorial).
    func isHintUnseen(_ hint: EncoreHint) -> Bool {
        return !tutorialActive && !seenHints.contains(hint)
    }

    /// Queues `hint`'s caption if it was never shown. Cheap when already seen.
    func raiseHint(_ hint: EncoreHint) {
        guard !tutorialActive, !seenHints.contains(hint) else { return }
        let text: String
        let anchor: EncoreHintAnchor
        switch hint {
        case .tapOrbs:
            text = "Tap the orbs before they reach the bottom."
            anchor = .top
        case .fillBar:
            text = "Fill the bar to clear the round."
            anchor = .quota
        case .leak:
            text = "Missed orbs cost points."
            anchor = .top
        case .newOrbs:
            text = "New orbs are the bright ones."
            anchor = .top
        case .tapsLow:
            text = "Taps are limited. Spend them on new orbs."
            anchor = .pips
        case .echoBanner, .echoPop, .cardPick:
            return
        }
        markSeen(hint)
        hintSerial += 1
        hintQueue.append(EncoreHintMessage(text: text, anchor: anchor, seconds: 2.5, serial: hintSerial, hint: hint))
        showNextHint()
    }

    /// Marks `hint` seen and returns true if it had not been seen (for hints the scene draws itself).
    func consumeHint(_ hint: EncoreHint) -> Bool {
        guard isHintUnseen(hint) else { return false }
        markSeen(hint)
        return true
    }

    func resetHints() {
        seenHints = []
        saveHints()
    }

    private func markSeen(_ hint: EncoreHint) {
        seenHints.insert(hint)
        saveHints()
    }

    private func saveHints() {
        let defaults = UserDefaults.standard
        let ids: [String] = seenHints.map { $0.rawValue }.sorted()
        defaults.set(ids, forKey: "hintsSeenIds")
        defaults.set(seenHints.count >= EncoreHint.allCases.count, forKey: "hintsSeen")
    }

    private func showNextHint() {
        guard currentHint == nil, screen == .playing, !hintQueue.isEmpty else { return }
        let message = hintQueue.removeFirst()
        currentHint = message
        let serial = message.serial
        let nanos = UInt64(message.seconds * 1_000_000_000)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanos)
            if self.currentHint?.serial == serial {
                self.currentHint = nil
                self.showNextHint()
            }
        }
    }

    /// Drops queued captions; hints that never showed count as unseen again.
    private func clearHints() {
        var changed = false
        for m in hintQueue {
            if let h = m.hint {
                seenHints.remove(h)
                changed = true
            }
        }
        if changed {
            saveHints()
        }
        hintQueue = []
        currentHint = nil
    }

    private func showToast(_ text: String) {
        toastSerial += 1
        let serial = toastSerial
        toast = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            if self.toastSerial == serial {
                self.toast = nil
            }
        }
    }

    // MARK: Tutorial (called by the scene and the coach overlay)

    /// Layer whose first orb past mid-screen should freeze play, or nil.
    var tutorialOrbLayer: Int? {
        guard tutorialActive, coach == nil, !tutorialHold, core.phase == .playing else { return nil }
        if core.round == 1 && tutWaitFirstOrb { return 1 }
        if core.round == 2 && tutNewOrbPending { return 2 }
        return nil
    }

    /// True while the tutorial waits for round 2's first echo pop.
    var tutorialWantsEchoPop: Bool {
        return tutorialActive && tutEchoPending && coach == nil && !tutorialHold && core.round == 2
    }

    /// The scene found the orb to teach with; freeze and ring it.
    func tutorialOrbReached(orbId: Int, viewPoint: CGPoint?, viewRadius: CGFloat) {
        let text: String
        if core.round == 1 {
            tutWaitFirstOrb = false
            text = "Tap the orb."
        } else {
            tutNewOrbPending = false
            text = "This one is new. Tap it."
        }
        tutorialTapOrbId = orbId
        var focus: EncoreCoachFocus = .centered
        if let p = viewPoint {
            focus = .point(p, viewRadius)
        }
        showCoach(text, focus: focus, action: .tapTarget, ringLayer: core.round, next: nil)
    }

    /// The scene saw the first echo pop of round 2; freeze and ring the spot.
    func tutorialEchoPopped(viewPoint: CGPoint?, viewRadius: CGFloat, echoRound: Int) {
        tutEchoPending = false
        var focus: EncoreCoachFocus = .centered
        if let p = viewPoint {
            focus = .point(p, viewRadius)
        }
        showCoach("That was you, from round \(echoRound).", focus: focus, action: .gotIt, ringLayer: echoRound, next: nil)
    }

    /// The required orb was tapped: resume at once.
    func tutorialTargetTapped() {
        let firstOrb = core.round == 1
        tutorialTapOrbId = nil
        clearCoach()
        guard firstOrb else { return }
        let token = runToken
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard token == self.runToken, self.tutorialActive, self.coach == nil,
                  self.screen == .playing, self.core.phase == .playing else { return }
            self.showCoach("Each pop fills the round goal. Fill it before time runs out.",
                           focus: .quotaBar, action: .gotIt, ringLayer: 0) { [weak self] in
                self?.showCoach("You only get a few taps each round.",
                                focus: .pips, action: .gotIt, ringLayer: 0, next: nil)
            }
        }
    }

    /// "Got it", "Try again" or "Play" on a coach mark.
    func coachConfirm() {
        guard let mark = coach, mark.action != .tapTarget else { return }
        let next = coachNext
        clearCoach()
        next?()
    }

    /// The picked card did something visible for the first time in round 3.
    func tutorialCalloutFired() {
        guard let kind = tutorialCalloutKind else { return }
        tutorialCalloutKind = nil
        let text: String
        switch kind {
        case .blast: text = "That burst was your Blast power-up."
        case .aftershock: text = "That chain was your Aftershock power-up."
        case .splitter: text = "Those small orbs came from your Splitter power-up."
        case .golden: text = "That gold orb is your Golden power-up - worth 5."
        case .liveGain: text = "Your Live Gain power-up just doubled that pop."
        case .echoGain: text = "Your Echo Gain power-up just boosted that echo pop."
        case .wideEchoes: text = "Your Safety Net caught that orb before it leaked."
        case .longCombo: text = "Your Long Combo power-up keeps that combo alive longer."
        case .extraTaps: text = "Your Extra Taps power-up: \(Tuning.extraTapsPerLevel) more taps this round (the gold pips)."
        }
        hintSerial += 1
        hintQueue.insert(EncoreHintMessage(text: text, anchor: .top, seconds: 3.0, serial: hintSerial, hint: nil), at: 0)
        showNextHint()
    }

    private func showCoach(_ text: String, focus: EncoreCoachFocus, action: EncoreCoachAction,
                           ringLayer: Int, next: (() -> Void)?) {
        coachSerial += 1
        coachNext = next
        tutorialHold = true
        coach = EncoreCoachMark(text: text, focus: focus, action: action, ringLayer: ringLayer, serial: coachSerial)
    }

    private func clearCoach() {
        coach = nil
        coachNext = nil
        tutorialHold = false
        tutorialTapOrbId = nil
    }

    private func retryRound() {
        core.restartRound()
        RunLog.shared.roundRetried()
        scene.clearOrbs()
        transitionPending = false
        screen = .playing
        refreshHUD(shownCombo: 0)
    }

    // MARK: Private

    private func beginRun(seed: UInt64) {
        let fh = GameModel.fieldHeight(for: viewSize)
        runToken += 1
        core = GameCore(seed: seed, fieldHeight: fh)
        RunLog.shared.runStarted(seed: seed, fieldHeight: fh, tutorial: tutorialActive)
        paused = false
        transitionPending = false
        banner = nil
        bannerLines = []
        cardOffer = []
        cardCoachText = nil
        cardPickFirstTime = false
        lastSummary = nil
        gameOverInfo = nil
        clearCoach()
        clearHints()
        toast = nil
        emphasizeNewLayer = false
        ownedPowers = []
        tutorialCalloutKind = nil
        tutWaitFirstOrb = false
        tutEchoPending = false
        tutNewOrbPending = false
        scene.prepareForRun(fieldHeight: fh)
        SoundEngine.shared.start()
        Haptics.shared.prepare()
        screen = .playing
        refreshHUD(shownCombo: 0)
    }

    /// Per-round setup the model owns: power-up row, new-layer emphasis, hints.
    private func onRoundStart() {
        var powers: [EncoreOwnedPower] = []
        for kind in CardKind.allCases {
            let lv = core.level(of: kind)
            if lv > 0 {
                powers.append(EncoreOwnedPower(kind: kind, level: lv))
            }
        }
        ownedPowers = powers
        RunLog.shared.roundStarted(core.round)
        emphasizeNewLayer = core.round == 2 && (tutorialActive || isHintUnseen(.newOrbs))
        if tutorialActive {
            if core.round == 2 {
                tutEchoPending = true
                tutNewOrbPending = true
            }
        } else {
            if core.round == 1 {
                raiseHint(.tapOrbs)
            } else if core.round == 2 {
                raiseHint(.newOrbs)
            }
        }
        showNextHint()
        refreshHUD(shownCombo: 0)
    }

    private func splitLine(_ s: RoundSummary) -> String {
        if s.round <= 1 {
            return "You \(s.livePoints) pts"
        }
        return "You \(s.livePoints) pts - Echoes \(s.echoPoints) pts"
    }

    private func afterBanner(token: Int, offersCard: Bool) {
        guard token == runToken, screen == .playing else { return }
        banner = nil
        bannerLines = []
        if offersCard {
            let offer = core.cardOffer()
            if !offer.isEmpty {
                RunLog.shared.cardsOffered(after: core.round, kinds: offer.map { $0.kind })
                cardOffer = offer
                if tutorialActive {
                    cardCoachText = "Pick a power-up. It lasts the whole run. They are upgrades, not game modes - each changes something different."
                    cardPickFirstTime = false
                } else {
                    cardCoachText = nil
                    cardPickFirstTime = consumeHint(.cardPick)
                }
                screen = .cardPick
                return
            }
        }
        advance(picked: nil)
    }

    private func advance(picked: CardKind?) {
        core.beginNextRound(picked: picked)
        scene.clearOrbs()
        cardOffer = []
        cardCoachText = nil
        transitionPending = false
        screen = .playing
        onRoundStart()
    }

    private func showGameOver(token: Int) {
        guard token == runToken, screen == .playing else { return }
        paused = false
        screen = .gameOver
        RunLog.shared.gameOverShown()
    }

    private func recordGameOver() {
        let score = core.totalScore
        let round = core.round
        let defaults = UserDefaults.standard
        let newBest = score > bestScore
        if newBest {
            bestScore = score
            defaults.set(score, forKey: "bestScore")
        }
        if round > bestRound {
            bestRound = round
            defaults.set(round, forKey: "bestRound")
        }
        gameOverInfo = EncoreGameOverInfo(score: score,
                                          round: round,
                                          best: bestScore,
                                          isNewBest: newBest && score > 0,
                                          ifOnly: ifOnlyLine(),
                                          reason: reasonLine(),
                                          tip: tipLine())
    }

    private func reasonLine() -> String {
        guard let s = core.history.last else { return "" }
        return "Round \(s.round) needed \(s.quota) points. You scored \(s.score)."
    }

    private func unusedTaps() -> Int {
        guard let s = core.history.last else { return 0 }
        return max(0, core.tapBudget - s.tapsUsed)
    }

    private func ifOnlyLine() -> String {
        guard let s = core.history.last else { return "" }
        var parts: [String] = []
        if s.leaks > 0 {
            parts.append(s.leaks == 1 ? "1 orb leaked" : "\(s.leaks) orbs leaked")
        }
        let unused = unusedTaps()
        if unused > 0 {
            parts.append(unused == 1 ? "1 tap unused" : "\(unused) taps unused")
        }
        return parts.joined(separator: " - ")
    }

    private func tipLine() -> String {
        guard let s = core.history.last else { return "" }
        let unused = unusedTaps()
        if s.leaks >= 3 {
            return "Tip: pop the bright new orbs first; your echoes handle the old ones."
        }
        if unused >= 3 {
            return "Tip: you had \(unused) taps left - spend them to keep your combo going while your echoes are busy."
        }
        return "Tip: your echoes score at your combo. Keep your own pops close together when lots of echoes are popping."
    }
}
