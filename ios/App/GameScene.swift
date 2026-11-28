import SpriteKit
import UIKit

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

    private var lastTime: TimeInterval = 0
    private var accumulator: TimeInterval = 0
    private var echoPlucks: Int = 0
    private var livePlucks: Int = 0
    private var blastLabels: Int = 0
    private var burstSounds: Int = 0
    private var comboFrames: Int = 0

    private let orbLayer: SKNode
    private let fxLayer: SKNode
    private var orbNodes: [Int: SKSpriteNode] = [:]
    private var labels: [SKLabelNode] = []

    private let discTexture: SKTexture
    private let ringTexture: SKTexture
    private let bottomLine: SKSpriteNode
    private let leakFlash: SKSpriteNode

    private let tapRingAction: SKAction
    private let popRingAction: SKAction
    private let blastAction: SKAction
    private let labelAction: SKAction
    private let refuseAction: SKAction
    private let leakFlashAction: SKAction
    private let leakMarkAction: SKAction

    init(fieldHeight: Double) {
        discTexture = GameScene.makeDiscTexture()
        ringTexture = GameScene.makeRingTexture()
        orbLayer = SKNode()
        fxLayer = SKNode()
        bottomLine = SKSpriteNode(color: Palette.leakLineUI, size: CGSize(width: 360, height: 2))
        leakFlash = SKSpriteNode(color: Palette.dangerUI, size: CGSize(width: 360, height: 8))

        tapRingAction = GameScene.growAndFade(scaleTo: 1.0, duration: 0.25)
        popRingAction = GameScene.growAndFade(scaleTo: 1.9, duration: 0.22)
        blastAction = GameScene.growAndFade(scaleTo: 1.0, duration: 0.32)
        leakMarkAction = GameScene.growAndFade(scaleTo: 2.2, duration: 0.35)

        let rise = SKAction.moveBy(x: 0, y: 38, duration: 0.6)
        rise.timingMode = .easeOut
        let labelFade = SKAction.sequence([SKAction.wait(forDuration: 0.3),
                                           SKAction.fadeOut(withDuration: 0.3)])
        labelAction = SKAction.sequence([SKAction.group([rise, labelFade]),
                                         SKAction.removeFromParent()])

        let shake = SKAction.sequence([SKAction.moveBy(x: 6, y: 0, duration: 0.04),
                                       SKAction.moveBy(x: -12, y: 0, duration: 0.08),
                                       SKAction.moveBy(x: 6, y: 0, duration: 0.04)])
        let crossFade = SKAction.sequence([SKAction.wait(forDuration: 0.15),
                                           SKAction.fadeOut(withDuration: 0.2)])
        refuseAction = SKAction.sequence([SKAction.group([shake, crossFade]),
                                          SKAction.removeFromParent()])

        leakFlashAction = SKAction.fadeOut(withDuration: 0.4)

        super.init(size: CGSize(width: 360, height: CGFloat(fieldHeight)))

        anchorPoint = CGPoint(x: 0, y: 0)
        scaleMode = .aspectFit
        backgroundColor = Palette.backgroundUI
        isUserInteractionEnabled = true

        bottomLine.anchorPoint = CGPoint(x: 0, y: 0)
        bottomLine.position = CGPoint(x: 0, y: 0)
        bottomLine.zPosition = 1
        addChild(bottomLine)

        leakFlash.anchorPoint = CGPoint(x: 0, y: 0)
        leakFlash.position = CGPoint(x: 0, y: 0)
        leakFlash.alpha = 0
        leakFlash.zPosition = 2
        addChild(leakFlash)

        orbLayer.zPosition = 10
        addChild(orbLayer)
        fxLayer.zPosition = 20
        addChild(fxLayer)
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
        clearField()
    }

    /// Orb ids are unique only within a round, so the model calls this at every round change.
    func clearOrbs() {
        orbLayer.removeAllChildren()
        orbNodes.removeAll()
    }

    func clearField() {
        clearOrbs()
        fxLayer.removeAllChildren()
        labels.removeAll()
        leakFlash.removeAllActions()
        leakFlash.alpha = 0
        accumulator = 0
        lastTime = 0
        comboFrames = 0
    }

    // MARK: Frame loop

    override func update(_ currentTime: TimeInterval) {
        let previous = lastTime
        lastTime = currentTime
        guard let model = model else { return }

        blastLabels = 0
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
            }
            // Too far behind (or the round ended): drop the remainder.
            if accumulator >= stepInterval { accumulator = 0 }
        } else {
            accumulator = 0
        }

        syncOrbs(model)
        model.refreshHUD(shownCombo: comboFrames > 0 ? model.core.combo : 0)

        if model.core.phase != .playing {
            model.coreLeftPlaying()
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let model = model, model.canStep else { return }
        livePlucks = 0
        burstSounds = 0
        for touch in touches {
            let p = touch.location(in: self)
            let events = model.core.liveTap(x: Double(p.x), y: Double(p.y))
            handle(events, newest: model.core.round)
        }
    }

    // MARK: Orbs

    private func syncOrbs(_ model: GameModel) {
        let orbs = model.core.orbs
        let newest = model.core.round
        var seen = Set<Int>()
        seen.reserveCapacity(orbs.count)
        for orb in orbs {
            seen.insert(orb.id)
            let node: SKSpriteNode
            if let existing = orbNodes[orb.id] {
                node = existing
            } else {
                node = makeOrbNode(orb, newest: newest)
                orbNodes[orb.id] = node
                orbLayer.addChild(node)
            }
            node.position = CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y))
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

    private func makeOrbNode(_ orb: Orb, newest: Int) -> SKSpriteNode {
        let d = CGFloat(orb.radius * 2)
        let node = SKSpriteNode(texture: discTexture)
        node.size = CGSize(width: d, height: d)
        node.color = orbColor(orb, newest: newest)
        node.colorBlendFactor = 1
        if orb.isChild {
            node.alpha = 0.85
        }
        if orb.isGolden {
            let halo = SKSpriteNode(texture: ringTexture)
            halo.size = CGSize(width: d * 1.3, height: d * 1.3)
            halo.color = Palette.goldUI
            halo.colorBlendFactor = 1
            halo.alpha = 0.8
            node.addChild(halo)
        }
        return node
    }

    // MARK: Events

    private func handle(_ events: [GameEvent], newest: Int) {
        for event in events {
            switch event {
            case .orbSpawned(_):
                break // nodes are created by syncOrbs

            case .tap(x: let x, y: let y, source: let source, hit: _):
                showTapRing(at: CGPoint(x: CGFloat(x), y: CGFloat(y)), source: source)

            case .tapRefused(x: let x, y: let y):
                showRefused(at: CGPoint(x: CGFloat(x), y: CGFloat(y)))
                SoundEngine.shared.refuse()
                Haptics.shared.refuse()

            case .orbPopped(orb: let orb, source: let source, points: let points, combo: let combo, byBlast: let byBlast):
                showPop(orb, newest: newest, points: points, source: source, byBlast: byBlast)
                if combo >= 3 { comboFrames = comboShowFrames }
                let pan = Float(orb.x / 180 - 1)
                switch source {
                case .live:
                    if livePlucks < maxLivePlucksPerBatch {
                        livePlucks += 1
                        SoundEngine.shared.pluck(degree: orb.note, volume: 0.9, pan: pan)
                    }
                    if !byBlast {
                        Haptics.shared.pop(combo: combo)
                    }
                case .echo(round: _):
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
            }
        }
    }

    // MARK: Effects

    private func addEffect(texture: SKTexture, at point: CGPoint, diameter: CGFloat,
                           color: SKColor, alpha: CGFloat, startScale: CGFloat,
                           action: SKAction) {
        let node = SKSpriteNode(texture: texture)
        node.size = CGSize(width: diameter, height: diameter)
        node.color = color
        node.colorBlendFactor = 1
        node.alpha = alpha
        node.setScale(startScale)
        node.position = point
        fxLayer.addChild(node)
        node.run(action)
    }

    private func sourceColor(_ source: TapSource) -> SKColor {
        switch source {
        case .live:
            return Palette.liveTapUI
        case .echo(round: let r):
            return Palette.echoUIColor(round: r)
        }
    }

    private func showTapRing(at point: CGPoint, source: TapSource) {
        switch source {
        case .live:
            addEffect(texture: ringTexture, at: point, diameter: 44,
                      color: Palette.liveTapUI, alpha: 0.95, startScale: 0.45,
                      action: tapRingAction)
        case .echo(round: let r):
            addEffect(texture: ringTexture, at: point, diameter: 36,
                      color: Palette.echoUIColor(round: r), alpha: 0.6, startScale: 0.5,
                      action: tapRingAction)
        }
    }

    private func showRefused(at point: CGPoint) {
        let cross = SKNode()
        cross.position = point
        let angles: [CGFloat] = [CGFloat.pi / 4, -CGFloat.pi / 4]
        for angle in angles {
            let bar = SKSpriteNode(color: Palette.refusedUI, size: CGSize(width: 22, height: 4))
            bar.zRotation = angle
            cross.addChild(bar)
        }
        fxLayer.addChild(cross)
        cross.run(refuseAction)
    }

    private func showPop(_ orb: Orb, newest: Int, points: Int, source: TapSource, byBlast: Bool) {
        // Drop the orb's node now so the pop reads instantly.
        if let node = orbNodes.removeValue(forKey: orb.id) {
            node.removeFromParent()
        }
        let point = CGPoint(x: CGFloat(orb.x), y: CGFloat(orb.y))
        let color = orbColor(orb, newest: newest)
        let isLive: Bool
        switch source {
        case .live: isLive = true
        case .echo(round: _): isLive = false
        }
        addEffect(texture: ringTexture, at: point, diameter: CGFloat(orb.radius * 2),
                  color: color, alpha: isLive ? 1.0 : 0.75, startScale: 1.0,
                  action: popRingAction)

        guard points > 0 else { return }
        labels.removeAll { $0.parent == nil }
        if labels.count >= maxLabels { return }
        if byBlast {
            if blastLabels >= maxBlastLabelsPerFrame { return }
            blastLabels += 1
        }
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = "+\(points)"
        label.fontSize = isLive ? 20 : 15
        label.fontColor = isLive ? SKColor.white : color
        label.alpha = isLive ? 1.0 : 0.8
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        let lx = min(340, max(20, CGFloat(orb.x)))
        label.position = CGPoint(x: lx, y: CGFloat(orb.y + orb.radius * 0.6))
        label.zPosition = 5
        fxLayer.addChild(label)
        labels.append(label)
        label.run(labelAction)
    }

    private func showBlast(at point: CGPoint, radius: CGFloat, source: TapSource) {
        let color = sourceColor(source)
        addEffect(texture: discTexture, at: point, diameter: radius * 2,
                  color: color, alpha: 0.22, startScale: 0.25, action: blastAction)
        addEffect(texture: ringTexture, at: point, diameter: radius * 2,
                  color: color, alpha: 0.85, startScale: 0.25, action: blastAction)
    }

    private func showLeak(_ orb: Orb) {
        leakFlash.removeAllActions()
        leakFlash.alpha = 0.9
        leakFlash.run(leakFlashAction)
        let x = min(352, max(8, CGFloat(orb.x)))
        addEffect(texture: ringTexture, at: CGPoint(x: x, y: 4), diameter: CGFloat(orb.radius * 1.4),
                  color: Palette.dangerUI, alpha: 0.9, startScale: 0.6, action: leakMarkAction)
    }

    // MARK: Shared resources

    private static func growAndFade(scaleTo scale: CGFloat, duration: TimeInterval) -> SKAction {
        let grow = SKAction.scale(to: scale, duration: duration)
        grow.timingMode = .easeOut
        let fade = SKAction.fadeOut(withDuration: duration)
        return SKAction.sequence([SKAction.group([grow, fade]), SKAction.removeFromParent()])
    }

    /// White disc with a slightly darker rim; tinted per node with colorBlendFactor.
    private static func makeDiscTexture() -> SKTexture {
        let side: CGFloat = 128
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { context in
            let cg = context.cgContext
            let rect = CGRect(x: 2, y: 2, width: side - 4, height: side - 4)
            cg.setFillColor(UIColor(white: 0.72, alpha: 1).cgColor)
            cg.fillEllipse(in: rect)
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillEllipse(in: rect.insetBy(dx: 8, dy: 8))
        }
        return SKTexture(image: image)
    }

    /// Thin white ring; tinted per node.
    private static func makeRingTexture() -> SKTexture {
        let side: CGFloat = 128
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        let image = renderer.image { context in
            let cg = context.cgContext
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineWidth(7)
            cg.strokeEllipse(in: CGRect(x: 5, y: 5, width: side - 10, height: side - 10))
        }
        return SKTexture(image: image)
    }
}
