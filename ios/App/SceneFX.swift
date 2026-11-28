import SpriteKit
import UIKit

// Helpers for GameScene: textures drawn once in code, shared actions, and a
// tiny screen-shake state. Nothing here knows about the game rules.

/// Every texture the playfield uses. White (or grey) shapes, tinted per node
/// with `color` / `colorBlendFactor`, drawn once when the scene is created.
@MainActor
final class FXTextures {
    /// Soft round glow, white at the centre fading to clear at the edge.
    let glow: SKTexture
    /// Orb glow with a faint motion tail trailing upward. Use `orbGlowAnchor`
    /// and `orbGlowAspect` so the round part sits centred on the orb.
    let orbGlow: SKTexture
    /// Shaded sphere body with a bright rim (grey levels, tinted per orb).
    let disc: SKTexture
    /// Soft white specular spot.
    let highlight: SKTexture
    /// Ring with a soft halo.
    let ring: SKTexture
    /// Crisp thin ring.
    let thinRing: SKTexture
    /// Short horizontal streak for sparks.
    let spark: SKTexture
    /// Tiny soft dot for the background field.
    let dot: SKTexture
    /// Small rounded cross for a refused tap.
    let cross: SKTexture
    /// White, clear at the top and opaque at the bottom.
    let fadeUp: SKTexture
    /// Black, opaque at the top and clear at the bottom.
    let fadeDown: SKTexture
    /// Black corners fading to a clear centre.
    let vignette: SKTexture
    /// The field's vertical background gradient (already coloured).
    let backdrop: SKTexture

    /// Anchor of `orbGlow`: the round glow is centred 64 of 224 units above its bottom edge.
    let orbGlowAnchor: CGPoint = CGPoint(x: 0.5, y: 64.0 / 224.0)
    /// Height / width of `orbGlow`.
    let orbGlowAspect: CGFloat = 224.0 / 128.0

