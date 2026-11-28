import SwiftUI
import Foundation

// Every SwiftUI screen drawn over the SpriteKit field. Shared fonts, colours,
// button styles and modifiers live in UIStyle.swift.

// MARK: HUD

@MainActor
struct HUDView: View {
    @ObservedObject var hud: EncoreHUD
    /// The one-time hint or tutorial callout showing now.
    var caption: EncoreHintMessage? = nil
    var highlightQuota: Bool = false
    var highlightPips: Bool = false
    /// "BLAST ON" after a pick.
    var toast: String? = nil

    var body: some View {
        let v = hud.values
        VStack(spacing: 0) {
            EncoreHUDTopView(round: v.round,
                             totalScore: v.totalScore,
                             roundScore: v.roundScore,
                             quota: v.quota,
                             timeStep: v.timeStep,
                             highlight: highlightQuota)
            EncoreHUDInfoRowView(echoCount: v.echoCount, blink: v.echoBlink, powers: v.powers)
                .padding(.top, 6)
            topCaption
            toastView
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 0) {
                Spacer(minLength: 0)
                EncoreComboView(combo: v.combo, fill: v.comboFill)
            }
            .padding(.bottom, 6)
            pipsCaption
            TapPipsView(left: v.tapsLeft, budget: v.tapBudget, round: v.round,
                        extra: v.extraTaps, highlight: highlightPips)
                .padding(.bottom, 8)
            TimeBarView(step: v.timeStep)
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .animation(.easeOut(duration: 0.2), value: caption?.serial)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: toast)
    }

    @ViewBuilder
    private var topCaption: some View {
        if let c = caption, c.anchor != .pips {
            EncoreCaptionView(text: c.text, arrowUp: c.anchor == .quota, arrowDown: false)
                .padding(.top, 8)
                .transition(.opacity)
                .id(c.serial)
        }
    }

    @ViewBuilder
    private var pipsCaption: some View {
        if let c = caption, c.anchor == .pips {
            EncoreCaptionView(text: c.text, arrowUp: false, arrowDown: true)
                .padding(.bottom, 6)
                .transition(.opacity)
                .id(c.serial)
        }
    }

    @ViewBuilder
    private var toastView: some View {
        if let t = toast {
            Text(t)
                .font(UIEncoreFont.label(28, .black))
                .foregroundStyle(Palette.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .encoreGlow(Palette.gold, radius: 8)
                .padding(.top, 10)
                .transition(.scale(scale: 1.4).combined(with: .opacity))
        }
    }
}

/// One short line in large type on a dark capsule, with an optional arrow.
@MainActor
struct EncoreCaptionView: View {
    let text: String
    let arrowUp: Bool
    let arrowDown: Bool

    var body: some View {
        VStack(spacing: 2) {
            if arrowUp {
                arrow("arrowtriangle.up.fill")
            }
            Text(text)
                .font(UIEncoreFont.label(19, .heavy))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black.opacity(0.78)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
            if arrowDown {
                arrow("arrowtriangle.down.fill")
            }
        }
        .frame(maxWidth: 340)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Color.white.opacity(0.85))
    }
}

/// "echoes" with one dot per echo (blinking when it pops), and the owned power-ups.
@MainActor
struct EncoreHUDInfoRowView: View {
    let echoCount: Int
    let blink: UInt64
    let powers: [EncoreOwnedPower]

    var body: some View {
        HStack(spacing: 8) {
            if echoCount > 0 {
                echoStrip
            }
            Spacer(minLength: 4)
            if !powers.isEmpty {
                powerRow
            }
        }
        .frame(height: 24)
    }

