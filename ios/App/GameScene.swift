import SpriteKit
import UIKit

/// A splitter child hopping out of its parent: a decaying x offset plus a small arc.
private struct EncoreSceneHop {
    var dx: CGFloat
    var frames: Int
}

/// Draws the field, steps the core on a fixed timestep and turns its events
/// into nodes, sound and haptics. The core owns every position and score.
@MainActor
final class GameScene: SKScene {
    weak var model: GameModel?

    private let stepInterval: TimeInterval = 1.0 / 60.0
    private let maxStepsPerFrame: Int = 5
    private let maxEchoPlucksPerTick: Int = 6
    private let maxLivePlucksPerBatch: Int = 8
    private let maxLabels: Int = 12
    private let maxBlastLabelsPerFrame: Int = 3
    private let maxBurstSoundsPerBatch: Int = 2
    private let comboShowFrames: Int = 50

    /// Hard cap on live effect sprites (labels are capped separately).
    private let maxFX: Int = 120
    /// Above this, optional effects (echo pops, chain sparks, ghosts) are skipped.
    private let softFX: Int = 90
    private let maxSparksPerFrame: Int = 40
    private let fieldWidth: CGFloat = 360
    /// Height of the band at the top the HUD and Dynamic Island partly cover.
    private let topShadeHeight: CGFloat = 120
    private let newGlowAlpha: CGFloat = 0.55
    private let oldGlowAlpha: CGFloat = 0.32
    private let goldGlowAlpha: CGFloat = 0.8

    private var lastTime: TimeInterval = 0
    private var accumulator: TimeInterval = 0
    private var echoPlucks: Int = 0
    private var livePlucks: Int = 0
    private var blastLabels: Int = 0
    private var burstSounds: Int = 0
    private var comboFrames: Int = 0
    private var sparksThisFrame: Int = 0
    private var shownRound: Int = 0
    private var clearFlashed: Bool = false
    private var floorMet: Bool = false
    private var comboGlowLevel: CGFloat = 0
    private var shake: FXShake = FXShake()
    /// Frames each echo's HUD dot stays lit after it pops something (index = echo round - 1).
    private var echoBlinkFrames: [Int] = Array(repeating: 0, count: 64)
    private var hops: [Int: EncoreSceneHop] = [:]
    private let hopFrames: Int = 12
    /// x of the most recent pop, where splitter children hop out from.
    private var lastPopX: CGFloat = 0

    private let tex: FXTextures
    private let act: FXActions

    /// Everything that shakes: floor, effects and orbs. The backdrop stays put.
    private let world: SKNode
    private let orbLayer: SKNode
    /// Effects drawn under the orbs (glows, rings, ghosts, flashes).
    private let fxLow: SKNode
    /// Effects drawn over the orbs (sparks, live tap rings, labels).
    private let fxHigh: SKNode
    private var orbNodes: [Int: SKSpriteNode] = [:]
    private var labels: [SKLabelNode] = []
    private var fxNodes: [SKNode] = []

    private let backdrop: SKSpriteNode
    private let comboGlow: SKSpriteNode
    private let starLayer: SKNode
    private var stars: [SKSpriteNode] = []
    private var starSpeeds: [CGFloat] = []
    private let vignette: SKSpriteNode
    private let topShade: SKSpriteNode
    private let arrivalGlow: SKSpriteNode
    private let floorBand: SKSpriteNode
    private let floorLine: SKSpriteNode
    private let leakFlash: SKSpriteNode
    private let fieldFlash: SKSpriteNode

