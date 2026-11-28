import AVFoundation

/// Tiny deterministic noise source (LCG).
private struct EncoreNoise {
    var state: UInt32 = 12345

    /// Uniform-ish value in -1...1
    mutating func next() -> Float {
        state = state &* 1664525 &+ 1013904223
        let signed = Int32(bitPattern: state)
        return Float(signed) / 2147483648.0
    }
}

@MainActor
final class SoundEngine {
    static let shared = SoundEngine()

    /// Default false; persisted in UserDefaults key "muted".
    var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: "muted")
            if isMuted {
                for p in pluckPlayers { p.stop() }
                for p in effectPlayers { p.stop() }
            }
        }
    }

    private let sampleRate: Double = 44100
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat?
    private var pluckPlayers: [AVAudioPlayerNode] = []
    private var effectPlayers: [AVAudioPlayerNode] = []
    private var pluckIndex = 0
    private var effectIndex = 0
    private var graphBuilt = false
    private var buffersBuilt = false
    private var stoppedByCaller = false
    private var lastAttempt: Double = -10

    private var pluckBuffers: [AVAudioPCMBuffer] = []
    private var burstBuffer: AVAudioPCMBuffer?
    private var leakBuffer: AVAudioPCMBuffer?
    private var refuseBuffer: AVAudioPCMBuffer?
    private var roundClearBuffer: AVAudioPCMBuffer?
    private var gameOverBuffer: AVAudioPCMBuffer?
    private var cardPickBuffer: AVAudioPCMBuffer?

    private init() {
        isMuted = UserDefaults.standard.bool(forKey: "muted")
        format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
    }

    // MARK: - Lifecycle

    /// Configure the audio session and start the engine. Safe to call repeatedly.
    func start() {
        stoppedByCaller = false
        if engine.isRunning { return }
        lastAttempt = ProcessInfo.processInfo.systemUptime
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Keep going: the engine may still start.
        }
        buildBuffersIfNeeded()
        buildGraphIfNeeded()
        guard graphBuilt else { return }
        engine.mainMixerNode.outputVolume = 0.8
        engine.prepare()
        do {
            try engine.start()
        } catch {
            // Silent: later calls retry at most once per second.
        }
    }

    func stop() {
        stoppedByCaller = true
        for p in pluckPlayers { p.stop() }
        for p in effectPlayers { p.stop() }
        engine.stop()
    }

    // MARK: - Public sounds

    /// A plucked note. `degree` 0...14, `volume` 0...1, `pan` -1...1.
    func pluck(degree: Int, volume: Float, pan: Float) {
        guard ready() else { return }
        guard !pluckPlayers.isEmpty, !pluckBuffers.isEmpty else { return }
        let d = min(max(degree, 0), pluckBuffers.count - 1)
        let player = pluckPlayers[pluckIndex % pluckPlayers.count]
        pluckIndex = (pluckIndex + 1) % pluckPlayers.count
        play(pluckBuffers[d], on: player, volume: clampVolume(volume), pan: clampPan(pan))
    }

    /// Low burst for a blast. `size` 0...1 scales loudness.
    func burst(size: Float) {
        let s = min(max(size, 0), 1)
        playEffect(burstBuffer, volume: 0.35 + 0.65 * s)
    }

    func leak() {
        playEffect(leakBuffer, volume: 0.7)
    }

    func refuse() {
        playEffect(refuseBuffer, volume: 0.6)
    }

    func roundClear() {
        playEffect(roundClearBuffer, volume: 0.8)
    }

    func gameOver() {
        playEffect(gameOverBuffer, volume: 0.8)
    }

    func cardPick() {
        playEffect(cardPickBuffer, volume: 0.8)
    }

    // MARK: - Playback helpers

    private func clampVolume(_ v: Float) -> Float {
        return min(max(v, 0), 1)
    }

    private func clampPan(_ p: Float) -> Float {
        return min(max(p, -1), 1)
    }

    /// True when sound can be played now. Restarts the engine lazily, at most once per second.
    private func ready() -> Bool {
        if isMuted { return false }
        if !engine.isRunning {
            if stoppedByCaller { return false }
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastAttempt >= 1.0 {
                start()
            }
        }
        return engine.isRunning
    }

    private func playEffect(_ buffer: AVAudioPCMBuffer?, volume: Float) {
        guard ready() else { return }
        guard let buffer = buffer, !effectPlayers.isEmpty else { return }
        let player = effectPlayers[effectIndex % effectPlayers.count]
        effectIndex = (effectIndex + 1) % effectPlayers.count
        play(buffer, on: player, volume: clampVolume(volume), pan: 0)
    }

    private func play(_ buffer: AVAudioPCMBuffer, on player: AVAudioPlayerNode, volume: Float, pan: Float) {
        player.volume = volume
        player.pan = pan
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    // MARK: - Graph

    private func buildGraphIfNeeded() {
        if graphBuilt { return }
        guard let fmt = format else { return }
        for i in 0..<24 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: fmt)
            if i < 20 {
                pluckPlayers.append(node)
            } else {
                effectPlayers.append(node)
            }
        }
        graphBuilt = true
    }

    // MARK: - Synthesis

    private func buildBuffersIfNeeded() {
        if buffersBuilt { return }
        guard format != nil else { return }

        var plucks: [AVAudioPCMBuffer] = []
        for degree in 0..<15 {
            if let b = makeBuffer(renderPluck(degree: degree)) {
                plucks.append(b)
            }
        }
        pluckBuffers = plucks
        burstBuffer = makeBuffer(renderBurst())
        leakBuffer = makeBuffer(renderLeak())
        refuseBuffer = makeBuffer(renderRefuse())
        roundClearBuffer = makeBuffer(renderRoundClear())
        gameOverBuffer = makeBuffer(renderGameOver())
        cardPickBuffer = makeBuffer(renderCardPick())
        buffersBuilt = pluckBuffers.count == 15
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let fmt = format, !samples.isEmpty else { return nil }
        let count = samples.count
        guard let buffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(count)) else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(count)
        guard let channels = buffer.floatChannelData else { return nil }
        let out = channels[0]
        for i in 0..<count {
            out[i] = samples[i]
        }
        return buffer
    }

    /// Frequency of a scale degree: major pentatonic, 0 = C4.
    private func frequency(degree: Int) -> Double {
        let steps = [0, 2, 4, 7, 9]
        let d = max(degree, 0)
        let semis = steps[d % 5] + 12 * (d / 5)
        return 261.6256 * pow(2.0, Double(semis) / 12.0)
    }

    private func frameCount(seconds: Double) -> Int {
        return Int(seconds * sampleRate)
    }

    private func normalize(_ samples: inout [Float], peak: Float) {
        var maxAbs: Float = 0
        for s in samples {
            let a = abs(s)
            if a > maxAbs { maxAbs = a }
        }
        if maxAbs <= 0 { return }
        let gain = peak / maxAbs
        for i in 0..<samples.count {
            samples[i] *= gain
        }
    }

    private func fadeOut(_ samples: inout [Float], seconds: Double) {
        let n = min(frameCount(seconds: seconds), samples.count)
        if n <= 0 { return }
        let total = samples.count
        for k in 0..<n {
            let idx = total - n + k
            let g = Float(n - 1 - k) / Float(n)
            samples[idx] *= g
        }
    }

    /// Adds one plucked tone into `samples` starting at `start` seconds.
    private func addNote(into samples: inout [Float], frequency f: Double, start: Double,
                         duration: Double, amplitude: Float, decay: Double) {
        let first = frameCount(seconds: start)
        let length = frameCount(seconds: duration)
        if length <= 0 { return }
        let attack = 0.004
        let fadeLen = min(frameCount(seconds: 0.01), length)
        for i in 0..<length {
            let idx = first + i
            if idx >= samples.count { break }
            let t = Double(i) / sampleRate
            let att = t < attack ? t / attack : 1.0
            let env = att * exp(-t / decay)
            let w = 2.0 * Double.pi * f * t
            let tone = sin(w) + 0.35 * sin(2.0 * w) + 0.15 * sin(3.0 * w)
            var v = Float(tone * env) * amplitude
            let remaining = length - i
            if remaining < fadeLen {
                v *= Float(remaining) / Float(fadeLen)
            }
            samples[idx] += v
        }
    }

    private func renderPluck(degree: Int) -> [Float] {
        let n = frameCount(seconds: 0.45)
        var samples = [Float](repeating: 0, count: n)
        addNote(into: &samples, frequency: frequency(degree: degree), start: 0,
                duration: 0.45, amplitude: 1, decay: 0.1)
        normalize(&samples, peak: 0.28)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }

    private func renderBurst() -> [Float] {
        let n = frameCount(seconds: 0.25)
        var samples = [Float](repeating: 0, count: n)
        var noise = EncoreNoise()
        var phase = 0.0
        var lp: Float = 0
        for i in 0..<n {
            let t = Double(i) / sampleRate
            let progress = t / 0.25
            let freq = 110.0 + (50.0 - 110.0) * min(progress * 2.0, 1.0)
            phase += 2.0 * Double.pi * freq / sampleRate
            let env = exp(-t / 0.07)
            let att = t < 0.003 ? t / 0.003 : 1.0
            lp += 0.08 * (noise.next() - lp)
            let v = Float(sin(phase) * env * att) + lp * Float(env) * 0.5
            samples[i] = v
        }
        normalize(&samples, peak: 0.6)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }

    private func renderLeak() -> [Float] {
        let n = frameCount(seconds: 0.15)
        var samples = [Float](repeating: 0, count: n)
        var phase = 0.0
        for i in 0..<n {
            let t = Double(i) / sampleRate
            let progress = t / 0.15
            let freq = 320.0 - 190.0 * progress
            phase += 2.0 * Double.pi * freq / sampleRate
            let env = exp(-t / 0.05)
            let att = t < 0.003 ? t / 0.003 : 1.0
            samples[i] = Float(sin(phase) * env * att)
        }
        normalize(&samples, peak: 0.4)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }

    private func renderRefuse() -> [Float] {
        let n = frameCount(seconds: 0.04)
        var samples = [Float](repeating: 0, count: n)
        var noise = EncoreNoise()
        for i in 0..<n {
            let t = Double(i) / sampleRate
            let env = exp(-t / 0.008)
            let click = sin(2.0 * Double.pi * 1800.0 * t)
            let v = Float(click * env) * 0.6 + noise.next() * Float(env) * 0.4
            samples[i] = v
        }
        normalize(&samples, peak: 0.35)
        fadeOut(&samples, seconds: 0.005)
        return samples
    }

    private func renderRoundClear() -> [Float] {
        let n = frameCount(seconds: 0.5)
        var samples = [Float](repeating: 0, count: n)
        let degrees = [5, 7, 9]
        for (k, d) in degrees.enumerated() {
            addNote(into: &samples, frequency: frequency(degree: d), start: 0.08 * Double(k),
                    duration: 0.5 - 0.08 * Double(k), amplitude: 1, decay: 0.18)
        }
        normalize(&samples, peak: 0.4)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }

    private func renderGameOver() -> [Float] {
        let n = frameCount(seconds: 0.7)
        var samples = [Float](repeating: 0, count: n)
        let degrees = [9, 7, 4]
        for (k, d) in degrees.enumerated() {
            addNote(into: &samples, frequency: frequency(degree: d), start: 0.17 * Double(k),
                    duration: 0.7 - 0.17 * Double(k), amplitude: 1, decay: 0.2)
        }
        normalize(&samples, peak: 0.4)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }

    private func renderCardPick() -> [Float] {
        let n = frameCount(seconds: 0.25)
        var samples = [Float](repeating: 0, count: n)
        addNote(into: &samples, frequency: frequency(degree: 7), start: 0,
                duration: 0.25, amplitude: 1, decay: 0.1)
        addNote(into: &samples, frequency: frequency(degree: 12), start: 0.07,
                duration: 0.18, amplitude: 1, decay: 0.1)
        normalize(&samples, peak: 0.4)
        fadeOut(&samples, seconds: 0.01)
        return samples
    }
}
