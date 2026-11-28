import SwiftUI
import UIKit
import SpriteKit

/// Every colour the game draws with. `SKColor` is `UIColor` on iOS, so the
/// SpriteKit side uses the `...UI` members and SwiftUI uses the `Color` ones.
enum Palette {
    // Near-black blue (top of the field) and a slightly lighter indigo (bottom).
    private static let bg: (Double, Double, Double) = (0.022, 0.030, 0.078)
    private static let bgLow: (Double, Double, Double) = (0.070, 0.058, 0.170)

    // Eight vivid hues; layer L uses hues[(L - 1) % 8]. Neighbouring layers
    // differ in lightness as well as hue, and alternate between the warm and
    // cool sides, so the newest two layers stay apart for the common
    // red-green colour-vision deficiencies too.
    private static let hues: [(Double, Double, Double)] = [
        (0.20, 0.84, 1.00),   // sky cyan     (light, cool)
        (1.00, 0.34, 0.66),   // rose         (mid, warm)
        (0.66, 0.98, 0.30),   // lime         (very light, yellow side)
        (0.60, 0.44, 1.00),   // violet       (darker, blue side)
        (1.00, 0.60, 0.16),   // amber        (light, warm)
        (0.20, 0.94, 0.70),   // mint         (light, cool)
        (1.00, 0.36, 0.34),   // coral        (mid, warm)
        (0.34, 0.52, 1.00)    // royal blue   (darker, cool)
    ]

    private static func ui(_ c: (Double, Double, Double), alpha: Double = 1) -> SKColor {
        return SKColor(red: CGFloat(c.0), green: CGFloat(c.1), blue: CGFloat(c.2), alpha: CGFloat(alpha))
    }

    // MARK: SpriteKit / UIKit

    static let backgroundUI: SKColor = ui(bg)
    static let goldUI: SKColor = ui((1.00, 0.82, 0.26))
    static let dangerUI: SKColor = ui((1.00, 0.24, 0.30))
    static let liveTapUI: SKColor = ui((1.00, 1.00, 1.00))
    static let refusedUI: SKColor = ui((0.62, 0.64, 0.70))
    static let leakLineUI: SKColor = ui((1.00, 1.00, 1.00), alpha: 0.16)

    /// Top and bottom colours of the field's backdrop gradient.
    static let backdropTopRGB: (Double, Double, Double) = bg
    static let backdropBottomRGB: (Double, Double, Double) = bgLow
    /// Warm glow behind golden orbs.
    static let goldGlowUI: SKColor = ui((1.00, 0.70, 0.22))
    /// The glowing floor band while the round's quota is not met yet.
    static let floorUI: SKColor = ui((0.42, 0.56, 1.00))
    /// The floor band once the round's quota is met.
    static let floorMetUI: SKColor = ui((0.40, 0.96, 0.62))
    /// Background dots.
    static let starUI: SKColor = ui((0.72, 0.78, 1.00))
    /// Tint mixed into blast flashes and chain pops.
    static let chainTintUI: SKColor = ui((1.00, 0.93, 0.78))
    /// Glow that rises from the bottom of the field while a combo runs.
    static let comboGlowUI: SKColor = ui((0.50, 0.36, 1.00))

    /// RGB of a layer's colour. The newest layer is at full brightness; each
    /// older layer is mixed a step further toward the background.
    static func layerRGB(_ layer: Int, newest: Int) -> (Double, Double, Double) {
        let count = hues.count
        let index = ((layer - 1) % count + count) % count
        let h = hues[index]
        let age = max(0, newest - layer)
        let f = max(0.5, 1.0 - 0.12 * Double(age))
        return (bg.0 + (h.0 - bg.0) * f,
                bg.1 + (h.1 - bg.1) * f,
                bg.2 + (h.2 - bg.2) * f)
    }

    static func layerUIColor(_ layer: Int, newest: Int) -> SKColor {
        return ui(layerRGB(layer, newest: newest))
    }

    /// Echo N draws in layer N's colour at full brightness.
    static func echoUIColor(round: Int) -> SKColor {
        return ui(layerRGB(round, newest: round))
    }

    /// Linear mix of two colours, `t` 0 (all `a`) ... 1 (all `b`).
    static func mixUI(_ a: SKColor, _ b: SKColor, _ t: CGFloat) -> SKColor {
        var r1: CGFloat = 0
        var g1: CGFloat = 0
        var b1: CGFloat = 0
        var a1: CGFloat = 0
        var r2: CGFloat = 0
        var g2: CGFloat = 0
        var b2: CGFloat = 0
        var a2: CGFloat = 0
        _ = a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        _ = b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let u: CGFloat = min(1, max(0, t))
        return SKColor(red: r1 + (r2 - r1) * u,
                       green: g1 + (g2 - g1) * u,
                       blue: b1 + (b2 - b1) * u,
                       alpha: a1 + (a2 - a1) * u)
    }

    // MARK: SwiftUI

    static let background: Color = Color(uiColor: backgroundUI)
    static let gold: Color = Color(uiColor: goldUI)
    static let danger: Color = Color(uiColor: dangerUI)
    static let accent: Color = Color(uiColor: ui((0.20, 0.84, 1.00)))
    static let quotaFill: Color = Color(uiColor: ui((0.40, 0.56, 1.00)))
    static let quotaMet: Color = Color(uiColor: ui((0.40, 0.96, 0.62)))
    static let card: Color = Color(white: 0.11)

    static func layerColor(_ layer: Int, newest: Int) -> Color {
        return Color(uiColor: layerUIColor(layer, newest: newest))
    }

    static let titleColors: [Color] = [
        layerColor(1, newest: 1),
        layerColor(2, newest: 2),
        layerColor(4, newest: 4)
    ]
}
