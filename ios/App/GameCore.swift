import Foundation

// MARK: - Random

/// Deterministic generator (SplitMix64). Same seed, same sequence, any device.
struct SeededRNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z: UInt64 = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    /// Uniform in 0..<1
    mutating func unit() -> Double {
        let bits: UInt64 = next() >> 11
        return Double(bits) * (1.0 / 9007199254740992.0)
    }

    /// Uniform integer in the closed range
    mutating func int(in range: ClosedRange<Int>) -> Int {
        let lower: Int = range.lowerBound
        let width: UInt64 = UInt64(bitPattern: Int64(range.upperBound) &- Int64(lower))
        let span: UInt64 = width &+ 1
        let r: UInt64 = next()
        if span == 0 {
            return lower &+ Int(truncatingIfNeeded: r)
        }
        return lower &+ Int(truncatingIfNeeded: r % span)
    }
}

/// Mixes two values into a well-spread 64-bit hash.
fileprivate func encoreMix(_ a: UInt64, _ b: UInt64) -> UInt64 {
    var rng = SeededRNG(seed: a ^ (b &* 0xD1B54A32D192ED03))
    _ = rng.next()
    return rng.next()
}

// MARK: - Cards

enum CardKind: String, CaseIterable, Hashable {
    case blast        // an orb popped by a tap bursts and pops orbs near it
    case aftershock   // orbs popped by a burst also burst (one more chain step per level); only offered once blast is owned
    case wideEchoes   // "Safety Net": the first Tuning.safetyNetPerLevel * level orbs that would leak each round are caught and popped by the newest echo
    case splitter     // a popped falling orb splits into 2 small orbs (3 at level 2), worth Tuning.splitterChildValue each
    case longCombo    // combo window lasts longer
    case golden       // about one orb in seven is golden and worth more
    case echoGain     // echo pops score x(1 + 0.5 * level)
    case liveGain     // your own pops score x(1 + Tuning.liveGainPerLevel * level)
    case extraTaps    // +Tuning.extraTapsPerLevel taps per round per level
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

/// Fixed slot for each kind, so card levels live in an array with a fixed order.
fileprivate func encoreSlot(_ kind: CardKind) -> Int {
    switch kind {
    case .blast: return 0
    case .aftershock: return 1
    case .wideEchoes: return 2
    case .splitter: return 3
    case .longCombo: return 4
    case .golden: return 5
    case .echoGain: return 6
    case .liveGain: return 7
    case .extraTaps: return 8
    }
}

fileprivate let encoreSlotCount: Int = 9

/// Text and symbol for a card that would bring `kind` to `level`.
fileprivate func encoreMakeCard(kind: CardKind, level: Int) -> Card {
    let title: String
    let detail: String
    let symbol: String
    switch kind {
    case .blast:
        title = "Blast"
        symbol = "burst.fill"
        detail = level <= 1 ? "Any orb you or an echo taps bursts and pops orbs touching it." : "Bursts reach further."
    case .aftershock:
        title = "Aftershock"
        symbol = "sparkles"
        detail = level <= 1 ? "Orbs popped by a burst burst too." : "Burst chains go one more step."
    case .wideEchoes:
        title = "Safety Net"
        symbol = "shield.lefthalf.filled"
        detail = "The first \(Tuning.safetyNet(level: level)) orbs to reach the bottom each round are caught and popped."
    case .splitter:
        title = "Splitter"
        symbol = "arrow.triangle.branch"
        detail = level <= 1 ? "Popped orbs split into 2 small orbs worth \(Tuning.splitterChildValue) points each." : "Popped orbs split into 3 small orbs."
    case .longCombo:
        title = "Long Combo"
        symbol = "timer"
        if level <= 1 {
            detail = "Combos last a third longer between pops."
        } else if level == 2 {
            detail = "Combos last two thirds longer between pops."
        } else {
            detail = "Combos last twice as long between pops."
        }
    case .golden:
        title = "Golden"
        symbol = "star.fill"
        detail = level <= 1 ? "1 in 7 orbs turns gold, worth 5 points." : "Gold orbs are worth 8 points."
    case .echoGain:
        title = "Echo Gain"
        symbol = "waveform"
        detail = "Every echo pop scores x\(Tuning.echoGainText(level: level))."
    case .liveGain:
        title = "Live Gain"
        symbol = "hand.tap.fill"
        detail = "Your own pops score x\(Tuning.liveGain(level: level))."
    case .extraTaps:
        title = "Extra Taps"
        symbol = "plus.circle.fill"
        detail = level <= 1 ? "+\(Tuning.extraTapsPerLevel) taps every round." : "+\(Tuning.extraTapsPerLevel) more taps every round (+\(Tuning.extraTapsPerLevel * level) in all)."
    }
    return Card(kind: kind, level: level, title: title, detail: detail, symbol: symbol)
}

/// What a card changes, so an offer can show three different kinds of power.
enum EncoreCardCategory: Int, Equatable {
    case yourTaps
    case echoes
    case orbs
    case chain
    case combo

