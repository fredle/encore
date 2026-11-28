import SwiftUI
import UIKit
import SpriteKit

/// Every colour the game draws with. `SKColor` is `UIColor` on iOS, so the
/// SpriteKit side uses the `...UI` members and SwiftUI uses the `Color` ones.
enum Palette {
    // Near-black blue.
    private static let bg: (Double, Double, Double) = (0.030, 0.040, 0.090)

    // Eight distinct bright hues; layer L uses hues[(L - 1) % 8].
    private static let hues: [(Double, Double, Double)] = [
        (0.20, 0.86, 1.00),   // cyan
        (1.00, 0.36, 0.74),   // pink
        (0.56, 1.00, 0.34),   // lime
        (1.00, 0.52, 0.18),   // orange
        (0.66, 0.50, 1.00),   // violet
        (0.26, 1.00, 0.76),   // mint
        (1.00, 0.30, 0.30),   // red
        (0.38, 0.58, 1.00)    // blue
    ]

    private static func ui(_ c: (Double, Double, Double), alpha: Double = 1) -> SKColor {
        return SKColor(red: CGFloat(c.0), green: CGFloat(c.1), blue: CGFloat(c.2), alpha: CGFloat(alpha))
    }

    // MARK: SpriteKit / UIKit

    static let backgroundUI: SKColor = ui(bg)
    static let goldUI: SKColor = ui((1.00, 0.84, 0.26))
    static let dangerUI: SKColor = ui((1.00, 0.22, 0.24))
    static let liveTapUI: SKColor = ui((1.00, 1.00, 1.00))
    static let refusedUI: SKColor = ui((0.60, 0.62, 0.66))
    static let leakLineUI: SKColor = ui((1.00, 1.00, 1.00), alpha: 0.16)

    /// RGB of a layer's colour. The newest layer is at full brightness; each
    /// older layer is mixed a step further toward the background.
    static func layerRGB(_ layer: Int, newest: Int) -> (Double, Double, Double) {
        let count = hues.count
        let index = ((layer - 1) % count + count) % count
        let h = hues[index]
        let age = max(0, newest - layer)
        let f = max(0.42, 1.0 - 0.13 * Double(age))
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

    // MARK: SwiftUI

    static let background: Color = Color(uiColor: backgroundUI)
    static let gold: Color = Color(uiColor: goldUI)
    static let danger: Color = Color(uiColor: dangerUI)
    static let accent: Color = Color(uiColor: ui((0.20, 0.86, 1.00)))
    static let quotaFill: Color = Color(uiColor: ui((0.38, 0.58, 1.00)))
    static let quotaMet: Color = Color(uiColor: ui((0.56, 1.00, 0.34)))
    static let card: Color = Color(white: 0.11)

    static func layerColor(_ layer: Int, newest: Int) -> Color {
        return Color(uiColor: layerUIColor(layer, newest: newest))
    }

    static let titleColors: [Color] = [
        layerColor(1, newest: 1),
        layerColor(2, newest: 2),
        layerColor(5, newest: 5)
    ]
}
