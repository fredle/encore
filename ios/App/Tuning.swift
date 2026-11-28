import Foundation

/// Every number a playtest might change. Values are starting guesses, tuned with
/// the Python simulator in tools-sim/ (see tools-sim/report.md).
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
    static let echoReach: Double = 14                // added to orb radius for echo taps (no card changes it)

    /// orbCount(layer: round) + 3 + extraTapsPerLevel * level. Echoes never pop the newest
    /// layer, so the budget covers the whole new layer plus 3 spare taps for patches and misses.
    static func tapBudget(round: Int, extraTapsLevel: Int) -> Int {
        return orbCount(layer: round) + 3 + extraTapsPerLevel * max(0, extraTapsLevel)
    }

    // Scoring
    static let comboWindowTicks = 18
    static let longComboPerLevel = 6                 // +1/3 of the base window per level
    static let comboCap = 10
    static let goldenValue = 5                       // level 2 of the card makes this 8

    /// A leak costs a share of the round's quota: max(leakPenaltyMin, ceil(quota * leakPercent / 100)),
    /// in integer maths so every device agrees.
    static let leakPercent = 10
    static let leakPenaltyMin = 1                     // so a round-1 leak (quota 3) costs 1, not 2

    static func leakPenalty(round: Int) -> Int {
        let q: Int = quota(round: round)
        let share: Int = (q * leakPercent + 99) / 100
        return max(leakPenaltyMin, share)
    }

    /// Rounds 1...quotaTable.count use the table; after that each round's quota is
    /// ceil(previous * quotaGrowthNum / quotaGrowthDen). Integer maths only, capped at quotaCap.
    /// 3, 8, 22, 34, 55, 85, 130, 200, 320, 460, then 690, 1035, 1553, 2330, ...
    /// Tuned for the conductor rule (echo pops score at the player's own combo) and the
    /// echo layer limit (an echo of round k only pops layers 1...k); see tools-sim/report.md
    /// for the rounds each simulated player reaches.
    static let quotaTable: [Int] = [3, 8, 22, 34, 55, 85, 130, 200, 320, 460]
    static let quotaGrowthNum = 150
    static let quotaGrowthDen = 100
    static let quotaCap = 1_000_000_000_000_000

    static func quota(round: Int) -> Int {
        let r: Int = max(1, round)
        let n: Int = quotaTable.count
        if r <= n {
            return quotaTable[r - 1]
        }
        var q: Int = quotaTable[n - 1]
        var k: Int = n
        while k < r {
            q = (q * quotaGrowthNum + quotaGrowthDen - 1) / quotaGrowthDen
            if q > quotaCap {
                q = quotaCap
            }
            k += 1
        }
        return q
    }

    // Cards
    static let blastBaseRadius: Double = 40
    static let blastPerLevel: Double = 22

    /// Echo Gain: echo pops score x(1 + 0.5 * level), computed in halves:
    /// points = value * combo * (2 + level) / 2 (integer division).
    static func echoGainHalves(level: Int) -> Int {
        return 2 + max(0, level)
    }

    /// The Echo Gain multiplier as text: "1.5", "2", "2.5".
    static func echoGainText(level: Int) -> String {
        let halves: Int = echoGainHalves(level: level)
        if halves % 2 == 0 {
            return "\(halves / 2)"
        }
        return "\(halves / 2).5"
    }

    /// Safety Net (CardKind.wideEchoes): this many orbs per level that would leak
    /// each round are caught and popped by your newest echo instead.
    static let safetyNetPerLevel = 4

    static func safetyNet(level: Int) -> Int {
        return safetyNetPerLevel * max(0, level)
    }

    /// Live Gain: your own pops score x(1 + liveGainPerLevel * level).
    static let liveGainPerLevel = 1

    static func liveGain(level: Int) -> Int {
        return 1 + liveGainPerLevel * max(0, level)
    }

    /// Extra Taps: this many more taps per round per level.
    static let extraTapsPerLevel = 3

    /// Blast: an orb popped by a burst (not by the tap itself) is worth this many points,
    /// so a burst that pops orbs early, at a low combo, still pays.
    static let burstPopValue = 2

    /// Splitter children: points each (before combo and gain) and fall speed relative to the parent.
    /// Children that reach the bottom fade away: no leak, no penalty, no combo break.
    static let splitterChildValue = 2
    static let splitterChildSpeed: Double = 1.0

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