    /// Short tag shown on the card face.
    var tag: String {
        switch self {
        case .yourTaps: return "YOUR TAPS"
        case .echoes: return "ECHOES"
        case .orbs: return "ORBS"
        case .chain: return "CHAIN"
        case .combo: return "COMBO"
        }
    }
}

extension CardKind {
    /// The card's SF Symbol (same as on its card face).
    var symbolName: String {
        return encoreMakeCard(kind: self, level: 1).symbol
    }

    var category: EncoreCardCategory {
        switch self {
        case .liveGain, .extraTaps: return .yourTaps
        case .wideEchoes, .echoGain: return .echoes
        case .splitter, .golden: return .orbs
        case .blast, .aftershock: return .chain
        case .longCombo: return .combo
        }
    }
}

// MARK: - Orbs, events, phases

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
    /// `byBlast` is true when a burst popped it rather than a tap. `combo` is the combo this pop scored at:
    /// the count after a live pop, or for an echo pop the player's combo if its window is open, else 1.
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
    /// Points your own taps (and their bursts) scored this round, before leak penalties.
    let livePoints: Int
    /// Points the echoes (and their bursts) scored this round, before leak penalties.
    let echoPoints: Int
    var cleared: Bool { score >= quota }
    var shortfall: Int { max(0, quota - score) }
}

// MARK: - Private helper types

/// One base orb of a layer. Depends only on (seed, layer, fieldHeight).
fileprivate struct EncoreOrbDef {
    let id: Int
    let layer: Int
    let spawnTick: Int
    let x: Double
    let radius: Double
    let speed: Double
    let goldenRoll: Bool
    let note: Int
}

/// A recorded live tap.
fileprivate struct EncoreTap {
    let tick: Int
    let x: Double
    let y: Double
}

/// An echo tap due at some tick of the current round.
fileprivate struct EncoreEchoTap {
    let round: Int
    let x: Double
    let y: Double
}

fileprivate struct EncorePoint {
    let x: Double
    let y: Double
}

fileprivate struct EncoreTarget {
    let id: Int
    let dist: Double
}

fileprivate func encoreNote(x: Double, layer: Int) -> Int {
    let raw: Int = Int(x / 72.0)
    let column: Int = min(4, max(0, raw))
    let band: Int = (max(1, layer) - 1) % 3
    return column + 5 * band
}

fileprivate func encoreGoldenRoll(seed: UInt64, orbId: Int) -> Bool {
    let h: UInt64 = encoreMix(seed ^ 0x60_1D_E5_00_00_00_00_01, UInt64(truncatingIfNeeded: orbId))
    return h % 7 == 0
}

/// Builds layer `layer`'s orbs. Pure function of (seed, layer, fieldHeight).
fileprivate func encoreMakeLayer(seed: UInt64, layer: Int, fieldHeight: Double) -> [EncoreOrbDef] {
    let layerSeed: UInt64 = encoreMix(encoreMix(seed, UInt64(truncatingIfNeeded: layer)), fieldHeight.bitPattern)
    var rng = SeededRNG(seed: layerSeed)
    let count: Int = Tuning.orbCount(layer: layer)
    let radius: Double = Tuning.orbRadius(layer: layer)
    let fall: Int = Tuning.fallTicks(layer: layer)
    let quantum: Int = max(1, Tuning.spawnQuantum)
    let maxTick: Int = max(0, Tuning.roundTicks - fall - 12)
    let slotCount: Int = maxTick / quantum + 1
    let speed: Double = (fieldHeight + radius) / Double(max(1, fall))
    let margin: Double = 12
    let xLow: Double = radius + margin
    let xHigh: Double = max(xLow, Tuning.fieldWidth - radius - margin)
    let minGap: Double = 2.5 * radius

    var defs: [EncoreOrbDef] = []
    defs.reserveCapacity(count)
    for i in 0..<count {
        // Stratified spawn ticks: each orb gets its own slice of the window,
        // so a layer is spread out and ticks come out in ascending order.
        let sLow: Int = min(slotCount - 1, (slotCount * i) / count)
        var sHigh: Int = (slotCount * (i + 1)) / count - 1
        if sHigh < sLow { sHigh = sLow }
        if sHigh > slotCount - 1 { sHigh = slotCount - 1 }
        let spawnTick: Int = rng.int(in: sLow...sHigh) * quantum

        var x: Double = xLow + rng.unit() * (xHigh - xLow)
        var rerolls: Int = 0
        while rerolls < 12 && encoreCrowded(x: x, spawnTick: spawnTick, minGap: minGap, defs: defs) {
            x = xLow + rng.unit() * (xHigh - xLow)
            rerolls += 1
        }

        let id: Int = layer * 100 + i
        let def = EncoreOrbDef(
            id: id,
            layer: layer,
            spawnTick: spawnTick,
            x: x,
            radius: radius,
            speed: speed,
            goldenRoll: encoreGoldenRoll(seed: seed, orbId: id),
            note: encoreNote(x: x, layer: layer)
        )
        defs.append(def)
    }
    return defs
}