    private var echoStrip: some View {
        let n = max(1, min(echoCount, 12))
        return HStack(spacing: 5) {
            Text("echoes")
                .font(UIEncoreFont.label(11, .heavy))
                .foregroundStyle(UIEncoreColor.secondaryText)
            ForEach(Array(1...n), id: \.self) { i in
                echoDot(i)
            }
            if echoCount > 12 {
                Text("+")
                    .font(UIEncoreFont.number(12, .heavy))
                    .foregroundStyle(UIEncoreColor.secondaryText)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(Capsule(style: .continuous).fill(Color.black.opacity(0.4)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(echoCount == 1 ? "1 echo playing" : "\(echoCount) echoes playing")
    }

    private func echoDot(_ i: Int) -> some View {
        let lit = ((blink >> UInt64(i - 1)) & 1) == 1
        let color = UIEncoreColor.echo(i)
        return Circle()
            .fill(color.opacity(lit ? 1.0 : 0.45))
            .frame(width: 8, height: 8)
            .scaleEffect(lit ? 1.5 : 1.0)
            .shadow(color: lit ? color : Color.clear, radius: lit ? 4 : 0)
            .animation(.easeOut(duration: 0.12), value: lit)
    }

    private var powerRow: some View {
        HStack(spacing: 5) {
            ForEach(powers) { p in
                EncorePowerChipView(power: p)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(powerSummary)
    }

    private var powerSummary: String {
        var parts: [String] = []
        for p in powers {
            parts.append("\(p.kind.rawValue) level \(p.level)")
        }
        return "Power-ups: " + parts.joined(separator: ", ")
    }
}

/// Symbol of an owned power-up with its level as small dots.
@MainActor
struct EncorePowerChipView: View {
    let power: EncoreOwnedPower

    var body: some View {
        let color = UIEncoreColor.card(power.kind)
        return HStack(spacing: 2) {
            Image(systemName: power.kind.symbolName)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(color)
            VStack(spacing: 1.5) {
                ForEach(Array(1...max(1, power.level)), id: \.self) { _ in
                    Circle()
                        .fill(color)
                        .frame(width: 3, height: 3)
                }
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
        .background(Capsule(style: .continuous).fill(Color.black.opacity(0.45)))
        .overlay(Capsule(style: .continuous).strokeBorder(color.opacity(0.45), lineWidth: 1))
    }
}

/// Room for the back button, round chip, score chip and the quota track, hugging the top safe area.
@MainActor
struct EncoreHUDTopView: View {
    let round: Int
    let totalScore: Int
    let roundScore: Int
    let quota: Int
    var timeStep: Int = 0
    var highlight: Bool = false

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                // The back button is drawn here by ContentView (this HUD ignores touches).
                Color.clear
                    .frame(width: 44, height: 44)
                roundChip
                Spacer(minLength: 8)
                scoreChip
            }
            QuotaBarView(score: roundScore, quota: quota, timeStep: timeStep, highlight: highlight)
        }
    }

    private var roundChip: some View {
        let color = UIEncoreColor.echo(round)
        return HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("ROUND")
                .font(UIEncoreFont.label(11, .heavy))
                .foregroundStyle(UIEncoreColor.secondaryText)
            Text("\(round)")
                .font(UIEncoreFont.number(21, .heavy))
                .foregroundStyle(color)
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .encoreChip(tint: color)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: round)
        .accessibilityElement(children: .combine)
    }

    private var scoreChip: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("SCORE")
                .font(UIEncoreFont.label(11, .heavy))
                .foregroundStyle(UIEncoreColor.secondaryText)
            Text("\(totalScore)")
                .font(UIEncoreFont.number(21, .heavy))
                .foregroundStyle(Color.white)
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .encoreChip(tint: Color.white)
        .animation(.easeOut(duration: 0.2), value: totalScore)
        .accessibilityElement(children: .combine)
    }
}

@MainActor
struct QuotaBarView: View {
    let score: Int
    let quota: Int
    /// Round progress 0...120, for the last-two-seconds warning.
    let timeStep: Int
    /// Lit up while a hint or the tutorial points at the bar.
    let highlight: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flash: Double = 0

    init(score: Int, quota: Int, timeStep: Int = 0, highlight: Bool = false) {
        self.score = score
        self.quota = quota
        self.timeStep = timeStep
        self.highlight = highlight
    }

    private var fraction: Double {
        guard quota > 0 else { return 1.0 }
        return min(1.0, max(0.0, Double(score) / Double(quota)))
    }

    private var met: Bool {
        return score >= quota
    }

    /// The last 2 seconds (30 steps of 4 ticks) with the goal still unmet.
    private var urgent: Bool {
        return !met && timeStep >= 90
    }

    /// Toggles about four times a second while urgent (steady with Reduce Motion).
    private var pulseOn: Bool {
        return urgent && (reduceMotion || (timeStep / 3) % 2 == 0)
    }

    private var fillColor: Color {
        if urgent { return Palette.danger }
        return met ? Palette.quotaMet : Palette.quotaFill
    }

    var body: some View {
        VStack(spacing: 4) {
            track
            labels
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: fraction)
        .animation(.easeOut(duration: 0.2), value: met)
        .animation(.easeOut(duration: 0.15), value: score)
        .onChange(of: met) { _, isMet in
            if isMet && !reduceMotion {
                pulse()
            }
        }
        .animation(.easeInOut(duration: 0.18), value: pulseOn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(met ? "Round goal met, \(score) of \(quota)" : "Round goal \(score) of \(quota)")
    }

    private var track: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.45))
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                Capsule(style: .continuous)
                    .fill(LinearGradient(colors: [fillColor.opacity(0.7), fillColor],
                                         startPoint: .leading,
                                         endPoint: .trailing))
                    .frame(width: max(8, w * CGFloat(fraction)))
                    .opacity(score > 0 ? 1 : 0)
                    .shadow(color: fillColor.opacity(0.75), radius: met ? 7 : 4)
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.6 * flash))
                Capsule(style: .continuous)
                    .strokeBorder(Palette.danger.opacity(pulseOn ? 0.95 : 0.0), lineWidth: 2)
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(highlight ? 0.95 : 0.0), lineWidth: 2)
            }
        }
        .frame(height: highlight ? 12 : 8)
        .shadow(color: highlight ? Color.white.opacity(0.8) : Color.clear, radius: highlight ? 8 : 0)
        .shadow(color: pulseOn ? Palette.danger.opacity(0.9) : Color.clear, radius: pulseOn ? 8 : 0)
        .scaleEffect(x: 1.0, y: 1.0 + 0.7 * CGFloat(flash), anchor: .center)
    }

    private var leftLabel: String {
        if met { return "GOAL MET" }
        if urgent { return "NEED \(quota - score) MORE" }
        return "ROUND GOAL"
    }

    private var leftColor: Color {
        if met { return Palette.quotaMet }
        if urgent { return Palette.danger }
        return highlight ? Color.white : UIEncoreColor.secondaryText
    }

    private var labels: some View {
        HStack(spacing: 4) {
            Text(leftLabel)
                .font(UIEncoreFont.label(urgent ? 14 : 11, .heavy))
                .foregroundStyle(leftColor)
            Spacer(minLength: 4)
            if met {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Palette.quotaMet)
                    .transition(.scale.combined(with: .opacity))
            }
            Text("\(score) / \(quota)")
                .font(UIEncoreFont.number(14, .heavy))
                .foregroundStyle(met ? Palette.quotaMet : Color.white)
                .contentTransition(.numericText())
        }
        .lineLimit(1)
        .shadow(color: Color.black.opacity(0.85), radius: 2)
    }

    private func pulse() {
        flash = 1
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 40_000_000)
            withAnimation(.easeOut(duration: 0.6)) {
                flash = 0
            }
        }
    }
}

/// Combo multiplier, bottom-right above the tap pips, away from the middle.
@MainActor
struct EncoreComboView: View {
    let combo: Int
    /// Combo window left in 0...24 (Long Combo owned), or -1 to hide the drain ring.
    var fill: Int = -1

    var body: some View {
        ZStack(alignment: .trailing) {
            if combo >= 3 {
                comboLabel
                    .id(combo)
                    .transition(.asymmetric(insertion: .scale(scale: 1.7, anchor: .trailing).combined(with: .opacity),
                                            removal: .opacity))
            }
        }
        .frame(width: 140, height: 66, alignment: .bottomTrailing)
        .animation(.spring(response: 0.28, dampingFraction: 0.55), value: combo)
    }

    private var comboLabel: some View {
        let color = UIEncoreColor.combo(combo)
        let size: CGFloat = combo >= 10 ? 50 : 42
        return HStack(alignment: .bottom, spacing: 6) {
            if fill >= 0 {
                drainRing(color)
                    .padding(.bottom, 10)
            }
            VStack(alignment: .trailing, spacing: -4) {
                Text("COMBO")
                    .font(UIEncoreFont.label(11, .heavy))
                    .foregroundStyle(color.opacity(0.9))
                Text("×\(combo)")
                    .font(UIEncoreFont.number(size, .black))
                    .foregroundStyle(LinearGradient(colors: [Color.white, color],
                                                    startPoint: .top,
                                                    endPoint: .bottom))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .encoreGlow(color, radius: combo >= 8 ? 10 : 6)
    }

    /// Thin ring that drains over the combo window, so a longer window is visible.
    private func drainRing(_ color: Color) -> some View {
        let f = CGFloat(min(24, max(0, fill))) / 24.0
        return ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: f)
                .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

@MainActor
struct TapPipsView: View {
    let left: Int
    let budget: Int
    let round: Int
    /// Taps from the Extra Taps card, drawn in gold at the end of the row.
    var extra: Int = 0
    /// Lit up while a hint or the tutorial points at the pips.
    var highlight: Bool = false

    private var low: Bool {
        return left <= 2
    }

    private var liveColor: Color {
        return low ? Palette.danger : UIEncoreColor.echo(round)
    }

    var body: some View {
        HStack(spacing: 6) {
            if budget <= 20 {
                pips
            } else {
                counter
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: left)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(left == 1 ? "1 tap left" : "\(left) taps left")
    }

    private var pips: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(0, budget), id: \.self) { i in
                pip(spent: i >= left, bonus: i >= budget - extra)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(Color.black.opacity(highlight ? 0.6 : 0.35)))
        .overlay(Capsule(style: .continuous).strokeBorder(liveColor.opacity(low ? 0.5 : 0.0), lineWidth: 1))
        .overlay(Capsule(style: .continuous).strokeBorder(Color.white.opacity(highlight ? 0.95 : 0.0), lineWidth: 2))
        .shadow(color: highlight ? Color.white.opacity(0.7) : Color.clear, radius: highlight ? 8 : 0)
        .scaleEffect(highlight ? 1.12 : 1.0)
    }

    private func pip(spent: Bool, bonus: Bool) -> some View {
        let color: Color = (bonus && !low) ? Palette.gold : liveColor
        return Circle()
            .fill(spent ? Color.white.opacity(0.18) : color)
            .frame(width: 10, height: 10)
            .scaleEffect(spent ? 0.5 : 1.0)
            .shadow(color: spent ? Color.clear : color.opacity(0.85), radius: spent ? 0 : 4)
    }

    private var counter: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(left)")
                .font(UIEncoreFont.number(24, .heavy))
                .foregroundStyle(liveColor)
                .contentTransition(.numericText())
            Text("TAPS LEFT")
                .font(UIEncoreFont.label(12, .heavy))
                .foregroundStyle(UIEncoreColor.secondaryText)
        }
        .lineLimit(1)
        .encoreChip(tint: liveColor)
    }
}

