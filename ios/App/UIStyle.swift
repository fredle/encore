import SwiftUI

// Shared look for every SwiftUI screen: fonts, colours picked from Palette,
// button styles, chips, card backgrounds and a glow. Views only; no logic.

// MARK: Typography

enum UIEncoreFont {
    /// Rounded heavy face with monospaced digits, for every number on screen.
    static func number(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
        return Font.system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    /// Rounded face for labels and body text.
    static func label(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        return Font.system(size: size, weight: weight, design: .rounded)
    }
}

// MARK: Colours (all taken from Palette)

enum UIEncoreColor {
    /// Colour of echo / layer `n` at full brightness.
    static func echo(_ n: Int) -> Color {
        let k = max(1, n)
        return Palette.layerColor(k, newest: k)
    }

    /// One accent per card kind, so the three offered cards read apart at a glance.
    static func card(_ kind: CardKind) -> Color {
        switch kind {
        case .blast: return echo(4)        // orange
        case .aftershock: return echo(7)   // red
        case .wideEchoes: return echo(1)   // cyan
        case .splitter: return echo(3)     // lime
        case .longCombo: return echo(5)    // violet
        case .golden: return Palette.gold
        case .echoGain: return echo(2)     // pink
        case .liveGain: return echo(6)     // mint
        case .extraTaps: return echo(8)    // blue
        }
    }

    /// Combo tint, getting hotter as the combo rises.
    static func combo(_ c: Int) -> Color {
        if c >= 9 { return Palette.danger }
        if c >= 7 { return echo(2) }       // pink
        if c >= 5 { return echo(4) }       // orange
        return Palette.gold
    }

    /// Dim text on the dark background that stays readable in bright light.
    static let secondaryText: Color = Color.white.opacity(0.68)
    static let faintText: Color = Color.white.opacity(0.5)
}

// MARK: Glow

struct EncoreGlowStyle: ViewModifier {
    let color: Color
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .shadow(color: color.opacity(0.6), radius: radius)
            .shadow(color: color.opacity(0.25), radius: radius * 2)
    }
}

// MARK: Chip

struct EncoreChipStyle: ViewModifier {
    let tint: Color

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule(style: .continuous).fill(Color.black.opacity(0.45)))
            .overlay(Capsule(style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
    }
}

// MARK: Card background

struct EncoreCardBackgroundStyle: ViewModifier {
    let accent: Color
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let fill = LinearGradient(colors: [Palette.card.opacity(0.94), Color.black.opacity(0.82)],
                                  startPoint: .top,
                                  endPoint: .bottom)
        let stroke = LinearGradient(colors: [accent.opacity(0.9), accent.opacity(0.18), Color.white.opacity(0.10)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing)
        return content
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(stroke, lineWidth: 1.5))
            .shadow(color: Color.black.opacity(0.5), radius: 14, x: 0, y: 8)
            .shadow(color: accent.opacity(0.18), radius: 18, x: 0, y: 0)
    }
}

extension View {
    func encoreGlow(_ color: Color, radius: CGFloat = 8) -> some View {
        return modifier(EncoreGlowStyle(color: color, radius: radius))
    }

    func encoreChip(tint: Color = Color.white) -> some View {
        return modifier(EncoreChipStyle(tint: tint))
    }

    func encoreCardBackground(accent: Color, cornerRadius: CGFloat = 22) -> some View {
        return modifier(EncoreCardBackgroundStyle(accent: accent, cornerRadius: cornerRadius))
    }
}

// MARK: Buttons

/// Big glowing capsule for the main action on a screen.
struct EncorePrimaryButtonStyle: ButtonStyle {
    var color: Color = Palette.accent
    var fontSize: CGFloat = 32
    var height: CGFloat = 78
    var maxWidth: CGFloat = 300

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(UIEncoreFont.label(fontSize, .heavy))
            .foregroundStyle(Palette.background)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 28)
            .frame(maxWidth: maxWidth, minHeight: height)
            .background(EncorePrimaryFillView(color: color))
            .overlay(Capsule(style: .continuous).strokeBorder(Color.white.opacity(0.4), lineWidth: 1.5))
            .contentShape(Capsule(style: .continuous))
            .encoreGlow(color, radius: pressed ? 6 : 12)
            .scaleEffect(pressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: pressed)
    }
}

/// Solid colour with a soft highlight on the top half.
struct EncorePrimaryFillView: View {
    let color: Color

    var body: some View {
        ZStack {
            Capsule(style: .continuous)
                .fill(color)
            Capsule(style: .continuous)
                .fill(LinearGradient(colors: [Color.white.opacity(0.35), Color.white.opacity(0.0)],
                                     startPoint: .top,
                                     endPoint: .center))
        }
    }
}

/// Quiet outlined capsule for secondary actions.
struct EncoreGhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(UIEncoreFont.label(17, .bold))
            .foregroundStyle(Color.white.opacity(pressed ? 0.95 : 0.78))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(Capsule(style: .continuous).fill(Color.white.opacity(pressed ? 0.16 : 0.07)))
            .overlay(Capsule(style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
            .contentShape(Capsule(style: .continuous))
            .scaleEffect(pressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: pressed)
    }
}

/// Tactile press for large card buttons.
struct EncoreCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .scaleEffect(pressed ? 0.965 : 1)
            .brightness(pressed ? 0.06 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: pressed)
    }
}