fileprivate func encoreCrowded(x: Double, spawnTick: Int, minGap: Double, defs: [EncoreOrbDef]) -> Bool {
    for d in defs {
        if abs(d.spawnTick - spawnTick) <= 24 && abs(d.x - x) < minGap {
            return true
        }
    }
    return false
}

// MARK: - Core

struct GameCore {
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

    // Private state
    private var speeds: [Double]                 // parallel to `orbs`
    private var levels: [Int]                    // indexed by encoreSlot
    private var recordings: [[EncoreTap]]        // index = round - 1
    private var layerDefs: [[EncoreOrbDef]]      // index = layer - 1
    private var spawnList: [EncoreOrbDef]
    private var spawnCursor: Int
    private var echoSchedule: [[EncoreEchoTap]]  // index = tick
    private var nextChildId: Int
    private var lastPopTick: Int
    private var statPops: Int
    private var statLivePops: Int
    private var statEchoPops: Int
    private var statLeaks: Int
    private var statBestCombo: Int
    private var statTapsUsed: Int
    private var statLivePoints: Int = 0
    private var statEchoPoints: Int = 0
    private var netLeft: Int = 0                 // safety-net catches left this round

    init(seed: UInt64, fieldHeight: Double) {
        self.seed = seed
        self.fieldHeight = fieldHeight
        self.round = 1
        self.tick = 0
        self.phase = .playing
        self.orbs = []
        self.roundScore = 0
        self.totalScore = 0
        self.combo = 0
        self.tapsLeft = 0
        self.history = []
        self.speeds = []
        self.levels = Array(repeating: 0, count: encoreSlotCount)
        self.recordings = []
        self.layerDefs = []
        self.spawnList = []
        self.spawnCursor = 0
        self.echoSchedule = []
        self.nextChildId = 100_000
        self.lastPopTick = -1_000_000
        self.statPops = 0
        self.statLivePops = 0
        self.statEchoPops = 0
        self.statLeaks = 0
        self.statBestCombo = 0
        self.statTapsUsed = 0
        setUpRound()
    }

    var quota: Int {
        return Tuning.quota(round: round)
    }

    var tapBudget: Int {
        return Tuning.tapBudget(round: round, extraTapsLevel: level(of: .extraTaps))
    }

    var echoCount: Int {
        return round - 1
    }

    func level(of kind: CardKind) -> Int {
        return levels[encoreSlot(kind)]
    }

    /// Ticks a combo survives between pops, including the longCombo card.
    var comboWindow: Int {
        return Tuning.comboWindowTicks + Tuning.longComboPerLevel * level(of: .longCombo)
    }

    /// Ticks left before the current combo breaks; 0 when there is no combo.
    var comboTicksLeft: Int {
        guard combo > 0 else { return 0 }
        return max(0, comboWindow - (tick - lastPopTick))
    }

    /// Reach added to an orb's radius for echo taps. No card changes it any more
    /// (wideEchoes is now the Safety Net), so this is always the base value.
    var echoReach: Double {
        return Tuning.echoReach
    }

    // MARK: Public actions

    /// Apply a live tap right now, at the current tick. Returns what happened.
    /// Does nothing (returns []) unless phase == .playing. When tapsLeft == 0 returns [.tapRefused].
    mutating func liveTap(x: Double, y: Double) -> [GameEvent] {
        guard phase == .playing else { return [] }
        if tapsLeft <= 0 {
            return [GameEvent.tapRefused(x: x, y: y)]
        }
        tapsLeft -= 1
        statTapsUsed += 1
        let index: Int = round - 1
        if index >= 0 && index < recordings.count {
            recordings[index].append(EncoreTap(tick: tick, x: x, y: y))
        }
        var events: [GameEvent] = []
        resolveTap(x: x, y: y, source: TapSource.live, reach: Tuning.liveReach, events: &events)
        return events
    }