@MainActor
struct TimeBarView: View {
    /// 0...120
    let step: Int

    var body: some View {
        let fraction = min(1.0, max(0.0, Double(step) / 120.0))
        let late = fraction >= 0.8
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                Rectangle()
                    .fill(late ? Palette.gold.opacity(0.85) : Color.white.opacity(0.55))
                    .frame(width: geo.size.width * CGFloat(fraction))
            }
        }
        .frame(height: 2)
        .animation(.linear(duration: 0.07), value: step)
        .accessibilityHidden(true)
    }
}

// MARK: Banner

@MainActor
struct BannerOverlay: View {
    let text: String
    /// "You 7 pts - Echoes 12 pts" and, the first time, how round 2 works.
    let lines: [String]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit: Bool = false

    init(text: String, lines: [String] = []) {
        self.text = text
        self.lines = lines
    }

    /// The N in "ENCORE ×N", 0 if the text has no number.
    private var count: Int {
        return Int(text.filter { $0.isNumber }) ?? 0
    }

    private var word: String {
        guard count > 0 else { return text }
        let stripped = text.filter { !$0.isNumber && $0 != "×" }
        let trimmed = stripped.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? text : trimmed
    }

    var body: some View {
        VStack(spacing: 12) {
            headline
            if count > 0 {
                dots
            }
            ForEach(lines.indices, id: \.self) { i in
                bannerLine(lines[i], first: i == 0)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(backdrop)
        .onAppear {
            lit = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(([text] + lines).joined(separator: ". "))
    }

    private func bannerLine(_ line: String, first: Bool) -> some View {
        Text(line)
            .font(UIEncoreFont.label(first ? 18 : 20, first ? .bold : .heavy))
            .foregroundStyle(first ? UIEncoreColor.secondaryText : Color.white)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 320)
            .shadow(color: Color.black.opacity(0.9), radius: 3)
    }

    private var headline: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(word)
                .font(UIEncoreFont.label(50, .black))
            if count > 0 {
                Text("×\(count)")
                    .font(UIEncoreFont.number(50, .black))
            }
        }
        .foregroundStyle(LinearGradient(colors: Palette.titleColors,
                                        startPoint: .leading,
                                        endPoint: .trailing))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .encoreGlow(UIEncoreColor.echo(2), radius: 12)
    }

    private var dots: some View {
        let n = max(1, min(count, 12))
        return HStack(spacing: 7) {
            ForEach(Array(1...n), id: \.self) { i in
                Circle()
                    .fill(UIEncoreColor.echo(i))
                    .frame(width: 11, height: 11)
                    .shadow(color: UIEncoreColor.echo(i).opacity(0.9), radius: 5)
                    .scaleEffect(lit ? 1.0 : 0.2)
                    .opacity(lit ? 1.0 : 0.1)
                    .animation(dotAnimation(i), value: lit)
            }
            if count > 12 {
                Text("+")
                    .font(UIEncoreFont.number(16, .heavy))
                    .foregroundStyle(UIEncoreColor.secondaryText)
            }
        }
    }

    private var backdrop: some View {
        ZStack {
            RadialGradient(colors: [Color.black.opacity(0.6), Color.black.opacity(0.0)],
                           center: .center,
                           startRadius: 10,
                           endRadius: 190)
            RadialGradient(colors: [UIEncoreColor.echo(2).opacity(0.22), Color.clear],
                           center: .center,
                           startRadius: 0,
                           endRadius: 160)
        }
        .frame(width: 440, height: lines.count > 1 ? 420 : 340)
        .allowsHitTesting(false)
    }

    private func dotAnimation(_ i: Int) -> Animation {
        if reduceMotion {
            return Animation.easeOut(duration: 0.2)
        }
        return Animation.spring(response: 0.3, dampingFraction: 0.55).delay(0.08 + 0.035 * Double(i))
    }
}

// MARK: Title

@MainActor
struct TitleOverlay: View {
    @ObservedObject var model: GameModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var soundOn: Bool = true
    @State private var hapticsOn: Bool = true
    @State private var breathe: Bool = false
    @ObservedObject private var runLog: RunLog
    /// Export file, rebuilt when the title appears and when the run count changes.
    @State private var exportURL: URL? = nil
    @State private var logStats: RunLogStats? = nil
    @State private var confirmClear: Bool = false

