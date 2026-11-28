import Foundation
import UIKit

// Local-only run log: one record per finished run, kept in a JSON file in the
// app's Application Support directory. Nothing here touches the network; the
// data leaves the phone only if the player exports and shares it themselves.
// Every file error is swallowed: logging must never affect the game.

// MARK: Records

/// One finished round. Short, stable field names.
struct RunLogRound: Codable, Equatable, Sendable {
    var r: Int
    var score: Int
    var quota: Int
    var pops: Int
    var livePops: Int
    var echoPops: Int
    var livePts: Int
    var echoPts: Int
    var leaks: Int
    var combo: Int
    var taps: Int
    var budget: Int
    var cleared: Bool
}

/// One card pick: the round after which it was offered, the kinds offered, the kind picked.
struct RunLogCards: Codable, Equatable, Sendable {
    var after: Int
    var offered: [String]
    var picked: String?
}

enum RunLogEnd: String {
    case gameOver
    case quitToTitle
    case restarted
    case skippedTutorial
    case finishedTutorial
    case backgrounded
    case abandoned
}

struct RunLogRun: Codable, Equatable, Sendable {
    var v: Int = 1
    var app: String = ""
    var build: String = ""
    var idx: Int = 0
    /// ISO-8601 start time (UTC).
    var start: String = ""
    /// The run's seed as a decimal string (UInt64 does not fit a JSON number safely).
    var seed: String = ""
    var fh: Double = 0
    var tut: Bool = false
    var end: String = "abandoned"
    var rounds: [RunLogRound] = []
    var cards: [RunLogCards] = []
    var reached: Int = 0
    var total: Int = 0
    var short: Int = 0
    var leaks: Int = 0
    var unused: Int = 0
    /// Seconds from the game-over screen appearing to Play Again; null otherwise.
    var restart: Double? = nil
    var pauses: Int = 0
    /// Tutorial only: rounds replayed after missing the goal.
    var retries: Int = 0

    enum CodingKeys: String, CodingKey {
        case v, app, build, idx, start, seed, fh, tut, end, rounds, cards
        case reached, total, short, leaks, unused, restart, pauses, retries
    }

    /// Written by hand only so `restart` appears as null rather than being left out.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(v, forKey: .v)
        try c.encode(app, forKey: .app)
        try c.encode(build, forKey: .build)
        try c.encode(idx, forKey: .idx)
        try c.encode(start, forKey: .start)
        try c.encode(seed, forKey: .seed)
        try c.encode(fh, forKey: .fh)
        try c.encode(tut, forKey: .tut)
        try c.encode(end, forKey: .end)
        try c.encode(rounds, forKey: .rounds)
        try c.encode(cards, forKey: .cards)
        try c.encode(reached, forKey: .reached)
        try c.encode(total, forKey: .total)
        try c.encode(short, forKey: .short)
        try c.encode(leaks, forKey: .leaks)
        try c.encode(unused, forKey: .unused)
        if let seconds = restart {
            try c.encode(seconds, forKey: .restart)
        } else {
            try c.encodeNil(forKey: .restart)
        }
        try c.encode(pauses, forKey: .pauses)
        try c.encode(retries, forKey: .retries)
    }
}

/// What is stored on disk.
struct RunLogFile: Codable, Sendable {
    var v: Int = 1
    /// Index the next run gets.
    var next: Int = 1
    var runs: [RunLogRun] = []
    /// The run in progress when the app last went to the background. If the
    /// app is killed there, the next launch records it as "backgrounded".
    var open: RunLogRun? = nil
}

/// Quick numbers for the title screen.
struct RunLogStats: Equatable {
    let runs: Int
    /// Non-tutorial runs.
    let realRuns: Int
    let medianRound: Double
    /// Percent of game-overs followed by Play Again within 5 seconds; nil when there were none.
    let quickRestartPercent: Int?
}

// MARK: Log

@MainActor
final class RunLog: ObservableObject {
    static let shared = RunLog()