    /// Advance one tick.
    mutating func step() -> [GameEvent] {
        guard phase == .playing else { return [] }
        var events: [GameEvent] = []

        // 0. The combo lapses once its window has passed with no pop of the player's own,
        // so `combo` is always what an echo pop would score at (never a stale count).
        if combo > 0 && tick - lastPopTick > comboWindow {
            combo = 0
        }

        // 1. Replay echo taps recorded at this tick (rounds ascending, taps in recorded order).
        // Echoes run BEFORE this tick's spawns on purpose: a live tap recorded with tick t
        // was made after step(t-1) finished, so it saw every orb spawned up to t-1, moved
        // (t - spawnTick) times, and none of the orbs due at tick t. Replaying here gives
        // the echo exactly that same field, so an echo pops what the live tap popped.
        // (Spawning first would let an echo see, and possibly hit, an orb that the live
        // tap could not.)
        if tick >= 0 && tick < echoSchedule.count {
            let due: [EncoreEchoTap] = echoSchedule[tick]
            if !due.isEmpty {
                let reach: Double = Tuning.echoReach
                for e in due {
                    resolveTap(x: e.x, y: e.y, source: TapSource.echo(round: e.round), reach: reach, events: &events)
                }
            }
        }

        // 2. Spawn orbs due at this tick.
        while spawnCursor < spawnList.count && spawnList[spawnCursor].spawnTick <= tick {
            let def: EncoreOrbDef = spawnList[spawnCursor]
            spawnCursor += 1
            let golden: Bool = def.goldenRoll && level(of: .golden) > 0
            let orb = Orb(
                id: def.id,
                layer: def.layer,
                x: def.x,
                y: fieldHeight + def.radius,
                radius: def.radius,
                isGolden: golden,
                isChild: false,
                note: def.note
            )
            orbs.append(orb)
            speeds.append(def.speed)
            events.append(GameEvent.orbSpawned(orb))
        }

        // 3. Move every orb.
        var m: Int = 0
        while m < orbs.count {
            orbs[m].y -= speeds[m]
            m += 1
        }

        // 4. Orbs with y <= 0: splitter children fade away silently; the safety net
        // (wideEchoes) catches the round's first few others as a pop by the newest
        // echo; the rest leak.
        var i: Int = 0
        while i < orbs.count {
            if orbs[i].y <= 0 {
                if orbs[i].isChild {
                    orbs.remove(at: i)
                    speeds.remove(at: i)
                } else if netLeft > 0 {
                    netLeft -= 1
                    let netSource: TapSource = round >= 2 ? TapSource.echo(round: round - 1) : TapSource.live
                    var noImmune: [Int] = []
                    _ = popOrb(at: i, source: netSource, byBlast: false, canSplit: false, events: &events, immune: &noImmune)
                } else {
                    let leaked: Orb = orbs[i]
                    orbs.remove(at: i)
                    speeds.remove(at: i)
                    let penalty: Int = Tuning.leakPenalty(round: round)
                    roundScore = max(0, roundScore - penalty)
                    combo = 0
                    statLeaks += 1
                    events.append(GameEvent.orbLeaked(orb: leaked, penalty: penalty))
                }
            } else {
                i += 1
            }
        }

        // 5. Advance the tick; finish the round after its last tick.
        tick += 1
        if tick >= Tuning.roundTicks {
            finishRound()
        }
        return events
    }

    /// Three distinct cards for the pick after the current (just cleared) round.
    /// Deterministic for (seed, round, owned cards). Empty when no pick is due.
    func cardOffer() -> [Card] {
        guard phase == .roundCleared(offersCard: true) else { return [] }
        var pool: [CardKind] = eligibleKinds()
        var rng = SeededRNG(seed: encoreMix(seed ^ 0xCA2D_0FFE_2000_0001, UInt64(truncatingIfNeeded: round)))
        var kinds: [CardKind] = []
        var usedCategories: [EncoreCardCategory] = []

        // The first offer of a run always shows Blast, the most visible power.
        var ownsAny: Bool = false
        for lv in levels where lv > 0 {
            ownsAny = true
        }
        if !ownsAny, let blastIndex = pool.firstIndex(of: CardKind.blast) {
            pool.remove(at: blastIndex)
            kinds.append(CardKind.blast)
            usedCategories.append(CardKind.blast.category)
        }

        // Prefer kinds from categories not offered yet; fall back to any eligible kind.
        while kinds.count < 3 && !pool.isEmpty {
            var candidates: [Int] = []
            var p: Int = 0
            while p < pool.count {
                if !usedCategories.contains(pool[p].category) {
                    candidates.append(p)
                }
                p += 1
            }
            let pickIndex: Int
            if candidates.isEmpty {
                pickIndex = rng.int(in: 0...(pool.count - 1))
            } else {
                pickIndex = candidates[rng.int(in: 0...(candidates.count - 1))]
            }
            let kind: CardKind = pool[pickIndex]
            pool.remove(at: pickIndex)
            kinds.append(kind)
            usedCategories.append(kind.category)
        }

        // Blast (when forced in) lands in a seeded slot rather than always first.
        if !ownsAny && kinds.count > 1 && kinds[0] == CardKind.blast {
            let slot: Int = rng.int(in: 0...(kinds.count - 1))
            kinds.swapAt(0, slot)
        }

        var cards: [Card] = []
        for kind in kinds {
            cards.append(encoreMakeCard(kind: kind, level: level(of: kind) + 1))
        }
        return cards
    }

