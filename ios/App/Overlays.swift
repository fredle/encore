import SwiftUI

// Every SwiftUI screen drawn over the SpriteKit field. Shared fonts, colours,
// button styles and modifiers live in UIStyle.swift.

// MARK: HUD

@MainActor
struct HUDView: View {
    @ObservedObject var hud: EncoreHUD

    var body: some View {
        let v = hud.values
        VStack(spacing: 0) {
            EncoreHUDTopView(round: v.round,
                             totalScore: v.totalScore,
                             roundScore: v.roundScore,
                             quota: v.quota)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 0) {
                Spacer(minLength: 0)
                EncoreComboView(combo: v.combo)
            }
            .padding(.bottom, 6)
            TapPipsView(left: v.tapsLeft, budget: v.tapBudget, round: v.round)
                .padding(.bottom, 8)
            TimeBarView(step: v.timeStep)
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }
}

/// Round chip, score chip and the quota track, hugging the top safe area.
@MainActor
struct EncoreHUDTopView: View {
    let round: Int
    let totalScore: Int
    let roundScore: Int
    let quota: Int

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                roundChip
                Spacer(minLength: 8)
                scoreChip
            }
            QuotaBarView(score: roundScore, quota: quota)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flash: Double = 0

    init(score: Int, quota: Int) {
        self.score = score
        self.quota = quota
    }

    private var fraction: Double {
        guard quota > 0 else { return 1.0 }
        return min(1.0, max(0.0, Double(score) / Double(quota)))
    }

    private var met: Bool {
        return score >= quota
    }

    private var fillColor: Color {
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
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Round score \(score) of \(quota)")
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
            }
        }
        .frame(height: 8)
        .scaleEffect(x: 1.0, y: 1.0 + 0.7 * CGFloat(flash), anchor: .center)
    }

    private var labels: some View {
        HStack(spacing: 4) {
            Text(met ? "QUOTA MET" : "QUOTA")
                .font(UIEncoreFont.label(10, .heavy))
                .foregroundStyle(met ? Palette.quotaMet : UIEncoreColor.faintText)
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
        return VStack(alignment: .trailing, spacing: -4) {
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
        .encoreGlow(color, radius: combo >= 8 ? 10 : 6)
    }
}

@MainActor
struct TapPipsView: View {
    let left: Int
    let budget: Int
    let round: Int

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
                pip(spent: i >= left)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(Color.black.opacity(0.35)))
        .overlay(Capsule(style: .continuous).strokeBorder(liveColor.opacity(low ? 0.5 : 0.0), lineWidth: 1))
    }

    private func pip(spent: Bool) -> some View {
        return Circle()
            .fill(spent ? Color.white.opacity(0.18) : liveColor)
            .frame(width: 10, height: 10)
            .scaleEffect(spent ? 0.5 : 1.0)
            .shadow(color: spent ? Color.clear : liveColor.opacity(0.85), radius: spent ? 0 : 4)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit: Bool = false

    init(text: String) {
        self.text = text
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
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .background(backdrop)
        .onAppear {
            lit = true
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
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
        .frame(width: 440, height: 300)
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

    init(model: GameModel) {
        self.model = model
    }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                Spacer(minLength: 8)
                EncoreOrbMotifView()
                    .frame(width: 150, height: 150)
                EncoreWordmarkView()
                howTo
                    .padding(.top, 8)
                Spacer(minLength: 16)
                playButton
                bestChips
                    .padding(.top, 20)
                Spacer(minLength: 16)
                toggles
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

    private var howTo: some View {
        Text("Tap the orbs. Every round, your earlier selves play along.")
            .font(UIEncoreFont.label(18, .semibold))
            .foregroundStyle(Color.white.opacity(0.85))
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 36)
    }

    private var playButton: some View {
        Button {
            model.startRun()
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
    let onPick: (Card) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool = false

    init(cards: [Card], round: Int = 0, onPick: @escaping (Card) -> Void) {
        self.cards = cards
        self.round = round
        self.onPick = onPick
    }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 14) {
                Spacer(minLength: 8)
                heading
                ForEach(cards.indices, id: \.self) { i in
                    cardButton(cards[i], index: i)
                }
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 18)
        }
        .onAppear {
            shown = true
        }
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
            Text("Pick an upgrade")
                .font(UIEncoreFont.label(30, .black))
                .foregroundStyle(Color.white)
            Text(subtitle)
                .font(UIEncoreFont.label(15, .semibold))
                .foregroundStyle(UIEncoreColor.secondaryText)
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

    private var subtitle: String {
        if round > 0 {
            return "It lasts the rest of the run, from round \(round + 1)."
        }
        return "It lasts the rest of the run."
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
        HStack(spacing: 16) {
            icon
            VStack(alignment: .leading, spacing: 6) {
                titleRow
                Text(card.detail)
                    .font(UIEncoreFont.label(16, .medium))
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
            Image(systemName: card.symbol)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(accent)
                .encoreGlow(accent, radius: 6)
        }
        .frame(width: 62, height: 62)
        .accessibilityHidden(true)
    }

    private var titleRow: some View {
        HStack(spacing: 8) {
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
                if !ifOnlyParts.isEmpty {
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

    private var ifOnlyText: some View {
        let parts = ifOnlyParts
        let lead = parts.first ?? ""
        let rest = parts.dropFirst().joined(separator: "  ·  ")
        return VStack(alignment: .leading, spacing: 4) {
            Text("IF ONLY")
                .tracking(1.5)
                .font(UIEncoreFont.label(12, .heavy))
                .foregroundStyle(Palette.danger)
            Text(lead)
                .font(UIEncoreFont.label(20, .heavy))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            if !rest.isEmpty {
                Text(rest)
                    .font(UIEncoreFont.label(15, .semibold))
                    .foregroundStyle(UIEncoreColor.secondaryText)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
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
                Text("Title")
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