    init(model: GameModel) {
        self.model = model
        self._runLog = ObservedObject(wrappedValue: RunLog.shared)
    }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                EncoreOrbMotifView()
                    .frame(width: 120, height: 120)
                EncoreWordmarkView()
                EncoreHowToStepsView()
                    .padding(.top, 8)
                Spacer(minLength: 14)
                playButton
                learnButtons
                    .padding(.top, 14)
                bestChips
                    .padding(.top, 14)
                Spacer(minLength: 14)
                toggles
                playDataRow
                    .padding(.top, 12)
                FeedbackButton()
                    .font(UIEncoreFont.label(14, .semibold))
                    .tint(Color.white.opacity(0.6))
                    .padding(.top, 14)
                    .padding(.bottom, 10)
            }
        }
        .onAppear {
            soundOn = !SoundEngine.shared.isMuted
            hapticsOn = Haptics.shared.isEnabled
            refreshPlayData()
        }
        .onChange(of: runLog.runCount) { _, newCount in
            if logStats?.runs != newCount {
                refreshPlayData()
            }
        }
        .onChange(of: soundOn) { _, on in
            SoundEngine.shared.isMuted = !on
        }
        .onChange(of: hapticsOn) { _, on in
            Haptics.shared.isEnabled = on
        }
    }

    private var backdrop: some View {
        ZStack {
            Palette.background.opacity(0.88)
            RadialGradient(colors: [Palette.accent.opacity(0.22), Color.clear],
                           center: UnitPoint(x: 0.5, y: 0.25),
                           startRadius: 0,
                           endRadius: 320)
            RadialGradient(colors: [UIEncoreColor.echo(2).opacity(0.14), Color.clear],
                           center: UnitPoint(x: 0.5, y: 1.0),
                           startRadius: 0,
                           endRadius: 300)
        }
        .ignoresSafeArea()
    }

    /// "Tutorial" (the guided walkthrough) and "How to play" (hints back on, then a run).
    private var learnButtons: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.shared.select()
                model.startTutorial()
            } label: {
                Label("Tutorial", systemImage: "graduationcap.fill")
            }
            .buttonStyle(EncoreGhostButtonStyle())
            Button {
                Haptics.shared.select()
                model.startHowToPlay()
            } label: {
                Label("How to play", systemImage: "lightbulb.fill")
            }
            .buttonStyle(EncoreGhostButtonStyle())
        }
        .padding(.horizontal, 16)
    }

    private var playButton: some View {
        Button {
            model.playTapped()
        } label: {
            Label("Play", systemImage: "play.fill")
        }
        .buttonStyle(EncorePrimaryButtonStyle(fontSize: 34, height: 80, maxWidth: 270))
        .scaleEffect(breathe ? 1.035 : 1.0)
        .animation(breatheAnimation, value: breathe)
        .padding(.horizontal, 32)
        .onAppear {
            if !reduceMotion {
                breathe = true
            }
        }
    }

    private var breatheAnimation: Animation? {
        if reduceMotion {
            return nil
        }
        return Animation.easeInOut(duration: 1.4).repeatForever(autoreverses: true)
    }

    @ViewBuilder
    private var bestChips: some View {
        if model.bestScore > 0 || model.bestRound > 0 {
            HStack(spacing: 10) {
                EncoreStatChipView(symbol: "trophy.fill",
                                   title: "BEST",
                                   value: "\(model.bestScore)",
                                   tint: Palette.gold)
                EncoreStatChipView(symbol: "flag.fill",
                                   title: "ROUND",
                                   value: "\(model.bestRound)",
                                   tint: Palette.accent)
            }
            .padding(.horizontal, 16)
        }
    }

    private var toggles: some View {
        HStack(spacing: 32) {
            EncoreIconToggleView(isOn: $soundOn,
                                 onSymbol: "speaker.wave.2.fill",
                                 offSymbol: "speaker.slash.fill",
                                 title: "Sound")
            EncoreIconToggleView(isOn: $hapticsOn,
                                 onSymbol: "hand.tap.fill",
                                 offSymbol: "hand.raised.slash.fill",
                                 title: "Haptics")
        }
    }

    // MARK: Play data (local run log)

    /// Loads the log, then rebuilds the stats and the export file. Never called from `body`.
    private func refreshPlayData() {
        RunLog.shared.prepare()
        logStats = RunLog.shared.stats()
        exportURL = RunLog.shared.exportFileURL()
    }

    private var runCountText: String {
        let n = runLog.runCount
        return n == 1 ? "1 run logged" : "\(n) runs logged"
    }

    /// "Play data · N runs logged · Export · Clear", plus two quick stats once there is enough data.
    private var playDataRow: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(UIEncoreColor.faintText)
                    .accessibilityHidden(true)
                Text("Play data")
                    .font(UIEncoreFont.label(12, .heavy))
                    .foregroundStyle(UIEncoreColor.secondaryText)
                Text(runCountText)
                    .font(UIEncoreFont.label(12, .semibold))
                    .foregroundStyle(UIEncoreColor.faintText)
                if runLog.runCount > 0 {
                    if let url = exportURL {
                        ShareLink(item: url) {
                            Text("Export")
                                .font(UIEncoreFont.label(12, .bold))
                                .foregroundStyle(Palette.accent.opacity(0.85))
                        }
                    }
                    Button {
                        confirmClear = true
                    } label: {
                        Text("Clear")
                            .font(UIEncoreFont.label(12, .bold))
                            .foregroundStyle(UIEncoreColor.faintText)
                    }
                    .buttonStyle(.plain)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            if let stats = logStats, stats.realRuns >= 3 {
                Text(quickStatsText(stats))
                    .font(UIEncoreFont.label(11, .semibold))
                    .foregroundStyle(UIEncoreColor.faintText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 16)
        .confirmationDialog("Clear play data?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear play data", role: .destructive) {
                RunLog.shared.clear()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes the run log stored on this phone. It cannot be undone.")
        }
    }

    private func quickStatsText(_ stats: RunLogStats) -> String {
        let m = stats.medianRound
        let median: String = m == m.rounded() ? "\(Int(m))" : String(format: "%.1f", m)
        var quick: String = "-"
        if let p = stats.quickRestartPercent {
            quick = "\(p)%"
        }
        return "Median round reached: \(median) · Quick restarts: \(quick)"
    }
}

/// "Encore" with a trail of fading offset copies, like the app icon.
@MainActor
struct EncoreWordmarkView: View {
    var body: some View {
        ZStack {
            echoCopy(3)
            echoCopy(2)
            echoCopy(1)
            mainWord
        }
        .padding(.horizontal, 28)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Encore")
        .accessibilityAddTraits(.isHeader)
    }

    private func echoCopy(_ index: Int) -> some View {
        let opacity = 0.42 - 0.11 * Double(index)
        return Text("Encore")
            .font(UIEncoreFont.label(78, .black))
            .foregroundStyle(UIEncoreColor.echo(2).opacity(opacity))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .offset(x: -7 * CGFloat(index), y: 5 * CGFloat(index))
    }

    private var mainWord: some View {
        Text("Encore")
            .font(UIEncoreFont.label(78, .black))
            .foregroundStyle(LinearGradient(colors: Palette.titleColors,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .encoreGlow(Palette.accent, radius: 10)
    }
}

/// Three tiny numbered steps: tap, echoes, goal and power-ups.
@MainActor
struct EncoreHowToStepsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            step(1, symbol: "hand.tap.fill", text: "Tap the orbs.", color: UIEncoreColor.echo(1))
            step(2, symbol: "arrow.triangle.2.circlepath", text: "Each round replays as an echo.", color: UIEncoreColor.echo(2))
            step(3, symbol: "flag.fill", text: "Beat the round goal, pick power-ups.", color: Palette.quotaMet)
        }
        .padding(.horizontal, 30)
        .accessibilityElement(children: .combine)
    }

    private func step(_ n: Int, symbol: String, text: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Text("\(n)")
                .font(UIEncoreFont.number(14, .black))
                .foregroundStyle(Palette.background)
                .frame(width: 22, height: 22)
                .background(Circle().fill(color))
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 22)
            Text(text)
                .font(UIEncoreFont.label(16, .semibold))
                .foregroundStyle(Color.white.opacity(0.88))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }
}