    /// From .roundCleared: start the next round, applying `picked`.
    /// Ignored in any other phase.
    mutating func beginNextRound(picked: CardKind?) {
        guard case .roundCleared(let offersCard) = phase else { return }
        if offersCard, let kind = picked {
            var allowed: Bool = false
            for card in cardOffer() where card.kind == kind {
                allowed = true
            }
            if allowed {
                let slot: Int = encoreSlot(kind)
                levels[slot] = min(Tuning.maxLevel(kind), levels[slot] + 1)
            }
        }
        round += 1
        phase = .playing
        setUpRound()
    }

    /// Replays the current round from its start with the same echoes (used by the
    /// tutorial instead of ending the run). Discards this round's recorded taps,
    /// keeps every earlier round's recording and every card. When the round had
    /// already finished, its summary is removed and its score taken back out of
    /// totalScore. Deterministic: the same field as the first attempt.
    mutating func restartRound() {
        if phase != .playing, let last = history.last, last.round == round {
            history.removeLast()
            totalScore -= last.score
        }
        let index: Int = round - 1
        if index >= 0 && index < recordings.count {
            recordings[index] = []
        }
        phase = .playing
        setUpRound()
    }

    // MARK: Private

    private func eligibleKinds() -> [CardKind] {
        var result: [CardKind] = []
        for kind in CardKind.allCases {
            if level(of: kind) >= Tuning.maxLevel(kind) { continue }
            if kind == .aftershock && level(of: .blast) == 0 { continue }
            result.append(kind)
        }
        return result
    }

    private mutating func setUpRound() {
        tick = 0
        orbs = []
        speeds = []
        roundScore = 0
        combo = 0
        tapsLeft = tapBudget
        nextChildId = 100_000
        lastPopTick = -1_000_000
        statPops = 0
        statLivePops = 0
        statEchoPops = 0
        statLeaks = 0
        statBestCombo = 0
        statTapsUsed = 0
        statLivePoints = 0
        statEchoPoints = 0
        netLeft = Tuning.safetyNet(level: level(of: .wideEchoes))

        while recordings.count < round {
            recordings.append([])
        }
        while layerDefs.count < round {
            let layer: Int = layerDefs.count + 1
            layerDefs.append(encoreMakeLayer(seed: seed, layer: layer, fieldHeight: fieldHeight))
        }

        // Spawn list for layers 1...round, sorted by (spawnTick, layer, id).
        var list: [EncoreOrbDef] = []
        var l: Int = 0
        while l < round && l < layerDefs.count {
            list.append(contentsOf: layerDefs[l])
            l += 1
        }
        list.sort { (a: EncoreOrbDef, b: EncoreOrbDef) -> Bool in
            if a.spawnTick != b.spawnTick { return a.spawnTick < b.spawnTick }
            if a.layer != b.layer { return a.layer < b.layer }
            return a.id < b.id
        }
        spawnList = list
        spawnCursor = 0

        // Echo taps indexed by tick: earlier rounds ascending, taps in recorded order.
        var schedule: [[EncoreEchoTap]] = Array(repeating: [EncoreEchoTap](), count: Tuning.roundTicks)
        var r: Int = 0
        while r < round - 1 && r < recordings.count {
            for t in recordings[r] {
                if t.tick >= 0 && t.tick < Tuning.roundTicks {
                    schedule[t.tick].append(EncoreEchoTap(round: r + 1, x: t.x, y: t.y))
                }
            }
            r += 1
        }
        echoSchedule = schedule
    }

    private mutating func finishRound() {
        let summary = RoundSummary(
            round: round,
            score: roundScore,
            quota: quota,
            pops: statPops,
            livePops: statLivePops,
            echoPops: statEchoPops,
            leaks: statLeaks,
            bestCombo: statBestCombo,
            tapsUsed: statTapsUsed,
            livePoints: statLivePoints,
            echoPoints: statEchoPoints
        )
        history.append(summary)
        totalScore += roundScore
        orbs = []
        speeds = []
        if summary.cleared {
            let offers: Bool = (round % Tuning.cardEveryRounds == 0) && !eligibleKinds().isEmpty
            phase = .roundCleared(offersCard: offers)
        } else {
            phase = .gameOver
        }
    }