    static let maxRuns: Int = 500
    static let maxTextLines: Int = 60
    static let quickRestartSeconds: Double = 5

    /// Runs stored. Updated only outside view updates (load, append, clear).
    @Published private(set) var runCount: Int = 0

    private var loaded: Bool = false
    private var file: RunLogFile = RunLogFile()
    private var current: RunLogRun? = nil
    /// When the game-over screen of the last committed run appeared, until Play Again or leaving.
    private var gameOverShownAt: Date? = nil
    private var gameOverRunIdx: Int? = nil
    private let ioQueue: DispatchQueue = DispatchQueue(label: "encore.runlog.io")
    private let isoFormatter: ISO8601DateFormatter = ISO8601DateFormatter()

    private init() {}

    // MARK: Hooks (called by GameModel, one line each)

    /// A new run (or tutorial) begins. Closes any run still open as "abandoned"
    /// and, if the game-over screen was showing, records the restart delay.
    func runStarted(seed: UInt64, fieldHeight: Double, tutorial: Bool) {
        ensureLoaded()
        if let shown = gameOverShownAt, let idx = gameOverRunIdx,
           let i = file.runs.lastIndex(where: { $0.idx == idx }) {
            let seconds: Double = Date().timeIntervalSince(shown)
            file.runs[i].restart = (max(0, seconds) * 10).rounded() / 10
            save()
        }
        gameOverShownAt = nil
        gameOverRunIdx = nil
        endRun(.abandoned)
        var run = RunLogRun()
        run.app = RunLog.appVersion
        run.build = RunLog.appBuild
        run.idx = file.next
        file.next += 1
        run.start = isoFormatter.string(from: Date())
        run.seed = String(seed)
        run.fh = fieldHeight
        run.tut = tutorial
        current = run
    }

    func roundStarted(_ round: Int) {
        guard var run = current else { return }
        run.reached = max(run.reached, round)
        current = run
    }

    /// `summary` is the core's `history.last`; `tapBudget` is the finished round's budget.
    func roundEnded(_ summary: RoundSummary?, tapBudget: Int) {
        guard let s = summary, var run = current else { return }
        let entry = RunLogRound(r: s.round,
                                score: s.score,
                                quota: s.quota,
                                pops: s.pops,
                                livePops: s.livePops,
                                echoPops: s.echoPops,
                                livePts: s.livePoints,
                                echoPts: s.echoPoints,
                                leaks: s.leaks,
                                combo: s.bestCombo,
                                taps: s.tapsUsed,
                                budget: tapBudget,
                                cleared: s.cleared)
        if let last = run.rounds.last, last.r == s.round {
            run.rounds[run.rounds.count - 1] = entry
        } else {
            run.rounds.append(entry)
        }
        run.reached = max(run.reached, s.round)
        current = run
    }

    /// Tutorial "Try again": the core drops the failed round, so the log does too.
    func roundRetried() {
        guard var run = current else { return }
        if !run.rounds.isEmpty {
            run.rounds.removeLast()
        }
        run.retries += 1
        current = run
    }

    func cardsOffered(after round: Int, kinds: [CardKind]) {
        guard var run = current else { return }
        let entry = RunLogCards(after: round, offered: kinds.map { $0.rawValue }, picked: nil)
        if let last = run.cards.last, last.after == round {
            run.cards[run.cards.count - 1] = entry
        } else {
            run.cards.append(entry)
        }
        current = run
    }

    func cardPicked(_ kind: CardKind) {
        guard var run = current, !run.cards.isEmpty else { return }
        run.cards[run.cards.count - 1].picked = kind.rawValue
        current = run
    }

    func paused() {
        guard var run = current else { return }
        run.pauses += 1
        current = run
    }

    /// The game-over screen is now showing for the run just committed.
    func gameOverShown() {
        guard let last = file.runs.last, last.end == RunLogEnd.gameOver.rawValue, last.restart == nil else { return }
        gameOverShownAt = Date()
        gameOverRunIdx = last.idx
    }