/// A cyan orb with a pink ring and echo rings rippling out of it.
@MainActor
struct EncoreOrbMotifView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var go: Bool = false

    init() {}

    var body: some View {
        ZStack {
            ring(0)
            ring(1)
            ring(2)
            Circle()
                .strokeBorder(UIEncoreColor.echo(2), lineWidth: 4)
                .frame(width: 84, height: 84)
                .encoreGlow(UIEncoreColor.echo(2), radius: 6)
            orb
        }
        .onAppear {
            if !reduceMotion {
                go = true
            }
        }
        .accessibilityHidden(true)
    }

    private var orb: some View {
        Circle()
            .fill(RadialGradient(colors: [Color.white, Palette.accent, Palette.accent.opacity(0.65)],
                                 center: UnitPoint(x: 0.38, y: 0.32),
                                 startRadius: 1,
                                 endRadius: 42))
            .frame(width: 62, height: 62)
            .encoreGlow(Palette.accent, radius: 14)
            .scaleEffect(reduceMotion ? 1.0 : (go ? 1.05 : 0.96))
            .animation(Animation.easeInOut(duration: 1.35).repeatForever(autoreverses: true), value: go)
    }

    private func ring(_ i: Int) -> some View {
        let colors: [Color] = [UIEncoreColor.echo(2), UIEncoreColor.echo(5), UIEncoreColor.echo(1)]
        let color = colors[i % colors.count]
        let restScale: CGFloat = 1.3 + 0.32 * CGFloat(i)
        let restOpacity: Double = 0.5 - 0.15 * Double(i)
        let scale: CGFloat = reduceMotion ? restScale : (go ? 1.75 : 1.0)
        let opacity: Double = reduceMotion ? restOpacity : (go ? 0.0 : 0.8)
        return Circle()
            .stroke(color, lineWidth: 2.5)
            .frame(width: 84, height: 84)
            .scaleEffect(scale)
            .opacity(opacity)
            .animation(Animation.easeOut(duration: 2.7).repeatForever(autoreverses: false).delay(0.9 * Double(i)),
                       value: go)
    }
}

/// Small chip showing an icon, a label and a number.
@MainActor
struct EncoreStatChipView: View {
    let symbol: String
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
            Text(title)
                .font(UIEncoreFont.label(12, .heavy))
                .foregroundStyle(UIEncoreColor.secondaryText)
            Text(value)
                .font(UIEncoreFont.number(18, .heavy))
                .foregroundStyle(Color.white)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .encoreChip(tint: tint)
        .accessibilityElement(children: .combine)
    }
}

/// Round icon button with a clear on/off state and a caption under it.
@MainActor
struct EncoreIconToggleView: View {
    @Binding var isOn: Bool
    let onSymbol: String
    let offSymbol: String
    let title: String

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            VStack(spacing: 6) {
                iconDisc
                Text(isOn ? "\(title) on" : "\(title) off")
                    .font(UIEncoreFont.label(12, .bold))
                    .foregroundStyle(isOn ? UIEncoreColor.secondaryText : UIEncoreColor.faintText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(minWidth: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(EncoreCardButtonStyle())
        .animation(.easeOut(duration: 0.18), value: isOn)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
    }

    private var iconDisc: some View {
        ZStack {
            Circle()
                .fill(isOn ? Palette.accent.opacity(0.2) : Color.white.opacity(0.06))
            Circle()
                .strokeBorder(isOn ? Palette.accent.opacity(0.9) : Color.white.opacity(0.22), lineWidth: 1.5)
            Image(systemName: isOn ? onSymbol : offSymbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(isOn ? Palette.accent : Color.white.opacity(0.45))
                .symbolEffect(.bounce, value: isOn)
        }
        .frame(width: 54, height: 54)
        .shadow(color: isOn ? Palette.accent.opacity(0.5) : Color.clear, radius: 8)
    }
}

// MARK: Card pick

@MainActor
struct CardPickOverlay: View {
    let cards: [Card]
    /// The round just cleared, for the heading; 0 hides it.
    let round: Int
    /// First pick ever: add "These are upgrades, not game modes."
    let firstTime: Bool
    /// Tutorial text shown above the cards.
    let coachText: String?
    let onPick: (Card) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool = false

    init(cards: [Card], round: Int = 0, firstTime: Bool = false, coachText: String? = nil,
         onPick: @escaping (Card) -> Void) {
        self.cards = cards
        self.round = round
        self.firstTime = firstTime
        self.coachText = coachText
        self.onPick = onPick
    }

    var body: some View {
        ZStack {
            backdrop
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    content
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
            }
        }
        .onAppear {
            shown = true
        }
    }

    private var content: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 52)
            if let text = coachText {
                coachBox(text)
            }
            heading
            ForEach(cards.indices, id: \.self) { i in
                cardButton(cards[i], index: i)
            }
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 18)
    }

    private func coachBox(_ text: String) -> some View {
        Text(text)
            .font(UIEncoreFont.label(18, .bold))
            .foregroundStyle(Color.white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(14)
            .frame(maxWidth: .infinity)
            .encoreCardBackground(accent: Palette.gold, cornerRadius: 18)
            .opacity(shown ? 1.0 : 0.0)
            .animation(.easeOut(duration: 0.25), value: shown)
    }

    private var backdrop: some View {
        ZStack {
            Color.black.opacity(0.74)
            RadialGradient(colors: [Palette.quotaMet.opacity(0.14), Color.clear],
                           center: UnitPoint(x: 0.5, y: 0.15),
                           startRadius: 0,
                           endRadius: 300)
        }
        .ignoresSafeArea()
    }

    private var heading: some View {
        VStack(spacing: 4) {
            if round > 0 {
                Text("ROUND \(round) CLEARED")
                    .tracking(1.5)
                    .font(UIEncoreFont.label(13, .heavy))
                    .foregroundStyle(Palette.quotaMet)
            }
            Text("Choose a power-up")
                .font(UIEncoreFont.label(30, .black))
                .foregroundStyle(Color.white)
            Text("It lasts for the rest of this run.")
                .font(UIEncoreFont.label(15, .semibold))
                .foregroundStyle(UIEncoreColor.secondaryText)
            if firstTime {
                Text("These are upgrades, not game modes.")
                    .font(UIEncoreFont.label(16, .heavy))
                    .foregroundStyle(Palette.gold)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .padding(.bottom, 6)
        .opacity(shown ? 1.0 : 0.0)
        .animation(.easeOut(duration: 0.25), value: shown)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func cardButton(_ card: Card, index: Int) -> some View {
        return Button {
            onPick(card)
        } label: {
            CardFaceView(card: card)
        }
        .buttonStyle(EncoreCardButtonStyle())
        .offset(y: shown ? 0 : 80)
        .opacity(shown ? 1.0 : 0.0)
        .animation(entryAnimation(index), value: shown)
    }

    private func entryAnimation(_ index: Int) -> Animation {
        if reduceMotion {
            return Animation.easeOut(duration: 0.2)
        }
        return Animation.spring(response: 0.45, dampingFraction: 0.72).delay(0.06 + 0.08 * Double(index))
    }
}

@MainActor
struct CardFaceView: View {
    let card: Card

    private var accent: Color {
        return UIEncoreColor.card(card.kind)
    }

    private var maxLevel: Int {
        return max(1, Tuning.maxLevel(card.kind))
    }

    var body: some View {
        HStack(spacing: 14) {
            icon
            VStack(alignment: .leading, spacing: 5) {
                categoryChip
                titleRow
                Text(card.detail)
                    .font(UIEncoreFont.label(15, .medium))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                EncoreLevelPipsView(level: card.level, maxLevel: maxLevel, color: accent)
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
        .encoreCardBackground(accent: accent)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var icon: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [accent.opacity(0.45), accent.opacity(0.06)],
                                     center: .center,
                                     startRadius: 2,
                                     endRadius: 34))
            Circle()
                .strokeBorder(accent.opacity(0.7), lineWidth: 1.5)
            EncoreCardArtView(kind: card.kind, level: card.level, accent: accent)
        }
        .frame(width: 66, height: 66)
        .accessibilityHidden(true)
    }

    private var categoryChip: some View {
        Text(card.kind.category.tag)
            .tracking(1.2)
            .font(UIEncoreFont.label(10, .heavy))
            .foregroundStyle(accent)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule(style: .continuous).fill(accent.opacity(0.16)))
            .overlay(Capsule(style: .continuous).strokeBorder(accent.opacity(0.5), lineWidth: 1))
    }

    private var titleRow: some View {
        HStack(spacing: 8) {
            Image(systemName: card.symbol)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(accent)
            Text(card.title)
                .font(UIEncoreFont.label(22, .heavy))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            Text(card.level <= 1 ? "NEW" : "LEVEL \(card.level)")
                .font(UIEncoreFont.label(11, .heavy))
                .foregroundStyle(card.level <= 1 ? Palette.background : accent)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule(style: .continuous).fill(card.level <= 1 ? Palette.quotaMet : accent.opacity(0.16)))
        }
    }
}