    /// Resolves one tap (live or echo): nearest orb within reach pops, then any blast chain.
    /// Echo layer limit: an echo recorded in round k, and every burst it sets off, only sees
    /// orbs of layers 1...k. Orbs of newer layers pass through it as if they were not there,
    /// so the newest layer is always the player's to pop. Live taps and their bursts can pop
    /// anything. (The safety net is not a tap and is not limited.)
    private mutating func resolveTap(x: Double, y: Double, source: TapSource, reach: Double, events: inout [GameEvent]) {
        let maxLayer: Int
        switch source {
        case .live:
            maxLayer = 0                       // 0 = no limit
        case .echo(round: let recordedIn):
            maxLayer = max(1, recordedIn)
        }
        var best: Int = -1
        var bestDist: Double = Double.greatestFiniteMagnitude
        var k: Int = 0
        while k < orbs.count {
            let o: Orb = orbs[k]
            if maxLayer == 0 || o.layer <= maxLayer {
                let dx: Double = o.x - x
                let dy: Double = o.y - y
                let d: Double = (dx * dx + dy * dy).squareRoot()
                if d <= o.radius + reach && d < bestDist {
                    best = k
                    bestDist = d
                }
            }
            k += 1
        }
        events.append(GameEvent.tap(x: x, y: y, source: source, hit: best >= 0))
        guard best >= 0 else { return }

        // Children spawned anywhere in this chain are immune to its blasts.
        var immune: [Int] = []
        let first: Orb = popOrb(at: best, source: source, byBlast: false, canSplit: true, events: &events, immune: &immune)

        let blastLevel: Int = level(of: .blast)
        guard blastLevel > 0 else { return }
        let radius: Double = Tuning.blastBaseRadius + Tuning.blastPerLevel * Double(blastLevel - 1)
        let generations: Int = 1 + level(of: .aftershock)

        var frontier: [EncorePoint] = [EncorePoint(x: first.x, y: first.y)]
        var gen: Int = 0
        while gen < generations && !frontier.isEmpty {
            var nextFrontier: [EncorePoint] = []
            for centre in frontier {
                events.append(GameEvent.blast(x: centre.x, y: centre.y, radius: radius, source: source))
                var targets: [EncoreTarget] = []
                for o in orbs {
                    if immune.contains(o.id) { continue }
                    if maxLayer > 0 && o.layer > maxLayer { continue }
                    let dx: Double = o.x - centre.x
                    let dy: Double = o.y - centre.y
                    let d: Double = (dx * dx + dy * dy).squareRoot()
                    if d <= radius + o.radius {
                        targets.append(EncoreTarget(id: o.id, dist: d))
                    }
                }
                targets.sort { (a: EncoreTarget, b: EncoreTarget) -> Bool in
                    if a.dist != b.dist { return a.dist < b.dist }
                    return a.id < b.id
                }
                for t in targets {
                    if let idx = orbs.firstIndex(where: { (o: Orb) -> Bool in o.id == t.id }) {
                        let popped: Orb = popOrb(at: idx, source: source, byBlast: true, canSplit: true, events: &events, immune: &immune)
                        nextFrontier.append(EncorePoint(x: popped.x, y: popped.y))
                    }
                }
            }
            frontier = nextFrontier
            gen += 1
        }
    }

    /// Pops the orb at `index`: scores it, emits the event, then splits it when the splitter is
    /// owned and `canSplit` is true (false for a safety-net catch at the floor).
    private mutating func popOrb(at index: Int, source: TapSource, byBlast: Bool, canSplit: Bool,
                                 events: inout [GameEvent], immune: inout [Int]) -> Orb {
        let orb: Orb = orbs[index]
        let parentSpeed: Double = speeds[index]
        orbs.remove(at: index)
        speeds.remove(at: index)

        // Conductor rule: only the player's own pops (a tap, or a burst it set off) build
        // the combo and keep its window open. An echo pop scores at that combo while the
        // window is open and at x1 otherwise, and never extends it.
        let window: Int = Tuning.comboWindowTicks + Tuning.longComboPerLevel * level(of: .longCombo)
        let eventCombo: Int
        switch source {
        case .live:
            if tick - lastPopTick <= window {
                combo += 1
            } else {
                combo = 1
            }
            lastPopTick = tick
            if combo > statBestCombo { statBestCombo = combo }
            eventCombo = combo
        case .echo:
            eventCombo = (combo > 0 && tick - lastPopTick <= window) ? combo : 1
        }
        let multiplier: Int = min(eventCombo, Tuning.comboCap)

        var value: Int = 1
        if orb.isGolden {
            value = level(of: .golden) >= 2 ? 8 : Tuning.goldenValue
        } else if orb.isChild {
            value = Tuning.splitterChildValue
        } else if byBlast {
            value = Tuning.burstPopValue
        }
        let points: Int
        switch source {
        case .live:
            let gain: Int = Tuning.liveGain(level: level(of: .liveGain))
            statLivePops += 1
            points = value * multiplier * gain
        case .echo:
            // Echo Gain x(1 + 0.5 * level), in integer halves.
            let halves: Int = Tuning.echoGainHalves(level: level(of: .echoGain))
            statEchoPops += 1
            points = (value * multiplier * halves) / 2
        }
        statPops += 1
        roundScore += points
        switch source {
        case .live:
            statLivePoints += points
        case .echo:
            statEchoPoints += points
        }
        events.append(GameEvent.orbPopped(orb: orb, source: source, points: points, combo: eventCombo, byBlast: byBlast))

        let splitLevel: Int = level(of: .splitter)
        if canSplit && splitLevel > 0 && !orb.isChild {
            let n: Int = splitLevel >= 2 ? 3 : 2
            let childRadius: Double = orb.radius * 0.6
            let childSpeed: Double = parentSpeed * Tuning.splitterChildSpeed
            let spread: Double = orb.radius * 0.9
            var c: Int = 0
            while c < n {
                let fraction: Double = n > 1 ? Double(c) / Double(n - 1) : 0.5
                var cx: Double = orb.x - spread + 2.0 * spread * fraction
                cx = min(Tuning.fieldWidth - childRadius, max(childRadius, cx))
                let child = Orb(
                    id: nextChildId,
                    layer: orb.layer,
                    x: cx,
                    y: orb.y,
                    radius: childRadius,
                    isGolden: false,
                    isChild: true,
                    note: encoreNote(x: cx, layer: orb.layer)
                )
                nextChildId += 1
                orbs.append(child)
                speeds.append(childSpeed)
                immune.append(child.id)
                events.append(GameEvent.orbSpawned(child))
                c += 1
            }
        }
        return orb
    }
}

