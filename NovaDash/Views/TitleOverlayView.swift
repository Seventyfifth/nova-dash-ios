import SwiftUI

struct TitleOverlayView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    @State private var pulsePlay = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: Stardust + Quick Audio button
            HStack {
                DustBadge(amount: store.stardust, large: true)

                Spacer()

                Button {
                    store.soundEnabled.toggle()
                    HapticManager.shared.uiTap()
                    if store.soundEnabled {
                        SoundEngine.shared.playUiTap()
                    }
                } label: {
                    Image(systemName: store.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 42, height: 42)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.16), lineWidth: 1)
                        )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)

            Spacer()

            // Hero Logo & Stats
            VStack(spacing: 14) {
                Text("NEON SLINGSHOT ARCADE")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.4)
                    .foregroundColor(Color(hex: 0x00F0FF))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color(hex: 0x00F0FF, opacity: 0.10), in: Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0x00F0FF, opacity: 0.35), lineWidth: 1))

                VStack(spacing: -6) {
                    Text("NOVA")
                        .font(.system(size: 62, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, Color(hex: 0x8CF5FF)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(hex: 0x00F0FF, opacity: 0.45), radius: 18, x: 0, y: 0)

                    Text("DASH")
                        .font(.system(size: 60, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: 0xFFBE2E), Color(hex: 0xFF4D8D), Color(hex: 0xA855F7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: Color(hex: 0xFF4D8D, opacity: 0.45), radius: 18, x: 0, y: 0)
                }

                Text("Тяни назад — замедляй время — руби врагов рикошетом")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 270)
                    .padding(.top, 4)

                // Stats Ribbon
                HStack(spacing: 0) {
                    statColumn(title: "РЕКОРД", value: "\(store.highScore)")
                    dividerLine
                    statColumn(title: "ВОЛНА", value: "\(store.bestWave)")
                    dividerLine
                    statColumn(title: "КОМБО", value: "x\(store.bestCombo)")
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
                .padding(.horizontal, 26)
                .padding(.top, 8)
            }

            Spacer()

            // Primary & Secondary Buttons
            VStack(spacing: 12) {
                Button {
                    gameState.startNewRun()
                } label: {
                    HStack(spacing: 10) {
                        Text("ИГРАТЬ")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .tracking(1.6)
                        Image(systemName: "play.fill")
                            .font(.system(size: 16, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: 0x00E5FF), Color(hex: 0x3B7BFF), Color(hex: 0xFF3B8D)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color.white.opacity(0.32), lineWidth: 1)
                    )
                    .shadow(
                        color: pulsePlay ? Color(hex: 0xFF3B8D, opacity: 0.48) : Color(hex: 0x00E5FF, opacity: 0.34),
                        radius: pulsePlay ? 22 : 14,
                        x: 0,
                        y: 6
                    )
                }
                .buttonStyle(ScalePressStyle())

                HStack(spacing: 10) {
                    Button {
                        gameState.openHangar()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .foregroundColor(Color(hex: 0x00F0FF))
                            Text("Ядра и скины")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ScalePressStyle())

                    Button {
                        gameState.openHowToPlay()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "questionmark.circle.fill")
                                .foregroundColor(Color(hex: 0xFFBE2E))
                            Text("Как играть")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ScalePressStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(
            RadialGradient(
                colors: [
                    Color(hex: 0x050712, opacity: 0.15),
                    Color(hex: 0x050712, opacity: 0.65),
                    Color(hex: 0x050712, opacity: 0.88)
                ],
                center: .center,
                startRadius: 40,
                endRadius: 420
            )
            .ignoresSafeArea()
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulsePlay = true
            }
        }
    }

    private func statColumn(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1.3)
                .foregroundColor(Color.white.opacity(0.55))
            Text(value)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Color.white.opacity(0.14))
            .frame(width: 1, height: 26)
    }
}

// MARK: - Shared Components

struct DustBadge: View {
    let amount: Int
    var large: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkle")
                .font(.system(size: large ? 13 : 11, weight: .bold))
                .foregroundColor(Color(hex: 0xFFD24D))
            Text("\(amount)")
                .font(.system(size: large ? 14 : 13, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Color(hex: 0xFFE38E))
        }
        .padding(.horizontal, large ? 13 : 10)
        .padding(.vertical, large ? 8 : 6)
        .background(Color(hex: 0xFFBE2E, opacity: 0.14), in: Capsule())
        .overlay(Capsule().stroke(Color(hex: 0xFFBE2E, opacity: 0.38), lineWidth: 1))
    }
}

struct ScalePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.955 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
