import SwiftUI
import SpriteKit

struct SpriteKitCanvasView: UIViewRepresentable {
    let scene: NovaDashScene

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.backgroundColor = UIColor(hex: 0x050712)
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = false
        view.preferredFramesPerSecond = 120
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        if uiView.scene !== scene {
            uiView.presentScene(scene)
        }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var gameState = GameState()
    @ObservedObject private var store = SaveStore.shared
    @State private var scene: NovaDashScene = {
        let s = NovaDashScene()
        s.scaleMode = .resizeFill
        return s
    }()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                SpriteKitCanvasView(scene: scene)
                    .ignoresSafeArea()

                // HUD during active play / pause / perk draft
                if gameState.phase == .playing || gameState.phase == .paused || gameState.phase == .perkDraft {
                    HUDView(gameState: gameState)
                }

                // Title screen
                if gameState.phase == .title {
                    TitleOverlayView(gameState: gameState, store: store)
                        .transition(.opacity)
                }

                // Pause screen
                if gameState.phase == .paused {
                    PauseOverlayView(gameState: gameState, store: store)
                        .transition(.opacity)
                }

                // Perk selection modal
                if gameState.phase == .perkDraft {
                    PerkDraftOverlay(gameState: gameState)
                        .transition(.opacity)
                }

                // Game Over modal
                if gameState.phase == .gameOver {
                    GameOverOverlayView(gameState: gameState)
                        .transition(.opacity)
                }

                // Secondary sheets (Hangar / How-to-Play)
                if gameState.activeSheet == .hangar {
                    HangarModalView(gameState: gameState, store: store)
                        .transition(.opacity)
                } else if gameState.activeSheet == .howToPlay {
                    HowToPlayModalView(gameState: gameState)
                        .transition(.opacity)
                }
            }
            .onAppear {
                scene.gameState = gameState
                scene.slingshotAimEnabled = store.slingshotAim
                gameState.scene = scene
                updateSceneInsets(geo)
            }
            .onChange(of: geo.size) { _ in
                updateSceneInsets(geo)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase != .active && gameState.phase == .playing {
                    gameState.pauseGame()
                }
            }
        }
        .statusBar(hidden: true)
        .preferredColorScheme(.dark)
    }

    private func updateSceneInsets(_ geo: GeometryProxy) {
        scene.updateSafeInsets(
            top: geo.safeAreaInsets.top + 104,
            bottom: max(24, geo.safeAreaInsets.bottom + 14)
        )
    }
}