// MARK: - Debug self-check (never called; documents expected behaviour)

#if DEBUG
/// Runs a seeded core for 3 rounds with scripted taps (each orb of the newest
/// layer is tapped once when it reaches mid-screen) and returns failed
/// assertion messages; empty when everything holds.
func encoreCoreSelfCheck() -> [String] {
    var failures: [String] = []

    if Tuning.quota(round: 1) != 3 { failures.append("quota(1) should be 3, got \(Tuning.quota(round: 1))") }
    if Tuning.quota(round: 2) != 8 { failures.append("quota(2) should be 8, got \(Tuning.quota(round: 2))") }
    if Tuning.quota(round: 3) != 22 { failures.append("quota(3) should be 22, got \(Tuning.quota(round: 3))") }
    if Tuning.quota(round: 4) != 34 { failures.append("quota(4) should be 34, got \(Tuning.quota(round: 4))") }
    if Tuning.quota(round: 11) != 690 { failures.append("quota(11) should be 690, got \(Tuning.quota(round: 11))") }
    if Tuning.leakPenalty(round: 1) != 1 { failures.append("leakPenalty(1) should be 1, got \(Tuning.leakPenalty(round: 1))") }
    if Tuning.leakPenalty(round: 4) != 4 { failures.append("leakPenalty(4) should be 4, got \(Tuning.leakPenalty(round: 4))") }
    if Tuning.orbCount(layer: 1) != 6 { failures.append("round 1 should have 6 orbs") }

    struct RunResult {
        var trace: [String] = []
        var history: [RoundSummary] = []
        var totalScore: Int = 0
        var echoLayer1PopsInRound2: Int = 0
        var tapCountFailures: [String] = []
    }

    func runOnce() -> RunResult {
        var result = RunResult()
        var core = GameCore(seed: 0xE4C0_2E00_1234_5678, fieldHeight: 720)
        if core.quota != 3 { result.tapCountFailures.append("core.quota in round 1 should be 3, got \(core.quota)") }
        if core.tapsLeft != core.tapBudget { result.tapCountFailures.append("tapsLeft should start at tapBudget") }
        var tapped: [Int] = []
        var guardTicks: Int = 0
        while core.round <= 3 && guardTicks < 10_000 {
            guardTicks += 1
            switch core.phase {
            case .gameOver:
                guardTicks = 10_000
            case .roundCleared(let offersCard):
                if core.round >= 3 {
                    guardTicks = 10_000
                } else {
                    let offer: [Card] = core.cardOffer()
                    if offersCard && offer.isEmpty { result.tapCountFailures.append("card due but offer empty") }
                    if !offersCard && !offer.isEmpty { result.tapCountFailures.append("offer should be empty when no card is due") }
                    let pick: CardKind? = offersCard ? offer.first?.kind : nil
                    result.trace.append("pick \(String(describing: pick))")
                    core.beginNextRound(picked: pick)
                    tapped = []
                    if core.tapsLeft != core.tapBudget { result.tapCountFailures.append("tapsLeft should reset to tapBudget") }
                    if core.quota != Tuning.quota(round: core.round) { result.tapCountFailures.append("quota mismatch in round \(core.round)") }
                }
            case .playing:
                let newest: Int = core.round
                let snapshot: [Orb] = core.orbs
                for orb in snapshot where orb.layer == newest && !orb.isChild && !tapped.contains(orb.id) {
                    if orb.y <= core.fieldHeight / 2 {
                        tapped.append(orb.id)
                        if let current = core.orbs.first(where: { (o: Orb) -> Bool in o.id == orb.id }) {
                            let before: Int = core.tapsLeft
                            let events: [GameEvent] = core.liveTap(x: current.x, y: current.y)
                            if before > 0 && core.tapsLeft != before - 1 {
                                result.tapCountFailures.append("tapsLeft should drop by 1 (was \(before), now \(core.tapsLeft))")
                            }
                            for e in events { result.trace.append("r\(core.round)t\(core.tick) \(String(describing: e))") }
                        }
                    }
                }
                let roundBefore: Int = core.round
                let events: [GameEvent] = core.step()
                for e in events {
                    result.trace.append("r\(roundBefore) \(String(describing: e))")
                    if roundBefore == 2,
                       case .orbPopped(orb: let orb, source: let source, points: _, combo: _, byBlast: _) = e,
                       source == TapSource.echo(round: 1),
                       orb.layer == 1 {
                        result.echoLayer1PopsInRound2 += 1
                    }
                }
            }
        }
        result.history = core.history
        result.totalScore = core.totalScore
        return result
    }

    let a: RunResult = runOnce()
    let b: RunResult = runOnce()

    failures.append(contentsOf: a.tapCountFailures)
    if a.trace != b.trace { failures.append("two identical runs produced different event traces") }
    if a.history != b.history { failures.append("two identical runs produced different histories") }
    if a.totalScore != b.totalScore { failures.append("two identical runs produced different total scores") }
    if a.history.count < 3 { failures.append("expected 3 finished rounds, got \(a.history.count)") }
    if let first = a.history.first {
        if first.quota != 3 { failures.append("round 1 summary quota should be 3") }
        if !first.cleared { failures.append("round 1 should be cleared by tapping every orb") }
        if first.livePops != 6 { failures.append("round 1 should have 6 live pops, got \(first.livePops)") }
    }
    if a.history.count >= 2 {
        if a.history[1].quota != 8 { failures.append("round 2 summary quota should be 8") }
        if a.history[1].echoPops < 1 { failures.append("round 2 should have echo pops") }
    }
    if a.echoLayer1PopsInRound2 < 1 {
        failures.append("echo of round 1 should pop layer 1 orbs in round 2")
    }
    failures.append(contentsOf: encoreLayerLimitSelfCheck())
    return failures
}