    init(fieldHeight: Double) {
        let t = FXTextures()
        tex = t
        act = FXActions(newLayerGlowAlpha: 0.55)

        world = SKNode()
        orbLayer = SKNode()
        fxLow = SKNode()
        fxHigh = SKNode()
        starLayer = SKNode()

        backdrop = SKSpriteNode(texture: t.backdrop)
        comboGlow = SKSpriteNode(texture: t.glow)
        vignette = SKSpriteNode(texture: t.vignette)
        topShade = SKSpriteNode(texture: t.fadeDown)
        arrivalGlow = SKSpriteNode(texture: t.glow)
        floorBand = SKSpriteNode(texture: t.fadeUp)
        floorLine = SKSpriteNode(color: Palette.floorUI, size: CGSize(width: 384, height: 1.5))
        leakFlash = SKSpriteNode(texture: t.fadeUp)
        fieldFlash = SKSpriteNode(color: SKColor.white, size: CGSize(width: 360, height: CGFloat(fieldHeight)))

        super.init(size: CGSize(width: 360, height: CGFloat(fieldHeight)))

        anchorPoint = CGPoint(x: 0, y: 0)
        scaleMode = .aspectFit
        backgroundColor = Palette.backgroundUI
        isUserInteractionEnabled = true

        // Backdrop (does not shake).
        backdrop.zPosition = -100
        addChild(backdrop)

        comboGlow.color = Palette.comboGlowUI
        comboGlow.colorBlendFactor = 1
        comboGlow.blendMode = .add
        comboGlow.alpha = 0
        comboGlow.zPosition = -95
        addChild(comboGlow)

        starLayer.zPosition = -90
        addChild(starLayer)
        makeStars()

        // The vignette darkens only the backdrop, never the orbs.
        vignette.zPosition = -85
        addChild(vignette)

        // World (shakes).
        addChild(world)

        floorBand.anchorPoint = CGPoint(x: 0.5, y: 0)
        floorBand.color = Palette.floorUI
        floorBand.colorBlendFactor = 1
        floorBand.blendMode = .add
        floorBand.alpha = 0.6
        floorBand.zPosition = 1
        world.addChild(floorBand)
        floorBand.run(act.floorBreath, withKey: "breath")

        floorLine.anchorPoint = CGPoint(x: 0.5, y: 0)
        floorLine.alpha = 0.85
        floorLine.blendMode = .add
        floorLine.zPosition = 2
        world.addChild(floorLine)

        leakFlash.anchorPoint = CGPoint(x: 0.5, y: 0)
        leakFlash.color = Palette.dangerUI
        leakFlash.colorBlendFactor = 1
        leakFlash.blendMode = .add
        leakFlash.alpha = 0
        leakFlash.zPosition = 3
        world.addChild(leakFlash)

        fxLow.zPosition = 5
        world.addChild(fxLow)
        orbLayer.zPosition = 10          // orb glows at 9, discs at 10, highlights at 11
        world.addChild(orbLayer)
        fxHigh.zPosition = 20            // sparks and tap rings at 20, labels at 40
        world.addChild(fxHigh)

        // Overlays (do not shake). Orbs entering at the top read as arriving
        // out of the dark rather than hidden under the HUD.
        topShade.anchorPoint = CGPoint(x: 0.5, y: 1)
        topShade.alpha = 0.7
        topShade.zPosition = 30
        addChild(topShade)

        arrivalGlow.colorBlendFactor = 1
        arrivalGlow.blendMode = .add
        arrivalGlow.alpha = 0
        arrivalGlow.zPosition = 31
        addChild(arrivalGlow)

        fieldFlash.blendMode = .add
        fieldFlash.alpha = 0
        fieldFlash.zPosition = 50
        addChild(fieldFlash)

        layoutField()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func didMove(to view: SKView) {
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = true
    }

    // MARK: Run control (called by the model)

    func prepareForRun(fieldHeight: Double) {
        size = CGSize(width: 360, height: CGFloat(fieldHeight))
        layoutField()
        clearField()
    }

    /// Orb ids are unique only within a round, so the model calls this at every round change.
    func clearOrbs() {
        orbLayer.removeAllChildren()
        orbNodes.removeAll()
        hops.removeAll()
    }

    /// Resume without catch-up: the next frame starts timing afresh.
    func resetClock() {
        accumulator = 0
        lastTime = 0
    }

    func clearField() {
        clearOrbs()
        fxLow.removeAllChildren()
        fxHigh.removeAllChildren()
        fxNodes.removeAll()
        labels.removeAll()
        leakFlash.removeAllActions()
        leakFlash.alpha = 0
        fieldFlash.removeAllActions()
        fieldFlash.alpha = 0
        arrivalGlow.removeAllActions()
        arrivalGlow.alpha = 0
        shake.reset()
        world.position = CGPoint.zero
        shownRound = 0
        clearFlashed = false
        setFloor(met: false, animated: false)
        comboGlowLevel = 0
        comboGlow.alpha = 0
        accumulator = 0
        lastTime = 0
        comboFrames = 0
        for i in 0..<echoBlinkFrames.count {
            echoBlinkFrames[i] = 0
        }
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let previous = lastTime
        lastTime = currentTime

        var frameDt: CGFloat = previous > 0 ? CGFloat(currentTime - previous) : 0
        if frameDt < 0 { frameDt = 0 }
        if frameDt > 0.1 { frameDt = 0.1 }
        driftStars(frameDt)
        world.position = shake.nextOffset()

        guard let model = model else { return }

        blastLabels = 0
        sparksThisFrame = 0
        if comboFrames > 0 { comboFrames -= 1 }

        if model.canStep {
            var dt: TimeInterval = previous > 0 ? currentTime - previous : 0
            if dt < 0 { dt = 0 }
            if dt > 0.25 { dt = 0.25 }
            accumulator += dt
            var steps = 0
            while accumulator >= stepInterval && steps < maxStepsPerFrame {
                accumulator -= stepInterval
                steps += 1
                echoPlucks = 0
                livePlucks = 0
                burstSounds = 0
                let events = model.core.step()
                handle(events, newest: model.core.round)
                if model.core.phase != .playing { break }
                if let layer = model.tutorialOrbLayer {
                    checkTutorialOrb(model, layer: layer)
                }
                // A tutorial coach mark froze play mid-batch.
                if !model.canStep { break }
            }
            // Too far behind (or the round ended): drop the remainder.
            if accumulator >= stepInterval { accumulator = 0 }
        } else {
            accumulator = 0
        }

        syncOrbs(model)
        updateAmbience(model)
        var blink: UInt64 = 0
        let echoes = min(echoBlinkFrames.count, model.core.echoCount)
        if echoes > 0 {
            for i in 0..<echoes where echoBlinkFrames[i] > 0 {
                echoBlinkFrames[i] -= 1
                blink |= (UInt64(1) << UInt64(i))
            }
        }
        model.refreshHUD(shownCombo: comboFrames > 0 ? model.core.combo : 0, echoBlink: blink)

        if model.core.phase != .playing {
            model.coreLeftPlaying()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let model = model else { return }
        if model.canStep {
            livePlucks = 0
            burstSounds = 0
            for touch in touches {
                let p = touch.location(in: self)
                let events = model.core.liveTap(x: Double(p.x), y: Double(p.y))
                handle(events, newest: model.core.round)
            }
            if model.core.tapsLeft == 2 && model.core.tapBudget > 2 {
                model.raiseHint(.tapsLow)
            }
            return
        }
        // Tutorial freeze: only the highlighted orb takes a tap; other taps are ignored and free.
        guard model.tutorialHold, !model.paused, model.screen == .playing,
              let targetId = model.tutorialTapOrbId else { return }
        guard let orb = model.core.orbs.first(where: { (o: Orb) -> Bool in o.id == targetId }) else {
            model.tutorialTargetTapped()
            return
        }
        let reach: Double = orb.radius + Tuning.liveReach + 12
        for touch in touches {
            let p = touch.location(in: self)
            let dx: Double = Double(p.x) - orb.x
            let dy: Double = Double(p.y) - orb.y
            if dx * dx + dy * dy <= reach * reach {
                if model.core.tapsLeft > 0 {
                    livePlucks = 0
                    burstSounds = 0
                    let events = model.core.liveTap(x: orb.x, y: orb.y)
                    handle(events, newest: model.core.round)
                }
                model.tutorialTargetTapped()
                return
            }
        }
    }

    // MARK: Tutorial helpers

    /// A scene point and radius in the SKView's coordinates, or nil when the scene has no view yet.
    private func viewSpot(_ p: CGPoint, radius: CGFloat) -> (CGPoint?, CGFloat) {
        guard view != nil else { return (nil, radius) }
        let c = convertPoint(toView: p)
        let e = convertPoint(toView: CGPoint(x: p.x + radius, y: p.y))
        return (c, max(18, abs(e.x - c.x)))
    }

    /// Freezes on the first orb of `layer` that is around mid-screen.
    private func checkTutorialOrb(_ model: GameModel, layer: Int) {
        let h = model.core.fieldHeight
        for orb in model.core.orbs where orb.layer == layer && !orb.isChild {
            if orb.y <= h * 0.55 && orb.y >= h * 0.22 {
                let spot = viewSpot(CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y)), radius: CGFloat(orb.radius) + 10)
                model.tutorialOrbReached(orbId: orb.id, viewPoint: spot.0, viewRadius: spot.1)
                return
            }
        }
    }

