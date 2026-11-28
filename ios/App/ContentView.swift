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

    var body: some View {
        ZStack {
            Palette.background
                .ignoresSafeArea()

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

            if model.screen == .playing {
                HUDView(hud: model.hud)
                    .allowsHitTesting(false)
            }

            if let banner = model.banner {
                BannerOverlay(text: banner)
                    .allowsHitTesting(false)
                    .transition(bannerTransition)
            }

            switch model.screen {
            case .title:
                TitleOverlay(model: model)
                    .transition(.opacity)
            case .playing:
                EmptyView()
            case .cardPick:
                CardPickOverlay(cards: model.cardOffer,
                                round: model.lastSummary?.round ?? 0) { card in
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
        .animation(.easeInOut(duration: 0.2), value: model.screen)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: model.banner)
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
}