/// Echo layer limit: in round 1 a tap is placed where layer 2's first orb will be at tick T
/// of round 2. In round 2 that echo tap must pass through the orb (no pop, the tap shows as
/// a miss); a live tap on the same orb right after must pop it. Mirrors tools-sim/core.py
/// layer_limit_check().
func encoreLayerLimitSelfCheck() -> [String] {
    var failures: [String] = []
    let seed: UInt64 = 0xE4C0_2E00_1234_5678
    let height: Double = 720
    let defs: [EncoreOrbDef] = encoreMakeLayer(seed: seed, layer: 2, fieldHeight: height)
    guard let d2 = defs.first else {
        failures.append("layer limit: layer 2 has no orbs")
        return failures
    }
    let hitTick: Int = d2.spawnTick + Tuning.fallTicks(layer: 2) / 2
    let hitY: Double = height + d2.radius - d2.speed * Double(hitTick - d2.spawnTick)

    var core = GameCore(seed: seed, fieldHeight: height)
    var tapped: [Int] = []
    var guardTicks: Int = 0
    while core.phase == .playing && guardTicks < 1000 {
        guardTicks += 1
        if core.tick == hitTick {
            _ = core.liveTap(x: d2.x, y: hitY)
        }
        let snapshot: [Orb] = core.orbs
        for o in snapshot where o.layer == 1 && !tapped.contains(o.id) && o.y <= height / 2 {
            tapped.append(o.id)
            _ = core.liveTap(x: o.x, y: o.y)
        }
        _ = core.step()
    }
    if core.phase != .roundCleared(offersCard: false) {
        failures.append("layer limit: round 1 should clear with no card offer")
        return failures
    }
    core.beginNextRound(picked: nil)

    var echoPopped: Bool = false
    var echoMissed: Bool = false
    guardTicks = 0
    while core.phase == .playing && core.tick <= hitTick && guardTicks < 1000 {
        guardTicks += 1
        let at: Int = core.tick
        let events: [GameEvent] = core.step()
        for e in events {
            switch e {
            case .orbPopped(orb: let orb, source: _, points: _, combo: _, byBlast: _):
                if orb.id == d2.id { echoPopped = true }
            case .tap(x: let tx, y: let ty, source: let source, hit: let hit):
                if at == hitTick && source == TapSource.echo(round: 1) && !hit
                    && abs(tx - d2.x) < 0.001 && abs(ty - hitY) < 0.001 {
                    echoMissed = true
                }
            default:
                break
            }
        }
    }
    if echoPopped { failures.append("an echo of round 1 must not pop a layer 2 orb") }
    if !echoMissed { failures.append("the round 1 echo tap on the layer 2 orb should show as a miss") }

    var livePopped: Bool = false
    if let target = core.orbs.first(where: { (o: Orb) -> Bool in o.id == d2.id }) {
        let events: [GameEvent] = core.liveTap(x: target.x, y: target.y)
        for e in events {
            if case .orbPopped(orb: let orb, source: let source, points: _, combo: _, byBlast: _) = e,
               orb.id == d2.id, source == TapSource.live {
                livePopped = true
            }
        }
    }
    if !livePopped { failures.append("a live tap should pop the layer 2 orb") }
    return failures
}
#endif
