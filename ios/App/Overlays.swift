import SwiftUI

// MARK: Shared text styles

private func roundedFont(_ size: CGFloat, _ weight: Font.Weight) -> Font {
    return Font.system(size: size, weight: weight, design: .rounded).monospacedDigit()
}

// MARK: HUD

@MainActor
struct HUDView: View {
    @ObservedObject var hud: EncoreHUD

    var body: some View {
        let v = hud.values
        VStack(spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ROUND")
                        .font(roundedFont(12, .heavy))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text("\(v.round)")
                        .font(roundedFont(30, .heavy))
                        .foregroundStyle(Palette.layerColor(v.round, newest: v.round))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("SCORE")
                        .font(roundedFont(12, .heavy))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text("\(v.totalScore)")
                        .font(roundedFont(30, .heavy))
                        .foregroundStyle(Color.white)
                }
            }
            QuotaBarView(score: v.roundScore, quota: v.quota)
            ZStack {
                if v.combo >= 3 {
                    Text("×\(v.combo)")
                        .font(roundedFont(56, .black))
                        .foregroundStyle(Palette.gold)
                        .shadow(color: Color.black.opacity(0.6), radius: 6)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(height: 70)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: v.combo)
            Spacer()
            TapPipsView(left: v.tapsLeft, budget: v.tapBudget, round: v.round)
            TimeBarView(step: v.timeStep)
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 6)
    }
}

@MainActor
struct QuotaBarView: View {
    let score: Int
    let quota: Int

    var body: some View {
        let fraction = quota > 0 ? min(1.0, Double(score) / Double(quota)) : 1.0
        let met = score >= quota
        ZStack {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(met ? Palette.quotaMet : Palette.quotaFill)
                        .frame(width: max(20, geo.size.width * CGFloat(fraction)))
                        .opacity(score > 0 ? 1 : 0)
                }
            }
            Text("\(score) / \(quota)")
                .font(roundedFont(15, .heavy))
                .foregroundStyle(Color.white)
                .shadow(color: Color.black.opacity(0.7), radius: 2)
        }
        .frame(height: 22)
        .animation(.easeOut(duration: 0.15), value: fraction)
    }
}

@MainActor
struct TapPipsView: View {
    let left: Int
    let budget: Int
    let round: Int

    var body: some View {
        HStack(spacing: 6) {
            if budget <= 20 {
                ForEach(0..<max(0, budget), id: \.self) { i in
                    Circle()
                        .fill(i < left ? Palette.layerColor(round, newest: round) : Color.white.opacity(0.15))
                        .frame(width: 11, height: 11)
                }
            } else {
                Text("\(left)")
                    .font(roundedFont(24, .heavy))
                    .foregroundStyle(Palette.layerColor(round, newest: round))
                Text("TAPS LEFT")
                    .font(roundedFont(12, .heavy))
                    .foregroundStyle(Color.white.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
    }
}

@MainActor
struct TimeBarView: View {
    /// 0...120
    let step: Int

    var body: some View {
        let fraction = min(1.0, max(0.0, Double(step) / 120.0))
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.10))
                Capsule()
                    .fill(Color.white.opacity(0.45))
                    .frame(width: geo.size.width * CGFloat(fraction))
            }
        }
        .frame(height: 3)
    }
}

// MARK: Banner

@MainActor
struct BannerOverlay: View {
    let text: String

    var body: some View {
        Text(text)
            .font(roundedFont(48, .black))
            .foregroundStyle(LinearGradient(colors: Palette.titleColors,
                                            startPoint: .leading,
                                            endPoint: .trailing))
            .shadow(color: Color.black.opacity(0.7), radius: 10)
            .padding(.horizontal, 20)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
    }
}

// MARK: Title

@MainActor
struct TitleOverlay: View {
    @ObservedObject var model: GameModel
    @State private var soundOn: Bool = true
    @State private var hapticsOn: Bool = true