    /// Back to the title: closes an open run as "quitToTitle"; a game-over restart delay stays null.
    func backToTitle() {
        gameOverShownAt = nil
        gameOverRunIdx = nil
        endRun(.quitToTitle)
    }

    /// The app is no longer active. Saves the open run so a kill in the background still records it.
    func appInactive() {
        gameOverShownAt = nil
        gameOverRunIdx = nil
        guard var run = current else { return }
        ensureLoaded()
        run.end = RunLogEnd.backgrounded.rawValue
        RunLog.finalize(&run)
        file.open = run
        save()
    }

    /// Commits the open run, if any, exactly once. A no-op when no run is open.
    func endRun(_ end: RunLogEnd) {
        guard var run = current else { return }
        current = nil
        ensureLoaded()
        run.end = end.rawValue
        RunLog.finalize(&run)
        file.open = nil
        append(run)
        save()
    }

    // MARK: Title screen

    /// Loads the file if needed (call outside `body`).
    func prepare() {
        ensureLoaded()
    }

    func clear() {
        ensureLoaded()
        file.runs = []
        file.open = nil
        gameOverShownAt = nil
        gameOverRunIdx = nil
        runCount = 0
        save()
    }

    func stats() -> RunLogStats {
        ensureLoaded()
        let real: [RunLogRun] = file.runs.filter { !$0.tut }
        var median: Double = 0
        let reached: [Int] = real.map { $0.reached }.sorted()
        if !reached.isEmpty {
            let mid = reached.count / 2
            if reached.count % 2 == 1 {
                median = Double(reached[mid])
            } else {
                median = Double(reached[mid - 1] + reached[mid]) / 2.0
            }
        }
        let overs: [RunLogRun] = real.filter { $0.end == RunLogEnd.gameOver.rawValue }
        var percent: Int? = nil
        if !overs.isEmpty {
            var quick = 0
            for run in overs {
                if let s = run.restart, s <= RunLog.quickRestartSeconds {
                    quick += 1
                }
            }
            percent = Int((Double(quick) * 100.0 / Double(overs.count)).rounded())
        }
        return RunLogStats(runs: file.runs.count, realRuns: real.count, medianRound: median, quickRestartPercent: percent)
    }

    // MARK: Export

