import Foundation

/// Every number a playtest might change. Values are starting guesses.
enum Tuning {
    static let ticksPerSecond = 60
    static let roundTicks = 480
    static let fieldWidth: Double = 360

    // Layers (layer index is 1-based and equals the round that introduced it)

    /// 5 + layer, capped at 16.
    static func orbCount(layer: Int) -> Int {
        let l = max(1, layer)
        return min(16, 5 + l)
    }

    /// 26 for layer 1, shrinking by 1 per layer, min 18.
    static func orbRadius(layer: Int) -> Double {
        let l = max(1, layer)
        let r = 27 - l
        return Double(max(18, r))
    }

    /// 240 for layer 1, shrinking by 7 per layer, min 170.
    static func fallTicks(layer: Int) -> Int {
        let l = max(1, layer)
        let t = 247 - 7 * l
        return max(170, t)
    }

    static let spawnQuantum = 12                     // spawn ticks are multiples of this

    // Taps
    static let liveReach: Double = 14                // added to orb radius for live taps
    static let echoReach: Double = 14                // base, before the wideEchoes card
    static let wideEchoesPerLevel: Double = 6

    /// orbCount(layer: round) + 3 + 2 * level
    static func tapBudget(round: Int, extraTapsLevel: Int) -> Int {
        return orbCount(layer: round) + 3 + 2 * max(0, extraTapsLevel)
    }

    // Scoring
    static let comboWindowTicks = 18
    static let longComboPerLevel = 9
    static let comboCap = 10
    static let goldenValue = 5                       // level 2 of the card makes this 8
    static let leakPenalty = 2

    /// ceil(3.5 * 1.7^(round-1)): 4, 6, 11, 18, 30, 50, 85, 144, 245, 416, ...
    /// Steeper than the first guess (3 * 1.5^n), which left the first ten rounds
    /// with nothing at stake once combos started multiplying scores.
    static func quota(round: Int) -> Int {
        let r = max(1, round)
        let raw: Double = 3.5 * pow(1.7, Double(r - 1))
        let capped: Double = min(raw, 1.0e15)
        return Int(capped.rounded(.up))
    }

    // Cards
    static let blastBaseRadius: Double = 34
    static let blastPerLevel: Double = 22

    static func maxLevel(_ kind: CardKind) -> Int {
        switch kind {
        case .blast: return 3
        case .aftershock: return 2
        case .wideEchoes: return 3
        case .splitter: return 2
        case .longCombo: return 3
        case .golden: return 2
        case .echoGain: return 3
        case .liveGain: return 3
        case .extraTaps: return 3
        }
    }

    static let cardEveryRounds = 2                   // offer after rounds 2, 4, 6, ...
}
