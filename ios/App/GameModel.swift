import SwiftUI
import Combine
import SpriteKit

enum Screen {
    case title, playing, cardPick, gameOver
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
}

/// Owns the core and the scene and turns the core's phase changes into
/// screens. Never changes scores itself.
@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var screen: Screen = .title
    @Published private(set) var banner: String? = nil
    @Published private(set) var cardOffer: [Card] = []
    @Published private(set) var lastSummary: RoundSummary? = nil
    @Published private(set) var gameOverInfo: EncoreGameOverInfo? = nil
    @Published private(set) var bestScore: Int = 0
    @Published private(set) var bestRound: Int = 0

    let hud: EncoreHUD
    let scene: GameScene
    /// The scene steps this in place.
    var core: GameCore

    /// Size of the view hosting the SpriteView, used to pick the field height.
    var viewSize: CGSize = .zero

    private(set) var isActive: Bool = true
    private(set) var transitionPending: Bool = false
    private var runToken: Int = 0

    init() {
        hud = EncoreHUD()
        core = GameCore(seed: 1, fieldHeight: 720)
        scene = GameScene(fieldHeight: 720)
        let defaults = UserDefaults.standard
        bestScore = defaults.integer(forKey: "bestScore")
        bestRound = defaults.integer(forKey: "bestRound")
        scene.model = self
    }

    // MARK: Queries used by the scene

    /// True while the core should be stepped and live taps accepted.
    var canStep: Bool {
        return screen == .playing
            && isActive
            && !transitionPending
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
    }

    func startRun() {
        let fh = GameModel.fieldHeight(for: viewSize)
        runToken += 1
        core = GameCore(seed: UInt64.random(in: UInt64.min...UInt64.max), fieldHeight: fh)
        transitionPending = false
        banner = nil
        cardOffer = []
        lastSummary = nil
        gameOverInfo = nil
        scene.prepareForRun(fieldHeight: fh)
        SoundEngine.shared.start()
        Haptics.shared.prepare()
        screen = .playing
        refreshHUD(shownCombo: 0)
    }

    func goToTitle() {
        runToken += 1
        banner = nil
        cardOffer = []
        transitionPending = false
        scene.clearField()
        screen = .title
    }

    func pick(_ card: Card) {
        guard screen == .cardPick else { return }
        SoundEngine.shared.cardPick()
        Haptics.shared.select()
        advance(picked: card.kind)
    }

    /// Called by the scene every frame after stepping; publishes only changes.
    func refreshHUD(shownCombo: Int) {
        var v = EncoreHUDValues()
        v.round = core.round
        v.roundScore = core.roundScore
        v.quota = core.quota
        v.totalScore = core.totalScore + (core.phase == .playing ? core.roundScore : 0)
        v.combo = shownCombo
        v.tapsLeft = core.tapsLeft
        v.tapBudget = core.tapBudget
        v.timeStep = min(120, max(0, core.tick / 4))
        if v != hud.values {
            hud.values = v
        }
    }

    /// Called by the scene when the core's phase is no longer `.playing`.
    func coreLeftPlaying() {
        guard screen == .playing, !transitionPending else { return }
        let token = runToken
        switch core.phase {
        case .playing:
            return
        case .roundCleared(offersCard: let offersCard):
            transitionPending = true
            lastSummary = core.history.last
            SoundEngine.shared.roundClear()
            Haptics.shared.roundClear()
            banner = "ENCORE ×\(core.round)"
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                self.afterBanner(token: token, offersCard: offersCard)
            }
        case .gameOver:
            transitionPending = true
            lastSummary = core.history.last
            SoundEngine.shared.gameOver()
            Haptics.shared.gameOver()
            recordGameOver()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                self.showGameOver(token: token)
            }
        }
    }

    // MARK: Private

    private func afterBanner(token: Int, offersCard: Bool) {
        guard token == runToken, screen == .playing else { return }
        banner = nil
        if offersCard {
            let offer = core.cardOffer()
            if !offer.isEmpty {
                cardOffer = offer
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
        transitionPending = false
        screen = .playing
        refreshHUD(shownCombo: 0)
    }

    private func showGameOver(token: Int) {
        guard token == runToken, screen == .playing else { return }
        screen = .gameOver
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
                                          ifOnly: ifOnlyLine())
    }

    private func ifOnlyLine() -> String {
        guard let s = core.history.last else { return "" }
        var parts: [String] = []
        if s.shortfall > 0 {
            parts.append("\(s.shortfall) short of round \(s.round)'s quota")
        }
        if s.leaks > 0 {
            parts.append(s.leaks == 1 ? "1 orb leaked" : "\(s.leaks) orbs leaked")
        }
        let unused = max(0, core.tapBudget - s.tapsUsed)
        if unused > 0 {
            parts.append(unused == 1 ? "1 tap unused" : "\(unused) taps unused")
        }
        return parts.joined(separator: " - ")
    }
}