    /// Whether `event` is the first visible sign of the card picked in the tutorial.
    private func calloutMatches(_ kind: CardKind, _ event: GameEvent) -> Bool {
        switch event {
        case .orbSpawned(let orb):
            return (kind == .splitter && orb.isChild) || (kind == .golden && orb.isGolden)
        case .tap(x: _, y: _, source: _, hit: _):
            return false
        case .tapRefused(x: _, y: _):
            return false
        case .orbPopped(orb: let orb, source: let source, points: _, combo: let combo, byBlast: let byBlast):
            switch kind {
            case .wideEchoes:
                // A safety-net catch is the only pop that happens at the floor.
                return orb.y <= 0 && !byBlast
            case .liveGain:
                return source == TapSource.live
            case .echoGain:
                return source != TapSource.live
            case .longCombo:
                return combo >= 2
            default:
                return false
            }
        case .blast(x: _, y: _, radius: _, source: _):
            return kind == .blast || kind == .aftershock
        case .orbLeaked(orb: _, penalty: _):
            return false
        }
    }

    /// "That was you, in round N." in the echo's colour, right at its first pop.
    private func showEchoNote(at point: CGPoint, round: Int) {
        let text = "That was you, in round \(round)."
        let color = Palette.echoUIColor(round: round)
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = 17
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        let shadow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        shadow.text = text
        shadow.fontSize = 17
        shadow.fontColor = SKColor(white: 0, alpha: 0.75)
        shadow.verticalAlignmentMode = .center
        shadow.horizontalAlignmentMode = .center
        shadow.position = CGPoint(x: 1.2, y: -1.8)
        shadow.zPosition = -0.5
        label.addChild(shadow)
        let x = min(250, max(110, point.x))
        let y = min(size.height - 150, max(60, point.y + 36))
        label.position = CGPoint(x: x, y: y)
        label.zPosition = 40
        label.alpha = 0
        fxHigh.addChild(label)
        label.run(SKAction.sequence([SKAction.fadeIn(withDuration: 0.15),
                                     SKAction.wait(forDuration: 1.9),
                                     SKAction.fadeOut(withDuration: 0.4),
                                     SKAction.removeFromParent()]))
    }