    var body: some View {
        ZStack {
            Palette.background.opacity(0.85)
                .ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                Text("Encore")
                    .font(roundedFont(72, .black))
                    .foregroundStyle(LinearGradient(colors: Palette.titleColors,
                                                    startPoint: .leading,
                                                    endPoint: .trailing))
                Text("Tap the orbs. Every round, your earlier selves play along.")
                    .font(roundedFont(19, .semibold))
                    .foregroundStyle(Color.white.opacity(0.88))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Button {
                    model.startRun()
                } label: {
                    Text("Play")
                        .font(roundedFont(34, .heavy))
                        .foregroundStyle(Palette.background)
                        .frame(maxWidth: 260, minHeight: 76)
                        .background(Capsule().fill(Palette.accent))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                if model.bestScore > 0 || model.bestRound > 0 {
                    Text("Best \(model.bestScore)  ·  Round \(model.bestRound)")
                        .font(roundedFont(18, .heavy))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                Spacer()
                HStack(spacing: 16) {
                    Button {
                        soundOn.toggle()
                    } label: {
                        Label(soundOn ? "Sound on" : "Sound off",
                              systemImage: soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(roundedFont(16, .bold))
                            .foregroundStyle(soundOn ? Color.white : Color.white.opacity(0.45))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    Button {
                        hapticsOn.toggle()
                    } label: {
                        Label(hapticsOn ? "Haptics on" : "Haptics off",
                              systemImage: hapticsOn ? "hand.tap.fill" : "hand.raised.slash.fill")
                            .font(roundedFont(16, .bold))
                            .foregroundStyle(hapticsOn ? Color.white : Color.white.opacity(0.45))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }
                FeedbackButton()
                    .font(.footnote)
                    .tint(Color.white.opacity(0.6))
                    .padding(.bottom, 12)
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
}

// MARK: Card pick

@MainActor
struct CardPickOverlay: View {
    let cards: [Card]
    let onPick: (Card) -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Text("PICK ONE")
                    .font(roundedFont(22, .black))
                    .foregroundStyle(Color.white.opacity(0.8))
                    .padding(.bottom, 4)
                ForEach(cards) { card in
                    Button {
                        onPick(card)
                    } label: {
                        CardFaceView(card: card)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 18)
        }
    }
}

@MainActor
struct CardFaceView: View {
    let card: Card

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: card.symbol)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Palette.accent)
                .frame(width: 56)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(card.title)
                        .font(roundedFont(22, .heavy))
                        .foregroundStyle(Color.white)
                    Spacer()
                    Text(card.level <= 1 ? "NEW" : "LEVEL \(card.level)")
                        .font(roundedFont(13, .heavy))
                        .foregroundStyle(card.level <= 1 ? Palette.quotaMet : Palette.gold)
                }
                Text(card.detail)
                    .font(roundedFont(16, .medium))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.card))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Palette.accent.opacity(0.6), lineWidth: 2))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: Game over

@MainActor
struct GameOverOverlay: View {
    let info: EncoreGameOverInfo
    let onPlayAgain: () -> Void
    let onTitle: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer()
                Text("SCORE")
                    .font(roundedFont(16, .heavy))
                    .foregroundStyle(Color.white.opacity(0.6))
                Text("\(info.score)")
                    .font(roundedFont(84, .black))
                    .foregroundStyle(Color.white)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("Reached round \(info.round)")
                    .font(roundedFont(22, .heavy))
                    .foregroundStyle(Color.white.opacity(0.9))
                if info.isNewBest {
                    Text("New best")
                        .font(roundedFont(22, .black))
                        .foregroundStyle(Palette.gold)
                } else {
                    Text("Best \(info.best)")
                        .font(roundedFont(18, .heavy))
                        .foregroundStyle(Color.white.opacity(0.65))
                }
                if !info.ifOnly.isEmpty {
                    Text(info.ifOnly)
                        .font(roundedFont(18, .semibold))
                        .foregroundStyle(Palette.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .padding(.top, 6)
                }
                Spacer()
                Button {
                    onPlayAgain()
                } label: {
                    Text("Play Again")
                        .font(roundedFont(32, .heavy))
                        .foregroundStyle(Palette.background)
                        .frame(maxWidth: 300, minHeight: 80)
                        .background(Capsule().fill(Palette.accent))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    onTitle()
                } label: {
                    Text("Title")
                        .font(roundedFont(17, .bold))
                        .foregroundStyle(Color.white.opacity(0.6))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 12)
            }
        }
    }
}