/// Filled bars up to the level this card brings you to, empty up to the maximum.
@MainActor
struct EncoreLevelPipsView: View {
    let level: Int
    let maxLevel: Int
    let color: Color

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(1...max(1, maxLevel)), id: \.self) { i in
                Capsule(style: .continuous)
                    .fill(i <= level ? color : Color.white.opacity(0.14))
                    .frame(width: 18, height: 5)
                    .shadow(color: i == level ? color.opacity(0.8) : Color.clear, radius: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Level \(level) of \(maxLevel)")
    }
}

// MARK: Game over

@MainActor
struct GameOverOverlay: View {
    let info: EncoreGameOverInfo
    let onPlayAgain: () -> Void
    let onTitle: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownScore: Int = 0
    @State private var appeared: Bool = false

    init(info: EncoreGameOverInfo, onPlayAgain: @escaping () -> Void, onTitle: @escaping () -> Void) {
        self.info = info
        self.onPlayAgain = onPlayAgain
        self.onTitle = onTitle
    }

    /// The "if only" line split at its " - " separators: the first part leads.
    private var ifOnlyParts: [String] {
        return info.ifOnly.components(separatedBy: " - ").filter { !$0.isEmpty }
    }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                header
                scoreText
                statsRow
                    .padding(.top, 8)
                if !info.reason.isEmpty || !ifOnlyParts.isEmpty {
                    ifOnlyCard
                        .padding(.top, 22)
                }
                Spacer(minLength: 16)
                buttons
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .task {
            await countUp()
        }
    }

    private var backdrop: some View {
        ZStack {
            Color.black.opacity(0.78)
            RadialGradient(colors: [Palette.accent.opacity(0.16), Color.clear],
                           center: UnitPoint(x: 0.5, y: 0.25),
                           startRadius: 0,
                           endRadius: 300)
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(spacing: 12) {
            if info.isNewBest {
                newBestBadge
            }
            Text("FINAL SCORE")
                .tracking(2)
                .font(UIEncoreFont.label(14, .heavy))
                .foregroundStyle(UIEncoreColor.faintText)
        }
    }

    private var newBestBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "crown.fill")
            Text("NEW BEST")
                .tracking(1.5)
        }
        .font(UIEncoreFont.label(16, .black))
        .foregroundStyle(Palette.background)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(LinearGradient(colors: [Palette.gold, UIEncoreColor.echo(4)],
                                                                    startPoint: .leading,
                                                                    endPoint: .trailing)))
        .encoreGlow(Palette.gold, radius: 10)
        .scaleEffect(appeared ? 1.0 : 0.4)
        .rotationEffect(.degrees(appeared ? -3 : -12))
        .opacity(appeared ? 1.0 : 0.0)
        .animation(popAnimation(delay: 0.35), value: appeared)
    }

    private var scoreText: some View {
        Text("\(shownScore)")
            .font(UIEncoreFont.number(88, .black))
            .foregroundStyle(LinearGradient(colors: [Color.white, Palette.accent],
                                            startPoint: .top,
                                            endPoint: .bottom))
            .contentTransition(.numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .encoreGlow(Palette.accent, radius: 10)
            .accessibilityLabel("Score \(info.score)")
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            EncoreStatChipView(symbol: "flag.fill",
                               title: "ROUND",
                               value: "\(info.round)",
                               tint: Palette.accent)
            EncoreStatChipView(symbol: "trophy.fill",
                               title: "BEST",
                               value: "\(info.best)",
                               tint: Palette.gold)
        }
    }

    private var ifOnlyCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "arrow.counterclockwise.circle.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Palette.danger)
                .encoreGlow(Palette.danger, radius: 6)
                .accessibilityHidden(true)
            ifOnlyText
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .encoreCardBackground(accent: Palette.danger, cornerRadius: 20)
        .offset(y: appeared ? 0 : 24)
        .opacity(appeared ? 1.0 : 0.0)
        .animation(popAnimation(delay: 0.2), value: appeared)
        .accessibilityElement(children: .combine)
    }

    /// The plain reason first, then the "if only" detail, then one tip.
    private var ifOnlyText: some View {
        let rest = ifOnlyParts.joined(separator: "  ·  ")
        return VStack(alignment: .leading, spacing: 5) {
            Text("RUN OVER")
                .tracking(1.5)
                .font(UIEncoreFont.label(12, .heavy))
                .foregroundStyle(Palette.danger)
            Text(info.reason)
                .font(UIEncoreFont.label(20, .heavy))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            if !rest.isEmpty {
                Text("If only: " + rest)
                    .font(UIEncoreFont.label(15, .semibold))
                    .foregroundStyle(UIEncoreColor.secondaryText)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !info.tip.isEmpty {
                Text(info.tip)
                    .font(UIEncoreFont.label(15, .bold))
                    .foregroundStyle(Palette.gold)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            Button {
                onPlayAgain()
            } label: {
                Label("Play Again", systemImage: "arrow.clockwise")
            }
            .buttonStyle(EncorePrimaryButtonStyle(fontSize: 30, height: 80, maxWidth: 320))
            Button {
                onTitle()
            } label: {
                Label("Back to title", systemImage: "house.fill")
            }
            .buttonStyle(EncoreGhostButtonStyle())
        }
    }

    private func popAnimation(delay: Double) -> Animation {
        if reduceMotion {
            return Animation.easeOut(duration: 0.2)
        }
        return Animation.spring(response: 0.5, dampingFraction: 0.55).delay(delay)
    }

    /// Rolls the score up from zero; jumps straight there with Reduce Motion.
    private func countUp() async {
        appeared = true
        let target = info.score
        if reduceMotion || target <= 0 {
            shownScore = target
            return
        }
        let steps = 18
        for s in 1...steps {
            try? await Task.sleep(nanoseconds: 33_000_000)
            if Task.isCancelled {
                shownScore = target
                return
            }
            let t = Double(s) / Double(steps)
            let eased = 1.0 - (1.0 - t) * (1.0 - t) * (1.0 - t)
            let value = s == steps ? target : Int(Double(target) * eased)
            withAnimation(.easeOut(duration: 0.08)) {
                shownScore = value
            }
        }
    }
}

// MARK: Card art

/// Tiny looping picture of what a card does, drawn in a Canvas. Still with Reduce Motion.
@MainActor
struct EncoreCardArtView: View {
    let kind: CardKind
    let level: Int
    let accent: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(kind: CardKind, level: Int, accent: Color) {
        self.kind = kind
        self.level = level
        self.accent = accent
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let phase: Double = reduceMotion ? EncoreCardArt.stillPhase(kind) : EncoreCardArt.phase(timeline.date)
                EncoreCardArt.draw(kind, level: level, phase: phase, accent: accent, in: &context, size: size)
            }
        }
        .frame(width: 56, height: 56)
        .accessibilityHidden(true)
    }
}