    // MARK: Field layout and ambience

    private func layoutField() {
        let w = fieldWidth
        let h = size.height
        let cx = w / 2

        backdrop.size = CGSize(width: w + 32, height: h + 32)
        backdrop.position = CGPoint(x: cx, y: h / 2)

        comboGlow.size = CGSize(width: w * 1.7, height: h * 0.9)
        comboGlow.position = CGPoint(x: cx, y: 0)

        vignette.size = CGSize(width: w, height: h)
        vignette.position = CGPoint(x: cx, y: h / 2)

        topShade.size = CGSize(width: w + 32, height: topShadeHeight)
        topShade.position = CGPoint(x: cx, y: h)

        arrivalGlow.size = CGSize(width: w * 1.4, height: 170)
        arrivalGlow.position = CGPoint(x: cx, y: h)

        floorBand.size = CGSize(width: w + 32, height: 34)
        floorBand.position = CGPoint(x: cx, y: 0)
        floorLine.size = CGSize(width: w + 32, height: 1.5)
        floorLine.position = CGPoint(x: cx, y: 0)
        leakFlash.size = CGSize(width: w + 32, height: 70)
        leakFlash.position = CGPoint(x: cx, y: 0)

        fieldFlash.size = CGSize(width: w + 32, height: h + 32)
        fieldFlash.position = CGPoint(x: cx, y: h / 2)

        for star in stars where star.position.y > h + 4 {
            star.position.y = CGFloat.random(in: 0...h)
        }
    }

    /// Two sparse layers of dim dots drifting down at different speeds.
    private func makeStars() {
        let h = size.height
        for i in 0..<40 {
            let near = i >= 26
            let star = SKSpriteNode(texture: tex.dot)
            let d: CGFloat = near ? CGFloat.random(in: 2.6...3.6) : CGFloat.random(in: 1.6...2.4)
            star.size = CGSize(width: d, height: d)
            star.color = Palette.starUI
            star.colorBlendFactor = 1
            star.blendMode = .add
            star.alpha = near ? CGFloat.random(in: 0.3...0.55) : CGFloat.random(in: 0.18...0.36)
            star.position = CGPoint(x: CGFloat.random(in: 0...fieldWidth), y: CGFloat.random(in: 0...h))
            starLayer.addChild(star)
            stars.append(star)
            starSpeeds.append(near ? CGFloat.random(in: 11...16) : CGFloat.random(in: 4...7))
        }
    }

    private func driftStars(_ dt: CGFloat) {
        guard dt > 0 else { return }
        let h = size.height
        for i in 0..<stars.count {
            let star = stars[i]
            var y = star.position.y - starSpeeds[i] * dt
            if y < -4 {
                y += h + 8
                star.position.x = CGFloat.random(in: 0...fieldWidth)
            }
            star.position.y = y
        }
    }

    private func updateAmbience(_ model: GameModel) {
        let core = model.core
        let onField = model.screen == .playing

        // Round start: the new layer's colour washes in from the top.
        if onField && core.phase == .playing && core.round != shownRound {
            shownRound = core.round
            clearFlashed = false
            let c = Palette.layerUIColor(core.round, newest: core.round)
            arrivalGlow.removeAllActions()
            arrivalGlow.color = c
            arrivalGlow.alpha = 0.6
            arrivalGlow.run(act.arrivalFade)
            flashField(color: c, alpha: 0.1)
        }

        // Round cleared: one bright flash.
        var cleared = false
        switch core.phase {
        case .roundCleared(offersCard: _):
            cleared = true
        default:
            cleared = false
        }
        if onField && cleared && !clearFlashed {
            clearFlashed = true
            let c = Palette.mixUI(Palette.layerUIColor(core.round, newest: core.round), SKColor.white, 0.55)
            flashField(color: c, alpha: 0.3)
        }

        // Floor turns calm once the quota is met.
        let met = onField && core.roundScore >= core.quota
        if met != floorMet {
            setFloor(met: met, animated: true)
        }

        // Background glow follows the combo.
        let combo = model.canStep ? core.combo : 0
        var target: CGFloat = 0
        if combo >= 2 {
            target = min(0.4, 0.05 + 0.035 * CGFloat(min(combo, 10)))
        }
        comboGlowLevel += (target - comboGlowLevel) * 0.08
        if comboGlowLevel < 0.003 { comboGlowLevel = 0 }
        comboGlow.alpha = comboGlowLevel
    }

    private func flashField(color: SKColor, alpha: CGFloat) {
        fieldFlash.removeAllActions()
        fieldFlash.color = color
        fieldFlash.alpha = alpha
        fieldFlash.run(act.fieldFlashFade)
    }

