import SwiftUI
import SpriteKit

struct SpriteKitCanvasView: UIViewRepresentable {
    let scene: NovaDashScene

    func makeUIView(context: Context) -> SKView {
        let view = SKView()
        view.backgroundColor = UIColor(hex: 0x050712)
        view.allowsTransparency = false
        view.ignoresSiblingOrder = true
        view.shouldCullNonVisibleNodes = true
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

                // Victory or Game Over summary modal
                if gameState.phase == .gameOver || gameState.phase == .stageVictory {
                    RunSummaryOverlayView(gameState: gameState, store: store)
                        .transition(.opacity)
                }

                // Secondary sheets (Upgrades / Locations / Hangar / How-to-Play)
                switch gameState.activeSheet {
                case .upgrades:
                    UpgradesModalView(gameState: gameState, store: store)
                        .transition(.opacity)
                case .locations:
                    LocationsModalView(gameState: gameState, store: store)
                        .transition(.opacity)
                case .hangar:
                    HangarModalView(gameState: gameState, store: store)
                        .transition(.opacity)
                case .howToPlay:
                    HowToPlayModalView(gameState: gameState)
                        .transition(.opacity)
                case .none:
                    EmptyView()
                }

                // Floating Unlock Toast
                if let toast = gameState.unlockToastMessage {
                    VStack {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .foregroundColor(Color(hex: 0xFFD24D))
                            Text(toast)
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Color(hex: 0x1A1035, opacity: 0.94), in: Capsule())
                        .overlay(Capsule().stroke(Color(hex: 0xFFBE2E, opacity: 0.72), lineWidth: 1.3))
                        .shadow(color: Color(hex: 0xFFBE2E, opacity: 0.38), radius: 14)
                        .padding(.top, 12)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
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
                if newPhase != .active {
                    scene.saveProgressNow()
                    if gameState.phase == .playing {
                        gameState.pauseGame()
                    }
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