    /// Writes the human-pasteable export to the temporary directory. Nil if writing failed.
    func exportFileURL() -> URL? {
        ensureLoaded()
        let text = exportText()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("encore-play-data.txt", isDirectory: false)
        do {
            try Data(text.utf8).write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func exportText() -> String {
        ensureLoaded()
        let runs = file.runs
        var out: String = "Encore play data\n"
        let device = UIDevice.current
        out += "app \(RunLog.appVersion) (\(RunLog.appBuild)) - \(device.model) - \(device.systemName) \(device.systemVersion)\n"
        let tutorialCount = runs.filter { $0.tut }.count
        out += "runs \(runs.count) (\(tutorialCount) tutorial)"
        let starts: [String] = runs.map { $0.start }.filter { !$0.isEmpty }.sorted()
        if let first = starts.first, let last = starts.last {
            out += " - \(String(first.prefix(10))) to \(String(last.prefix(10))) (UTC)"
        }
        out += "\n"
        let shown: [RunLogRun] = Array(runs.suffix(RunLog.maxTextLines))
        if shown.count < runs.count {
            out += "lines: latest \(shown.count) of \(runs.count), oldest first (JSON below has all)\n"
        }
        out += "round entry = round:score/quota L<leaks> c<best combo>\n\n"
        for run in shown {
            out += RunLog.line(run) + "\n"
        }
        out += "\nJSON\n[\n"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var jsonLines: [String] = []
        for run in runs {
            if let data = try? encoder.encode(run), let s = String(data: data, encoding: .utf8) {
                jsonLines.append(s)
            }
        }
        out += jsonLines.joined(separator: ",\n")
        out += "\n]\n"
        return out
    }

    // MARK: Private

    private static var appVersion: String {
        return (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "?"
    }

    private static var appBuild: String {
        return (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "?"
    }

    /// Totals from the logged rounds.
    private static func finalize(_ run: inout RunLogRun) {
        var total = 0
        var leaks = 0
        var unused = 0
        for r in run.rounds {
            total += r.score
            leaks += r.leaks
            unused += max(0, r.budget - r.taps)
        }
        run.total = total
        run.leaks = leaks
        run.unused = unused
        if let last = run.rounds.last {
            run.reached = max(run.reached, last.r)
        }
        if run.end == RunLogEnd.gameOver.rawValue, let last = run.rounds.last {
            run.short = max(0, last.quota - last.score)
        } else {
            run.short = 0
        }
    }

    private static func line(_ run: RunLogRun) -> String {
        var s: String = "#\(run.idx)"
        if run.tut {
            s += " tutorial"
        }
        s += " v\(run.app)(\(run.build)) seed=\(run.seed) end=\(run.end)"
        s += " reached=\(run.reached) score=\(run.total)"
        let isGameOver = run.end == RunLogEnd.gameOver.rawValue
        if isGameOver, let last = run.rounds.last {
            s += " short=\(run.short)/\(last.quota)"
        } else {
            s += " short=0"
        }
        s += " leaks=\(run.leaks) unusedTaps=\(run.unused)"
        if isGameOver {
            if let r = run.restart {
                s += " restart=" + String(format: "%.1f", r) + "s"
            } else {
                s += " restart=-"
            }
        }
        s += " pauses=\(run.pauses)"
        if run.retries > 0 {
            s += " retries=\(run.retries)"
        }
        var cardParts: [String] = []
        for c in run.cards {
            cardParts.append("r\(c.after):" + c.offered.joined(separator: "|") + ">" + (c.picked ?? "-"))
        }
        s += " cards=[" + cardParts.joined(separator: ", ") + "]"
        var roundParts: [String] = []
        for r in run.rounds {
            roundParts.append("\(r.r):\(r.score)/\(r.quota) L\(r.leaks) c\(r.combo)")
        }
        s += " rounds=[" + roundParts.joined(separator: ", ") + "]"
        return s
    }

    private func append(_ run: RunLogRun) {
        file.runs.append(run)
        if file.runs.count > RunLog.maxRuns {
            file.runs.removeFirst(file.runs.count - RunLog.maxRuns)
        }
        runCount = file.runs.count
    }

    private func ensureLoaded() {
        guard !loaded else { return }
        loaded = true
        if let url = RunLog.storeURL(),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(RunLogFile.self, from: data) {
            file = decoded
        }
        // A run saved on the way to the background whose app never came back.
        if var orphan = file.open {
            file.open = nil
            orphan.end = RunLogEnd.backgrounded.rawValue
            RunLog.finalize(&orphan)
            if !file.runs.contains(where: { $0.idx == orphan.idx }) {
                append(orphan)
            }
            if file.next <= orphan.idx {
                file.next = orphan.idx + 1
            }
            save()
        }
        runCount = file.runs.count
    }

    /// Encodes and writes on a serial background queue, so writes land in order.
    private func save() {
        guard let url = RunLog.storeURL() else { return }
        let snapshot: RunLogFile = file
        ioQueue.async {
            RunLog.write(snapshot, to: url)
        }
    }

    nonisolated private static func storeURL() -> URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return dir.appendingPathComponent("RunLog", isDirectory: true)
            .appendingPathComponent("runs.json", isDirectory: false)
    }

    nonisolated private static func write(_ file: RunLogFile, to url: URL) {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true,
                                                    attributes: nil)
            let data = try JSONEncoder().encode(file)
            try data.write(to: url, options: .atomic)
        } catch {
            // Logging failures are silent.
        }
    }
}