    init() {
        glow = FXTextures.render(width: 128, height: 128) { cg in
            FXTextures.radial(cg, center: CGPoint(x: 64, y: 64), radius: 64,
                              locations: [0, 0.25, 0.55, 1],
                              alphas: [1.0, 0.6, 0.2, 0])
        }

        orbGlow = FXTextures.render(width: 128, height: 224) { cg in
            // Faint stretched tail above the glow.
            cg.saveGState()
            cg.translateBy(x: 64, y: 122)
            cg.scaleBy(x: 0.36, y: 1.5)
            FXTextures.radial(cg, center: CGPoint(x: 0, y: 0), radius: 64,
                              locations: [0, 0.45, 1],
                              alphas: [0.34, 0.12, 0])
            cg.restoreGState()
            // Round glow, centred 64 units above the bottom edge.
            FXTextures.radial(cg, center: CGPoint(x: 64, y: 160), radius: 64,
                              locations: [0, 0.35, 0.62, 1],
                              alphas: [1.0, 0.55, 0.18, 0])
        }

        disc = FXTextures.render(width: 128, height: 128) { cg in
            let rect = CGRect(x: 2, y: 2, width: 124, height: 124)
            cg.saveGState()
            cg.addEllipse(in: rect)
            cg.clip()
            let body: [CGFloat] = [1.00, 1.00, 1.00, 1,
                                   0.84, 0.84, 0.84, 1,
                                   0.58, 0.58, 0.58, 1]
            let locations: [CGFloat] = [0, 0.55, 1]
            if let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                                  colorComponents: body, locations: locations, count: 3) {
                cg.drawRadialGradient(g,
                                      startCenter: CGPoint(x: 46, y: 42), startRadius: 0,
                                      endCenter: CGPoint(x: 64, y: 64), endRadius: 64,
                                      options: [.drawsAfterEndLocation])
            }
            cg.restoreGState()
            // A faint dark line just inside the rim gives the edge definition.
            cg.setStrokeColor(UIColor(white: 0, alpha: 0.18).cgColor)
            cg.setLineWidth(2)
            cg.strokeEllipse(in: rect.insetBy(dx: 5, dy: 5))
            // Thin bright rim.
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.95).cgColor)
            cg.setLineWidth(3)
            cg.strokeEllipse(in: rect.insetBy(dx: 1.5, dy: 1.5))
        }

        highlight = FXTextures.render(width: 64, height: 64) { cg in
            FXTextures.radial(cg, center: CGPoint(x: 32, y: 32), radius: 32,
                              locations: [0, 0.4, 1],
                              alphas: [0.95, 0.5, 0])
        }

        ring = FXTextures.render(width: 128, height: 128) { cg in
            let rect = CGRect(x: 10, y: 10, width: 108, height: 108)
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.22).cgColor)
            cg.setLineWidth(14)
            cg.strokeEllipse(in: rect)
            cg.setStrokeColor(UIColor(white: 1, alpha: 0.4).cgColor)
            cg.setLineWidth(8)
            cg.strokeEllipse(in: rect)
            cg.setStrokeColor(UIColor(white: 1, alpha: 1).cgColor)
            cg.setLineWidth(4)
            cg.strokeEllipse(in: rect)
        }

        thinRing = FXTextures.render(width: 128, height: 128) { cg in
            cg.setStrokeColor(UIColor(white: 1, alpha: 1).cgColor)
            cg.setLineWidth(3)
            cg.strokeEllipse(in: CGRect(x: 4, y: 4, width: 120, height: 120))
        }

        spark = FXTextures.render(width: 32, height: 8) { cg in
            cg.saveGState()
            cg.translateBy(x: 16, y: 4)
            cg.scaleBy(x: 1, y: 0.25)
            FXTextures.radial(cg, center: CGPoint(x: 0, y: 0), radius: 16,
                              locations: [0, 0.4, 1],
                              alphas: [1.0, 0.6, 0])
            cg.restoreGState()
        }

        dot = FXTextures.render(width: 8, height: 8) { cg in
            FXTextures.radial(cg, center: CGPoint(x: 4, y: 4), radius: 4,
                              locations: [0, 0.45, 1],
                              alphas: [1.0, 0.5, 0])
        }

        cross = FXTextures.render(width: 32, height: 32) { cg in
            cg.setStrokeColor(UIColor(white: 1, alpha: 1).cgColor)
            cg.setLineWidth(5)
            cg.setLineCap(.round)
            cg.move(to: CGPoint(x: 7, y: 7))
            cg.addLine(to: CGPoint(x: 25, y: 25))
            cg.move(to: CGPoint(x: 25, y: 7))
            cg.addLine(to: CGPoint(x: 7, y: 25))
            cg.strokePath()
        }

        fadeUp = FXTextures.render(width: 4, height: 64) { cg in
            FXTextures.linear(cg, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 64),
                              components: [1, 1, 1, 0,
                                           1, 1, 1, 0.22,
                                           1, 1, 1, 1],
                              locations: [0, 0.6, 1])
        }

        fadeDown = FXTextures.render(width: 4, height: 64) { cg in
            FXTextures.linear(cg, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 64),
                              components: [0, 0, 0, 1,
                                           0, 0, 0, 0.45,
                                           0, 0, 0, 0],
                              locations: [0, 0.4, 1])
        }

        vignette = FXTextures.render(width: 128, height: 128) { cg in
            let components: [CGFloat] = [0, 0, 0, 0,
                                         0, 0, 0, 0.08,
                                         0, 0, 0, 0.6]
            let locations: [CGFloat] = [0, 0.55, 1]
            if let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                                  colorComponents: components, locations: locations, count: 3) {
                cg.drawRadialGradient(g,
                                      startCenter: CGPoint(x: 64, y: 64), startRadius: 0,
                                      endCenter: CGPoint(x: 64, y: 64), endRadius: 91,
                                      options: [.drawsAfterEndLocation])
            }
        }

        let top = Palette.backdropTopRGB
        let bottom = Palette.backdropBottomRGB
        let midR = CGFloat(top.0 + (bottom.0 - top.0) * 0.35)
        let midG = CGFloat(top.1 + (bottom.1 - top.1) * 0.35)
        let midB = CGFloat(top.2 + (bottom.2 - top.2) * 0.35)
        let backdropComponents: [CGFloat] = [CGFloat(top.0), CGFloat(top.1), CGFloat(top.2), 1,
                                             midR, midG, midB, 1,
                                             CGFloat(bottom.0), CGFloat(bottom.1), CGFloat(bottom.2), 1]
        backdrop = FXTextures.render(width: 4, height: 256) { cg in
            FXTextures.linear(cg, from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 256),
                              components: backdropComponents,
                              locations: [0, 0.5, 1])
        }
    }

    // MARK: Drawing helpers

    private static func render(width: CGFloat, height: CGFloat,
                               _ draw: @escaping (CGContext) -> Void) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            draw(context.cgContext)
        }
        return SKTexture(image: image)
    }

    /// White radial gradient with the given alpha stops.
    private static func radial(_ cg: CGContext, center: CGPoint, radius: CGFloat,
                               locations: [CGFloat], alphas: [CGFloat]) {
        var components: [CGFloat] = []
        for a in alphas {
            components.append(1)
            components.append(1)
            components.append(1)
            components.append(a)
        }
        guard let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                                 colorComponents: components,
                                 locations: locations,
                                 count: locations.count) else { return }
        cg.drawRadialGradient(g, startCenter: center, startRadius: 0,
                              endCenter: center, endRadius: radius, options: [])
    }

    /// Linear gradient from RGBA component stops.
    private static func linear(_ cg: CGContext, from: CGPoint, to: CGPoint,
                               components: [CGFloat], locations: [CGFloat]) {
        guard let g = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(),
                                 colorComponents: components,
                                 locations: locations,
                                 count: locations.count) else { return }
        cg.drawLinearGradient(g, start: from, end: to,
                              options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

/// Actions shared by every effect node (an SKAction can run on many nodes at once).
@MainActor
final class FXActions {
    let spawnPop: SKAction
    let newLayerGlowSettle: SKAction
    let goldShimmer: SKAction
    let goldTwinkle: SKAction
    let popFlash: SKAction
    let popRing: SKAction
    let popRingBig: SKAction
    let popRingEcho: SKAction
    let blastFlash: SKAction
    let blastRing: SKAction
    let liveTapRing: SKAction
    let liveTapRipple: SKAction
    let ghostBloom: SKAction
    let ghostRing: SKAction
    let refuse: SKAction
    let labelLive: SKAction
    let labelEcho: SKAction
    let leakRipple: SKAction
    let leakMark: SKAction
    let floorCheer: SKAction
    let edgeFlash: SKAction
    let fieldFlashFade: SKAction
    let arrivalFade: SKAction
    let floorBreath: SKAction
    /// Halo on a new-layer orb: pulses three times, fades, removes itself.
    let newOrbHalo: SKAction

    /// Number of spark directions, evenly spaced round the circle.
    let sparkDirections: Int = 24
    /// Spark rotation for each direction.
    let sparkAngles: [CGFloat]
    /// `sparkMoves[distanceClass][direction]`: fly out with drag, fade, remove.
    /// Distance classes 0 (short), 1, 2 (long).
    let sparkMoves: [[SKAction]]

    init(newLayerGlowAlpha: CGFloat) {
        let popUp = SKAction.scale(to: 1.08, duration: 0.12)
        popUp.timingMode = .easeOut
        let popSettle = SKAction.scale(to: 1.0, duration: 0.08)
        popSettle.timingMode = .easeInEaseOut
        spawnPop = SKAction.sequence([popUp, popSettle])

        let settle = SKAction.fadeAlpha(to: newLayerGlowAlpha, duration: 1.6)
        settle.timingMode = .easeIn
        newLayerGlowSettle = settle

        let swellScale = SKAction.scale(to: 1.16, duration: 0.6)
        swellScale.timingMode = .easeInEaseOut
        let swellAlpha = SKAction.fadeAlpha(to: 1.0, duration: 0.6)
        swellAlpha.timingMode = .easeInEaseOut
        let ebbScale = SKAction.scale(to: 0.94, duration: 0.6)
        ebbScale.timingMode = .easeInEaseOut
        let ebbAlpha = SKAction.fadeAlpha(to: 0.62, duration: 0.6)
        ebbAlpha.timingMode = .easeInEaseOut
        goldShimmer = SKAction.repeatForever(SKAction.sequence([SKAction.group([swellScale, swellAlpha]),
                                                                SKAction.group([ebbScale, ebbAlpha])]))

        let twinkleUp = SKAction.fadeAlpha(to: 0.95, duration: 0.35)
        twinkleUp.timingMode = .easeOut
        let twinkleDown = SKAction.fadeAlpha(to: 0.4, duration: 0.85)
        twinkleDown.timingMode = .easeInEaseOut
        goldTwinkle = SKAction.repeatForever(SKAction.sequence([twinkleUp, twinkleDown]))

        popFlash = FXActions.growAndFade(scaleTo: 1.25, duration: 0.16)
        popRing = FXActions.growAndFade(scaleTo: 2.0, duration: 0.3)
        popRingBig = FXActions.growAndFade(scaleTo: 2.6, duration: 0.36)
        popRingEcho = FXActions.growAndFade(scaleTo: 1.6, duration: 0.26)

        let flashGrow = SKAction.scale(to: 1.0, duration: 0.16)
        flashGrow.timingMode = .easeOut
        let flashFade = SKAction.sequence([SKAction.wait(forDuration: 0.06),
                                           SKAction.fadeOut(withDuration: 0.24)])
        blastFlash = SKAction.sequence([SKAction.group([flashGrow, flashFade]),
                                        SKAction.removeFromParent()])

        let ringGrow = SKAction.scale(to: 1.05, duration: 0.22)
        ringGrow.timingMode = .easeOut
        let ringFade = SKAction.sequence([SKAction.wait(forDuration: 0.04),
                                          SKAction.fadeOut(withDuration: 0.24)])
        blastRing = SKAction.sequence([SKAction.group([ringGrow, ringFade]),
                                       SKAction.removeFromParent()])

        liveTapRing = FXActions.growAndFade(scaleTo: 1.0, duration: 0.22)
        let rippleGrow = SKAction.scale(to: 1.5, duration: 0.32)
        rippleGrow.timingMode = .easeOut
        liveTapRipple = SKAction.sequence([SKAction.wait(forDuration: 0.04),
                                           SKAction.group([rippleGrow, SKAction.fadeOut(withDuration: 0.32)]),
                                           SKAction.removeFromParent()])

        ghostBloom = FXActions.growAndFade(scaleTo: 1.1, duration: 0.32)
        ghostRing = FXActions.growAndFade(scaleTo: 1.0, duration: 0.3)

        let shake = SKAction.sequence([SKAction.moveBy(x: 5, y: 0, duration: 0.035),
                                       SKAction.moveBy(x: -10, y: 0, duration: 0.07),
                                       SKAction.moveBy(x: 8, y: 0, duration: 0.06),
                                       SKAction.moveBy(x: -3, y: 0, duration: 0.035)])
        let crossFade = SKAction.sequence([SKAction.wait(forDuration: 0.18),
                                           SKAction.fadeOut(withDuration: 0.2)])
        refuse = SKAction.sequence([SKAction.group([shake, crossFade]),
                                    SKAction.removeFromParent()])

        labelLive = FXActions.labelAction(overshoot: 1.3, rise: 40)
        labelEcho = FXActions.labelAction(overshoot: 1.12, rise: 30)

        let rippleWide = SKAction.scaleX(to: 7, duration: 0.5)
        rippleWide.timingMode = .easeOut
        leakRipple = SKAction.sequence([SKAction.group([rippleWide, SKAction.fadeOut(withDuration: 0.5)]),
                                        SKAction.removeFromParent()])
        leakMark = FXActions.growAndFade(scaleTo: 2.2, duration: 0.35)

        let cheerWide = SKAction.scaleX(to: 9, duration: 0.7)
        cheerWide.timingMode = .easeOut
        floorCheer = SKAction.sequence([SKAction.group([cheerWide, SKAction.fadeOut(withDuration: 0.7)]),
                                        SKAction.removeFromParent()])

        edgeFlash = SKAction.fadeOut(withDuration: 0.45)
        let fieldFade = SKAction.fadeOut(withDuration: 0.5)
        fieldFade.timingMode = .easeOut
        fieldFlashFade = fieldFade
        let arrival = SKAction.fadeOut(withDuration: 1.2)
        arrival.timingMode = .easeIn
        arrivalFade = arrival

        let breatheUp = SKAction.fadeAlpha(to: 0.78, duration: 1.6)
        breatheUp.timingMode = .easeInEaseOut
        let breatheDown = SKAction.fadeAlpha(to: 0.52, duration: 1.6)
        breatheDown.timingMode = .easeInEaseOut
        floorBreath = SKAction.repeatForever(SKAction.sequence([breatheUp, breatheDown]))

        let haloUp = SKAction.scale(to: 1.25, duration: 0.3)
        haloUp.timingMode = .easeInEaseOut
        let haloDown = SKAction.scale(to: 1.0, duration: 0.3)
        haloDown.timingMode = .easeInEaseOut
        newOrbHalo = SKAction.sequence([SKAction.repeat(SKAction.sequence([haloUp, haloDown]), count: 3),
                                        SKAction.fadeOut(withDuration: 0.4),
                                        SKAction.removeFromParent()])

        let count = 24
        var angles: [CGFloat] = []
        for i in 0..<count {
            angles.append(CGFloat(Double(i) * Double.pi * 2.0 / Double(count)))
        }
        sparkAngles = angles
        let distances: [Double] = [20, 32, 46]
        var moves: [[SKAction]] = []
        for distance in distances {
            var row: [SKAction] = []
            for i in 0..<count {
                let a = Double(i) * Double.pi * 2.0 / Double(count)
                let move = SKAction.moveBy(x: CGFloat(cos(a) * distance),
                                           y: CGFloat(sin(a) * distance),
                                           duration: 0.34)
                move.timingMode = .easeOut
                let fade = SKAction.sequence([SKAction.wait(forDuration: 0.1),
                                              SKAction.fadeOut(withDuration: 0.24)])
                let shrink = SKAction.scaleX(to: 0.3, duration: 0.34)
                row.append(SKAction.sequence([SKAction.group([move, fade, shrink]),
                                              SKAction.removeFromParent()]))
            }
            moves.append(row)
        }
        sparkMoves = moves
    }

    static func growAndFade(scaleTo scale: CGFloat, duration: TimeInterval) -> SKAction {
        let grow = SKAction.scale(to: scale, duration: duration)
        grow.timingMode = .easeOut
        let fade = SKAction.fadeOut(withDuration: duration)
        return SKAction.sequence([SKAction.group([grow, fade]), SKAction.removeFromParent()])
    }

    /// "+N": punch in with an overshoot, rise, fade, remove. Start the label at a small scale.
    private static func labelAction(overshoot: CGFloat, rise: CGFloat) -> SKAction {
        let up = SKAction.scale(to: overshoot, duration: 0.09)
        up.timingMode = .easeOut
        let settle = SKAction.scale(to: 1.0, duration: 0.12)
        settle.timingMode = .easeInEaseOut
        let lift = SKAction.moveBy(x: 0, y: rise, duration: 0.65)
        lift.timingMode = .easeOut
        let fade = SKAction.sequence([SKAction.wait(forDuration: 0.33),
                                      SKAction.fadeOut(withDuration: 0.32)])
        return SKAction.sequence([SKAction.group([SKAction.sequence([up, settle]), lift, fade]),
                                  SKAction.removeFromParent()])
    }
}

/// Small decaying screen shake. Feed it with `add`, read one offset per frame.
struct FXShake {
    private(set) var amount: CGFloat = 0
    /// Hard cap on the offset, in points.
    let maxAmount: CGFloat = 6

    mutating func add(_ points: CGFloat) {
        amount = min(maxAmount, max(amount, points))
    }

    mutating func reset() {
        amount = 0
    }

    /// The offset for this frame; the shake decays a little every call.
    mutating func nextOffset() -> CGPoint {
        if amount < 0.3 {
            amount = 0
            return CGPoint.zero
        }
        let p = CGPoint(x: CGFloat.random(in: -1...1) * amount,
                        y: CGFloat.random(in: -1...1) * amount)
        amount *= 0.78
        return p
    }
}