/// Drawing for EncoreCardArtView: 3-6 simple shapes per card.
enum EncoreCardArt {
    static let period: Double = 1.6

    static func phase(_ date: Date) -> Double {
        let t: Double = date.timeIntervalSinceReferenceDate
        return t.truncatingRemainder(dividingBy: period) / period
    }

    /// A frame that shows the effect when Reduce Motion stops the loop.
    static func stillPhase(_ kind: CardKind) -> Double {
        switch kind {
        case .blast, .aftershock: return 0.55
        case .splitter: return 0.9
        case .longCombo: return 0.35
        case .wideEchoes: return 0.7
        case .golden, .extraTaps, .echoGain, .liveGain: return 0.25
        }
    }

    static func draw(_ kind: CardKind, level: Int, phase p: Double, accent: Color,
                     in ctx: inout GraphicsContext, size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let wave: Double = 0.5 + 0.5 * sin(2.0 * Double.pi * p)
        switch kind {
        case .blast:
            // A tapped orb bursts; the ring catches two neighbours.
            let r = CGFloat(4.0 + 24.0 * p)
            let fade: Double = r < 15 ? 1.0 : max(0.0, 1.0 - Double(r - 15) / 8.0)
            dot(&ctx, CGPoint(x: c.x - 17, y: c.y + 8), 5, Color.white.opacity(0.8 * fade))
            dot(&ctx, CGPoint(x: c.x + 17, y: c.y - 6), 5, Color.white.opacity(0.8 * fade))
            dot(&ctx, c, 6, accent.opacity(max(0.15, 1.0 - p * 2.5)))
            ring(&ctx, c, r, accent.opacity(1.0 - p), 2.5)
        case .aftershock:
            // One ring sets off a second ring.
            let left = CGPoint(x: c.x - 12, y: c.y + 4)
            let right = CGPoint(x: c.x + 12, y: c.y - 4)
            let a: Double = min(1.0, p * 2.0)
            dot(&ctx, left, 5, accent.opacity(max(0.2, 1.0 - a)))
            dot(&ctx, right, 5, Color.white.opacity(p < 0.45 ? 0.85 : 0.2))
            ring(&ctx, left, CGFloat(4.0 + 18.0 * a), accent.opacity(1.0 - a), 2.5)
            if p > 0.45 {
                let q: Double = (p - 0.45) / 0.55
                ring(&ctx, right, CGFloat(4.0 + 18.0 * q), Color.white.opacity(1.0 - q), 2.5)
            }
        case .splitter:
            // One circle becomes two (three at level 2).
            if p < 0.35 {
                dot(&ctx, c, 10, accent)
            } else {
                let e: Double = min(1.0, (p - 0.35) / 0.3)
                let ease: Double = 1.0 - (1.0 - e) * (1.0 - e)
                let n: Int = level >= 2 ? 3 : 2
                for i in 0..<n {
                    let f: Double = Double(i) / Double(n - 1)
                    let x = c.x + CGFloat((f * 2.0 - 1.0) * 16.0 * ease)
                    let y = c.y - CGFloat(9.0 * sin(Double.pi * e))
                    dot(&ctx, CGPoint(x: x, y: y), 6, accent)
                }
            }
        case .golden:
            // A gold dot twinkling among grey ones.
            let greys: [CGPoint] = [CGPoint(x: c.x - 18, y: c.y - 12), CGPoint(x: c.x + 17, y: c.y - 14),
                                    CGPoint(x: c.x - 15, y: c.y + 15), CGPoint(x: c.x + 18, y: c.y + 12)]
            for g in greys {
                dot(&ctx, g, 4.5, Color.white.opacity(0.35))
            }
            dot(&ctx, c, CGFloat(7.0 + 1.5 * wave), Palette.gold)
            ring(&ctx, c, CGFloat(10.0 + 4.0 * wave), Palette.gold.opacity(0.25 + 0.5 * wave), 1.5)
        case .extraTaps:
            // Tap pips, the last two gold, with the number of extra taps.
            for i in 0..<5 {
                let x = c.x + CGFloat(i - 2) * 9
                let bonus: Bool = i >= 3
                let r: CGFloat = bonus ? CGFloat(3.5 + 1.2 * wave) : 3.5
                dot(&ctx, CGPoint(x: x, y: c.y + 10), r, bonus ? Palette.gold : Color.white.opacity(0.7))
            }
            label(&ctx, "+\(Tuning.extraTapsPerLevel)", CGPoint(x: c.x + 13, y: c.y - 8), Palette.gold, 15)
        case .echoGain:
            // A ghost ring with its multiplier.
            ctx.stroke(circle(c, 15), with: .color(accent.opacity(0.4 + 0.5 * wave)),
                       style: StrokeStyle(lineWidth: 2.5, dash: [4, 3]))
            label(&ctx, "×\(Tuning.echoGainText(level: level))", c, Color.white, 13)
        case .liveGain:
            // Your (gold) tap ring with its multiplier.
            ring(&ctx, c, CGFloat(13.0 + 4.0 * wave), Palette.gold.opacity(0.9), 2.5)
            label(&ctx, "×\(Tuning.liveGain(level: level))", c, Palette.gold, 15)
        case .wideEchoes:
            // Safety Net: an orb falls to the floor and is caught there with a ring.
            let floorY: CGFloat = c.y + 18
            var floorLine = Path()
            floorLine.move(to: CGPoint(x: c.x - 22, y: floorY))
            floorLine.addLine(to: CGPoint(x: c.x + 22, y: floorY))
            ctx.stroke(floorLine, with: .color(accent.opacity(0.8)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            if p < 0.6 {
                let fall: Double = p / 0.6
                dot(&ctx, CGPoint(x: c.x, y: c.y - 20 + CGFloat(34.0 * fall)), 5, Color.white.opacity(0.85))
            } else {
                let q: Double = (p - 0.6) / 0.4
                ring(&ctx, CGPoint(x: c.x, y: floorY - 4), CGFloat(5.0 + 12.0 * q), accent.opacity(1.0 - q), 2.5)
            }
        case .longCombo:
            // A clock arc draining slowly.
            ring(&ctx, c, 18, Color.white.opacity(0.15), 3)
            var arc = Path()
            arc.addArc(center: c, radius: 18, startAngle: .degrees(-90),
                       endAngle: .degrees(-90.0 + 360.0 * (1.0 - p)), clockwise: false)
            ctx.stroke(arc, with: .color(accent), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            label(&ctx, "×", c, accent, 14)
        }
    }

    static func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
        return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    static func dot(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ color: Color) {
        ctx.fill(circle(c, r), with: .color(color))
    }

    static func ring(_ ctx: inout GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ color: Color, _ width: CGFloat) {
        ctx.stroke(circle(c, r), with: .color(color), lineWidth: width)
    }

    static func label(_ ctx: inout GraphicsContext, _ text: String, _ at: CGPoint, _ color: Color, _ size: CGFloat) {
        let t = Text(text)
            .font(.system(size: size, weight: .black, design: .rounded))
            .foregroundColor(color)
        ctx.draw(t, at: at, anchor: .center)
    }
}

// MARK: Tutorial coach marks

/// Dims the field (drawn under the HUD) with a hole around a focused spot.
@MainActor
struct EncoreCoachScrimView: View {
    let mark: EncoreCoachMark

    private var spot: CGPoint? {
        if case .point(let p, _) = mark.focus { return p }
        return nil
    }

    private var radius: CGFloat {
        if case .point(_, let r) = mark.focus { return r }
        return 0
    }

    private var dim: Double {
        return mark.focus == .centered ? 0.7 : 0.55
    }

    var body: some View {
        ZStack {
            Color.black.opacity(dim)
            if let p = spot {
                Circle()
                    .frame(width: radius * 2 + 14, height: radius * 2 + 14)
                    .position(p)
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// The coach card: a ring on the target, an arrow, one sentence, and "Got it" (or the tap hint).
@MainActor
struct EncoreCoachOverlay: View {
    let mark: EncoreCoachMark
    let onConfirm: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse: Bool = false

    init(mark: EncoreCoachMark, onConfirm: @escaping () -> Void) {
        self.mark = mark
        self.onConfirm = onConfirm
    }

    private var spot: CGPoint? {
        if case .point(let p, _) = mark.focus { return p }
        return nil
    }

    private var radius: CGFloat {
        if case .point(_, let r) = mark.focus { return r }
        return 0
    }

    private var ringColor: Color {
        return mark.ringLayer > 0 ? UIEncoreColor.echo(mark.ringLayer) : Color.white
    }

    private var accent: Color {
        return mark.ringLayer > 0 ? UIEncoreColor.echo(mark.ringLayer) : Palette.accent
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ringLayer
                placedCard(geo)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            if !reduceMotion {
                pulse = true
            }
        }
    }

    @ViewBuilder
    private var ringLayer: some View {
        if let p = spot {
            Circle()
                .stroke(ringColor, lineWidth: 4)
                .frame(width: radius * 2 + 10, height: radius * 2 + 10)
                .shadow(color: ringColor.opacity(0.9), radius: 8)
                .scaleEffect(pulse ? 1.12 : 1.0)
                .animation(reduceMotion ? nil : Animation.easeInOut(duration: 0.7).repeatForever(autoreverses: true),
                           value: pulse)
                .position(p)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func placedCard(_ geo: GeometryProxy) -> some View {
        let h: CGFloat = geo.size.height
        let top: CGFloat = max(geo.safeAreaInsets.top, 20)
        let bottom: CGFloat = max(geo.safeAreaInsets.bottom, 12)
        switch mark.focus {
        case .centered:
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                card(arrowUp: false, arrowDown: false)
                Spacer(minLength: 0)
            }
        case .quotaBar:
            VStack(spacing: 0) {
                Color.clear.frame(height: top + 128)
                card(arrowUp: true, arrowDown: false)
                Spacer(minLength: 0)
            }
        case .pips:
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                card(arrowUp: false, arrowDown: true)
                Color.clear.frame(height: bottom + 50)
            }
        case .point(let p, let r):
            if p.y > h * 0.5 {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    card(arrowUp: false, arrowDown: true)
                    Color.clear.frame(height: max(0, h - p.y + r + 14))
                }
            } else {
                VStack(spacing: 0) {
                    Color.clear.frame(height: max(0, p.y + r + 14))
                    card(arrowUp: true, arrowDown: false)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func card(arrowUp: Bool, arrowDown: Bool) -> some View {
        VStack(spacing: 6) {
            if arrowUp {
                arrow("arrowtriangle.up.fill")
            }
            VStack(spacing: 12) {
                Text(mark.text)
                    .font(UIEncoreFont.label(22, .heavy))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                actionRow
            }
            .padding(18)
            .frame(maxWidth: 340)
            .encoreCardBackground(accent: accent, cornerRadius: 22)
            if arrowDown {
                arrow("arrowtriangle.down.fill")
            }
        }
        .padding(.horizontal, 20)
    }

    private func arrow(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(ringColor)
            .shadow(color: Color.black.opacity(0.8), radius: 3)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var actionRow: some View {
        switch mark.action {
        case .tapTarget:
            Label("Tap the highlighted orb", systemImage: "hand.tap.fill")
                .font(UIEncoreFont.label(15, .bold))
                .foregroundStyle(accent)
        case .gotIt:
            confirmButton("Got it")
        case .tryAgain:
            confirmButton("Try again")
        case .play:
            confirmButton("Play")
        }
    }

    private func confirmButton(_ title: String) -> some View {
        Button {
            Haptics.shared.select()
            onConfirm()
        } label: {
            Text(title)
        }
        .buttonStyle(EncorePrimaryButtonStyle(fontSize: 22, height: 54, maxWidth: 220))
    }
}

// MARK: Pause

/// Small chevron chip at the top-left of the HUD; opens the pause card.
@MainActor
struct EncoreBackButtonView: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.5))
                Circle()
                    .strokeBorder(Color.white.opacity(0.3), lineWidth: 1)
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.9))
            }
            .frame(width: 38, height: 38)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EncoreCardButtonStyle())
        .accessibilityLabel("Pause")
    }
}

@MainActor
struct EncorePauseOverlay: View {
    let tutorial: Bool
    let onResume: () -> Void
    let onRestart: () -> Void
    let onSkipTutorial: () -> Void
    let onTitle: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Text("Paused")
                    .font(UIEncoreFont.label(40, .black))
                    .foregroundStyle(Color.white)
                    .accessibilityAddTraits(.isHeader)
                Button {
                    onResume()
                } label: {
                    Label("Resume", systemImage: "play.fill")
                }
                .buttonStyle(EncorePrimaryButtonStyle(fontSize: 26, height: 64, maxWidth: 260))
                secondButton
                Button {
                    onTitle()
                } label: {
                    Label("Back to title", systemImage: "house.fill")
                }
                .buttonStyle(EncoreGhostButtonStyle())
            }
            .padding(26)
            .frame(maxWidth: 330)
            .encoreCardBackground(accent: Palette.accent)
            .padding(.horizontal, 24)
        }
    }

    @ViewBuilder
    private var secondButton: some View {
        if tutorial {
            Button {
                onSkipTutorial()
            } label: {
                Label("Skip tutorial", systemImage: "forward.end.fill")
            }
            .buttonStyle(EncoreGhostButtonStyle())
        } else {
            Button {
                onRestart()
            } label: {
                Label("Restart run", systemImage: "arrow.clockwise")
            }
            .buttonStyle(EncoreGhostButtonStyle())
        }
    }
}