    private func setFloor(met: Bool, animated: Bool) {
        floorMet = met
        let c = met ? Palette.floorMetUI : Palette.floorUI
        floorBand.removeAction(forKey: "tint")
        floorLine.color = c
        if animated {
            floorBand.run(SKAction.colorize(with: c, colorBlendFactor: 1, duration: 0.5), withKey: "tint")
            if met {
                addFX(tex.glow, to: fxLow, at: CGPoint(x: fieldWidth / 2, y: 3),
                      size: CGSize(width: 60, height: 16), color: c, alpha: 0.9, scale: 1,
                      additive: true, action: act.floorCheer, essential: true)
            }
        } else {
            floorBand.color = c
        }
    }

    // MARK: Orbs

    private func syncOrbs(_ model: GameModel) {
        let orbs = model.core.orbs
        let newest = model.core.round
        let emphasize = model.emphasizeNewLayer
        let hopping = !hops.isEmpty
        var seen = Set<Int>()
        seen.reserveCapacity(orbs.count)
        for orb in orbs {
            seen.insert(orb.id)
            let node: SKSpriteNode
            if let existing = orbNodes[orb.id] {
                node = existing
            } else {
                node = makeOrbNode(orb, newest: newest, emphasize: emphasize)
                orbNodes[orb.id] = node
                orbLayer.addChild(node)
            }
            var pos = CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y))
            if hopping, var hop = hops[orb.id] {
                // Splitter children burst out of the parent's centre with a short hop.
                let t = 1.0 - Double(hop.frames) / Double(hopFrames)
                let ease = 1.0 - (1.0 - t) * (1.0 - t)
                pos.x += hop.dx * CGFloat(1.0 - ease)
                pos.y += CGFloat(14.0 * sin(t * Double.pi))
                hop.frames -= 1
                if hop.frames <= 0 {
                    hops.removeValue(forKey: orb.id)
                } else {
                    hops[orb.id] = hop
                }
            }
            node.position = pos
        }
        if hopping && hops.count > 64 {
            hops.removeAll()
        }
        if orbNodes.count > seen.count {
            var gone: [Int] = []
            for (id, _) in orbNodes where !seen.contains(id) {
                gone.append(id)
            }
            for id in gone {
                if let node = orbNodes.removeValue(forKey: id) {
                    node.removeFromParent()
                }
            }
        }
    }

    private func orbColor(_ orb: Orb, newest: Int) -> SKColor {
        return orb.isGolden ? Palette.goldUI : Palette.layerUIColor(orb.layer, newest: newest)
    }

    /// Three sprites per orb: additive glow (with a faint upward tail) under a
    /// shaded disc, with a small specular highlight on top.
    private func makeOrbNode(_ orb: Orb, newest: Int, emphasize: Bool) -> SKSpriteNode {
        let d = CGFloat(orb.radius * 2)
        let color = orbColor(orb, newest: newest)
        let isNewest = orb.layer >= newest

        let node = SKSpriteNode(texture: tex.disc)
        node.size = CGSize(width: d, height: d)
        node.color = color
        node.colorBlendFactor = 1

        let glow = SKSpriteNode(texture: tex.orbGlow)
        let gw: CGFloat = d * (orb.isGolden ? 2.6 : 2.2)
        glow.anchorPoint = tex.orbGlowAnchor
        glow.size = CGSize(width: gw, height: gw * tex.orbGlowAspect)
        glow.color = orb.isGolden ? Palette.goldGlowUI : color
        glow.colorBlendFactor = 1
        glow.blendMode = .add
        glow.zPosition = -1
        node.addChild(glow)

        let shine = SKSpriteNode(texture: tex.highlight)
        shine.size = CGSize(width: d * 0.46, height: d * 0.3)
        shine.position = CGPoint(x: -d * 0.16, y: d * 0.22)
        shine.zRotation = 0.7
        shine.alpha = orb.isChild ? 0.45 : 0.6
        shine.zPosition = 1
        node.addChild(shine)

        if orb.isGolden {
            glow.alpha = goldGlowAlpha
            glow.run(act.goldShimmer)
            shine.run(act.goldTwinkle)
        } else if isNewest && !orb.isChild {
            // The newest layer arrives brighter and settles.
            glow.alpha = 1.0
            glow.run(act.newLayerGlowSettle)
        } else {
            glow.alpha = isNewest ? newGlowAlpha : oldGlowAlpha
        }
        if orb.isChild {
            node.alpha = 0.92
        }
        if emphasize && isNewest && !orb.isChild && orb.layer > 1 {
            // "New orbs are the bright ones": a halo that pulses a few times, then goes.
            let halo = SKSpriteNode(texture: tex.thinRing)
            halo.size = CGSize(width: d * 1.5, height: d * 1.5)
            halo.color = Palette.mixUI(color, SKColor.white, 0.4)
            halo.colorBlendFactor = 1
            halo.alpha = 0.9
            halo.zPosition = 2
            node.addChild(halo)
            halo.run(act.newOrbHalo)
        }

        node.setScale(0.6)
        node.run(act.spawnPop)
        return node
    }

    // MARK: Events

    private func handle(_ events: [GameEvent], newest: Int) {
        guard !events.isEmpty, let model = model else { return }
        var liveChainPops = 0
        var echoChainPops = 0
        let liveGainLevel = model.core.level(of: .liveGain)
        let echoGainLevel = model.core.level(of: .echoGain)
        let reachScale = CGFloat(model.core.echoReach / Tuning.echoReach)   // always 1 now (no card widens echoes)
        var calloutKind: CardKind? = model.tutorialCalloutKind
        for event in events {
            if let kind = calloutKind, calloutMatches(kind, event) {
                calloutKind = nil
                model.tutorialCalloutFired()
            }
            switch event {
            case .orbSpawned(let orb):
                // Nodes are created by syncOrbs; splitter children hop out of the parent.
                if orb.isChild {
                    hops[orb.id] = EncoreSceneHop(dx: lastPopX - CGFloat(orb.x), frames: hopFrames)
                }

            case .tap(x: let x, y: let y, source: let source, hit: let hit):
                showTap(at: CGPoint(x: CGFloat(x), y: CGFloat(y)), source: source, hit: hit,
                        liveGold: liveGainLevel > 0, reachScale: reachScale, echoBright: echoGainLevel > 0)

            case .tapRefused(x: let x, y: let y):
                showRefused(at: CGPoint(x: CGFloat(x), y: CGFloat(y)))
                SoundEngine.shared.refuse()
                Haptics.shared.refuse()

            case .orbPopped(orb: let orb, source: let source, points: let points, combo: let combo, byBlast: let byBlast):
                lastPopX = CGFloat(orb.x)
                var gainTag = ""
                switch source {
                case .live:
                    gainTag = liveGainLevel > 0 ? "\(Tuning.liveGain(level: liveGainLevel))" : ""
                    if newest == 1 {
                        model.raiseHint(.fillBar)
                    }
                case .echo(round: let r):
                    gainTag = echoGainLevel > 0 ? Tuning.echoGainText(level: echoGainLevel) : ""
                    if r >= 1 && r <= echoBlinkFrames.count {
                        echoBlinkFrames[r - 1] = 10
                    }
                    let spot = CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y))
                    if model.tutorialWantsEchoPop {
                        let v = viewSpot(spot, radius: CGFloat(orb.radius) + 14)
                        model.tutorialEchoPopped(viewPoint: v.0, viewRadius: v.1, echoRound: r)
                    } else if model.consumeHint(.echoPop) {
                        showEchoNote(at: spot, round: r)
                    }
                }
                showPop(orb, newest: newest, points: points, combo: combo, source: source, byBlast: byBlast, gainTag: gainTag)
                if combo >= 3 {
                    comboFrames = comboShowFrames
                    comboGlowLevel = min(0.5, comboGlowLevel + 0.025)
                }
                let pan = Float(orb.x / 180 - 1)
                switch source {
                case .live:
                    if byBlast { liveChainPops += 1 }
                    if livePlucks < maxLivePlucksPerBatch {
                        livePlucks += 1
                        SoundEngine.shared.pluck(degree: orb.note, volume: 0.9, pan: pan)
                    }
                    if !byBlast {
                        Haptics.shared.pop(combo: combo)
                    }
                case .echo(round: _):
                    if byBlast { echoChainPops += 1 }
                    if echoPlucks < maxEchoPlucksPerTick {
                        echoPlucks += 1
                        SoundEngine.shared.pluck(degree: orb.note, volume: 0.45, pan: pan)
                    }
                }

            case .blast(x: let x, y: let y, radius: let radius, source: let source):
                showBlast(at: CGPoint(x: CGFloat(x), y: CGFloat(y)), radius: CGFloat(radius), source: source)
                // A chain (or many echo blasts) can emit dozens of blasts in one tick:
                // cap the sound per batch, and buzz only for the player's own blasts.
                if burstSounds < maxBurstSoundsPerBatch {
                    burstSounds += 1
                    SoundEngine.shared.burst(size: Float(min(1.0, radius / 120.0)))
                }
                if source == .live {
                    Haptics.shared.burst()
                }

            case .orbLeaked(orb: let orb, penalty: _):
                showLeak(orb)
                SoundEngine.shared.leak()
                Haptics.shared.leak()
                model.raiseHint(.leak)
            }
        }
        // Screen shake: the player's own blasts (see showBlast) and big chains only.
        if liveChainPops >= 3 {
            shake.add(min(6, 2.0 + 0.4 * CGFloat(liveChainPops)))
        }
        if echoChainPops >= 6 {
            shake.add(min(3, 1.0 + 0.2 * CGFloat(echoChainPops)))
        }
    }

    // MARK: Effects

    /// Makes room for one effect node. Optional effects are refused once the
    /// field is busy; essential ones evict the oldest effect at the hard cap.
    private func reserveFX(essential: Bool) -> Bool {
        if fxNodes.count >= softFX {
            fxNodes.removeAll { $0.parent == nil }
        }
        if !essential && fxNodes.count >= softFX { return false }
        if fxNodes.count >= maxFX {
            let oldest = fxNodes.removeFirst()
            oldest.removeAllActions()
            oldest.removeFromParent()
        }
        return true
    }

    @discardableResult
    private func addFX(_ texture: SKTexture, to layer: SKNode, at point: CGPoint, size: CGSize,
                       color: SKColor, alpha: CGFloat, scale: CGFloat, additive: Bool,
                       action: SKAction, essential: Bool) -> SKSpriteNode? {
        guard reserveFX(essential: essential) else { return nil }
        let node = SKSpriteNode(texture: texture)
        node.size = size
        node.color = color
        node.colorBlendFactor = 1
        node.alpha = alpha
        node.blendMode = additive ? .add : .alpha
        node.setScale(scale)
        node.position = point
        layer.addChild(node)
        fxNodes.append(node)
        node.run(action)
        return node
    }

    private func sparks(at point: CGPoint, color: SKColor, count: Int, distanceClass: Int,
                        alpha: CGFloat, essential: Bool) {
        let directions = act.sparkDirections
        let step = max(1, directions / max(1, count))
        let start = Int.random(in: 0..<directions)
        let row = act.sparkMoves[min(max(0, distanceClass), act.sparkMoves.count - 1)]
        for i in 0..<count {
            if sparksThisFrame >= maxSparksPerFrame { return }
            if !reserveFX(essential: essential) { return }
            sparksThisFrame += 1
            let index = (start + i * step) % directions
            let node = SKSpriteNode(texture: tex.spark)
            node.size = CGSize(width: 14, height: 4)
            node.color = color
            node.colorBlendFactor = 1
            node.blendMode = .add
            node.alpha = alpha
            node.zRotation = act.sparkAngles[index]
            node.position = point
            fxHigh.addChild(node)
            fxNodes.append(node)
            node.run(row[index])
        }
    }

    private func sourceColor(_ source: TapSource) -> SKColor {
        switch source {
        case .live:
            return Palette.liveTapUI
        case .echo(round: let r):
            return Palette.echoUIColor(round: r)
        }
    }

    /// `liveGold`: Live Gain owned, your ring turns gold. `reachScale`: echo reach over the
    /// base reach (1 now that no card widens echoes). `echoBright`: Echo Gain owned.
    private func showTap(at point: CGPoint, source: TapSource, hit: Bool,
                         liveGold: Bool, reachScale: CGFloat, echoBright: Bool) {
        switch source {
        case .live:
            // Crisp white ring with a short ripple (gold with Live Gain).
            let c = liveGold ? Palette.goldUI : Palette.liveTapUI
            addFX(tex.thinRing, to: fxHigh, at: point, size: CGSize(width: 46, height: 46),
                  color: c, alpha: 1.0, scale: 0.4, additive: false,
                  action: act.liveTapRing, essential: true)
            addFX(tex.thinRing, to: fxHigh, at: point, size: CGSize(width: 46, height: 46),
                  color: c, alpha: 0.4, scale: 0.6, additive: false,
                  action: act.liveTapRipple, essential: false)
        case .echo(round: let r):
            // A ghost touch: soft disc and ring in the echo's colour, under the orbs.
            let c = Palette.echoUIColor(round: r)
            let k = max(1, reachScale)
            let boost: CGFloat = echoBright ? 1.5 : 1.0
            addFX(tex.glow, to: fxLow, at: point, size: CGSize(width: 52 * k, height: 52 * k),
                  color: c, alpha: min(0.85, (hit ? 0.38 : 0.14) * boost), scale: 0.5, additive: true,
                  action: act.ghostBloom, essential: false)
            addFX(tex.ring, to: fxLow, at: point, size: CGSize(width: 40 * k, height: 40 * k),
                  color: c, alpha: min(0.95, (hit ? 0.6 : 0.24) * boost), scale: 0.55, additive: false,
                  action: act.ghostRing, essential: false)
        }
    }

    private func showRefused(at point: CGPoint) {
        addFX(tex.cross, to: fxHigh, at: point, size: CGSize(width: 24, height: 24),
              color: Palette.refusedUI, alpha: 1.0, scale: 1.0, additive: false,
              action: act.refuse, essential: true)
    }

    /// `gainTag`: the Live Gain / Echo Gain multiplier to tag the "+N" with ("3", "1.5"), "" for none.
    private func showPop(_ orb: Orb, newest: Int, points: Int, combo: Int, source: TapSource, byBlast: Bool, gainTag: String) {
        // Drop the orb's node now so the pop reads instantly.
        if let node = orbNodes.removeValue(forKey: orb.id) {
            node.removeFromParent()
        }
        let point = CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y))
        let d = CGFloat(orb.radius * 2)
        let isLive = source == .live
        var color = orbColor(orb, newest: newest)
        if byBlast {
            color = Palette.mixUI(color, Palette.chainTintUI, 0.35)
        }
        let k: CGFloat = CGFloat(min(max(combo, 1), 10)) / 10

        if isLive {
            let flashColor = Palette.mixUI(color, SKColor.white, 0.5)
            addFX(tex.glow, to: fxLow, at: point, size: CGSize(width: d * 1.6, height: d * 1.6),
                  color: flashColor, alpha: 0.5 + 0.4 * k, scale: 0.6, additive: true,
                  action: act.popFlash, essential: !byBlast)
            addFX(tex.ring, to: fxLow, at: point, size: CGSize(width: d, height: d),
                  color: color, alpha: 1.0, scale: 1.0, additive: false,
                  action: combo >= 5 ? act.popRingBig : act.popRing, essential: !byBlast)
            let count = byBlast ? 4 : (combo >= 5 ? 8 : 6)
            sparks(at: point, color: color, count: count, distanceClass: combo >= 5 ? 2 : 1,
                   alpha: 1.0, essential: !byBlast)
        } else {
            addFX(tex.glow, to: fxLow, at: point, size: CGSize(width: d * 1.4, height: d * 1.4),
                  color: color, alpha: 0.24, scale: 0.6, additive: true,
                  action: act.popFlash, essential: false)
            addFX(tex.ring, to: fxLow, at: point, size: CGSize(width: d, height: d),
                  color: color, alpha: 0.45, scale: 1.0, additive: false,
                  action: act.popRingEcho, essential: false)
            sparks(at: point, color: color, count: 3, distanceClass: 0, alpha: 0.6, essential: false)
        }

        guard points > 0 else { return }
        labels.removeAll { $0.parent == nil }
        if labels.count >= maxLabels { return }
        if byBlast {
            if blastLabels >= maxBlastLabelsPerFrame { return }
            blastLabels += 1
        }
        let text = "+\(points)"
        let baseSize: CGFloat = isLive ? 20 + 1.3 * CGFloat(min(max(combo, 1), 10) - 1) : 15
        let fontSize: CGFloat = !gainTag.isEmpty ? baseSize + (isLive ? 5 : 2) : baseSize
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = text
        label.fontSize = fontSize
        if isLive {
            label.fontColor = combo >= 5 ? Palette.goldUI : SKColor.white
        } else {
            label.fontColor = color
        }
        label.alpha = isLive ? 1.0 : 0.8
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center

        let shadow = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        shadow.text = text
        shadow.fontSize = fontSize
        shadow.fontColor = SKColor(white: 0, alpha: 0.55)
        shadow.verticalAlignmentMode = .center
        shadow.horizontalAlignmentMode = .center
        shadow.position = CGPoint(x: 1.2, y: -1.8)
        shadow.zPosition = -0.5
        label.addChild(shadow)

        if !gainTag.isEmpty {
            // Small "×3" tag to the right of the number, so the gain card is visible.
            let tag = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            tag.text = "×\(gainTag)"
            tag.fontSize = max(11, fontSize * 0.55)
            tag.fontColor = isLive ? Palette.goldUI : color
            tag.verticalAlignmentMode = .center
            tag.horizontalAlignmentMode = .left
            tag.position = CGPoint(x: CGFloat(text.count) * fontSize * 0.31 + 2, y: fontSize * 0.32)
            tag.zPosition = 0.5
            label.addChild(tag)
        }

        let lx = min(340, max(20, CGFloat(orb.x)))
        label.position = CGPoint(x: lx, y: CGFloat(orb.y + orb.radius * 0.6))
        label.zPosition = 20
        label.setScale(isLive ? 0.35 : 0.5)
        fxHigh.addChild(label)
        labels.append(label)
        label.run(isLive ? act.labelLive : act.labelEcho)
    }

    private func showBlast(at point: CGPoint, radius: CGFloat, source: TapSource) {
        let isLive = source == .live
        let color = Palette.mixUI(sourceColor(source), Palette.chainTintUI, 0.3)
        addFX(tex.glow, to: fxLow, at: point, size: CGSize(width: radius * 2.6, height: radius * 2.6),
              color: color, alpha: isLive ? 0.75 : 0.32, scale: 0.35, additive: true,
              action: act.blastFlash, essential: isLive)
        addFX(tex.ring, to: fxLow, at: point, size: CGSize(width: radius * 2, height: radius * 2),
              color: color, alpha: isLive ? 0.95 : 0.5, scale: 0.2, additive: true,
              action: act.blastRing, essential: isLive)
        if isLive {
            shake.add(min(6, 2.0 + radius / 40))
        }
    }

    private func showLeak(_ orb: Orb) {
        // Red edge flash, a ripple running along the floor, and a mark where it went.
        leakFlash.removeAllActions()
        leakFlash.alpha = 0.85
        leakFlash.run(act.edgeFlash)
        let x = min(352, max(8, CGFloat(orb.x)))
        addFX(tex.glow, to: fxLow, at: CGPoint(x: x, y: 3), size: CGSize(width: 44, height: 14),
              color: Palette.dangerUI, alpha: 1.0, scale: 1.0, additive: true,
              action: act.leakRipple, essential: true)
        addFX(tex.ring, to: fxLow, at: CGPoint(x: x, y: 4),
              size: CGSize(width: CGFloat(orb.radius * 1.4), height: CGFloat(orb.radius * 1.4)),
              color: Palette.dangerUI, alpha: 0.9, scale: 0.6, additive: false,
              action: act.leakMark, essential: true)
    }
}
