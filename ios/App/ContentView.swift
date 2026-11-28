import SwiftUI
import SpriteKit

@MainActor
struct ContentView: View {
    @StateObject private var model = GameModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// "ENCORE ×N" slams in slightly oversized and settles; leaves by shrinking away.
    private var bannerTransition: AnyTransition {
        if reduceMotion {
            return AnyTransition.opacity
        }
        return AnyTransition.asymmetric(insertion: AnyTransition.scale(scale: 1.35).combined(with: .opacity),
                                        removal: AnyTransition.scale(scale: 0.9).combined(with: .opacity))
    }

    /// Play or card pick: the back button and the pause card apply.
    private var inRun: Bool {
        return model.screen == .playing || model.screen == .cardPick
    }

    private var highlightQuota: Bool {
        return model.currentHint?.anchor == .quota || model.coach?.focus == .quotaBar
    }

    private var highlightPips: Bool {
        return model.currentHint?.anchor == .pips || model.coach?.focus == .pips
    }

    var body: some View {
        ZStack {
            Palette.background
                .ignoresSafeArea()

            field

            coachScrim

            if model.screen == .playing {
                HUDView(hud: model.hud,
                        caption: model.currentHint,
                        highlightQuota: highlightQuota,
                        highlightPips: highlightPips,
                        toast: model.toast)
                    .allowsHitTesting(false)
            }

            if let banner = model.banner {
                BannerOverlay(text: banner, lines: model.bannerLines)
                    .allowsHitTesting(false)
                    .transition(bannerTransition)
            }

            screenLayer

            coachCard

            runControls

            if model.paused && inRun {
                EncorePauseOverlay(tutorial: model.tutorialActive,
                                   onResume: { model.resume() },
                                   onRestart: { model.pauseRestartRun() },
                                   onSkipTutorial: { model.pauseSkipTutorial() },
                                   onTitle: { model.pauseBackToTitle() })
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.screen)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: model.banner)
        .animation(.easeOut(duration: 0.18), value: model.paused)
        .animation(.easeOut(duration: 0.18), value: model.coach?.serial)
        .preferredColorScheme(.dark)
        .statusBarHidden(model.screen != .title)
        .persistentSystemOverlays(model.screen == .playing ? .hidden : .automatic)
        .onAppear {
            model.setActive(scenePhase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            model.setActive(phase == .active)
        }
    }

    private var field: some View {
        GeometryReader { geo in
            SpriteView(scene: model.scene)
                .frame(width: geo.size.width, height: geo.size.height)
                .onAppear {
                    model.viewSize = geo.size
                }
                .onChange(of: geo.size) { _, newSize in
                    model.viewSize = newSize
                }
        }
        .ignoresSafeArea()
    }

    /// Dim layer under the HUD while a tutorial coach mark is up.
    @ViewBuilder
    private var coachScrim: some View {
        if let mark = model.coach, model.screen == .playing {
            EncoreCoachScrimView(mark: mark)
                .transition(.opacity)
        }
    }

    /// Coach card over everything; lets taps through while waiting for an orb tap.
    @ViewBuilder
    private var coachCard: some View {
        if let mark = model.coach, model.screen == .playing {
            EncoreCoachOverlay(mark: mark) {
                model.coachConfirm()
            }
            .allowsHitTesting(mark.action != .tapTarget)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var screenLayer: some View {
        switch model.screen {
        case .title:
            TitleOverlay(model: model)
                .transition(.opacity)
        case .playing:
            EmptyView()
        case .cardPick:
            CardPickOverlay(cards: model.cardOffer,
                            round: model.lastSummary?.round ?? 0,
                            firstTime: model.cardPickFirstTime,
                            coachText: model.cardCoachText) { card in
                model.pick(card)
            }
            .transition(.opacity)
        case .gameOver:
            if let info = model.gameOverInfo {
                GameOverOverlay(info: info,
                                onPlayAgain: { model.startRun() },
                                onTitle: { model.goToTitle() })
                    .transition(.opacity)
            }
        }
    }

    /// Back button (top-left, where the HUD leaves room) and the tutorial's Skip button.
    @ViewBuilder
    private var runControls: some View {
        if inRun && !model.paused {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    EncoreBackButtonView {
                        model.pause()
                    }
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                if model.tutorialActive {
                    HStack(spacing: 0) {
                        Button {
                            Haptics.shared.select()
                            model.finishTutorial()
                        } label: {
                            Label("Skip", systemImage: "forward.end.fill")
                        }
                        .buttonStyle(EncoreGhostButtonStyle())
                        Spacer(minLength: 0)
                    }
                    .padding(.bottom, 46)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
        }
    }
}
