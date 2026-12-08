import SwiftUI

struct TitleOverlayView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    @State private var pulsePlay = false

    var body: some View {
        let loc = store.selectedLocation
        let highestLoc = store.highestUnlockedLocation
        let prog = store.upgradeProgress(forLocationID: highestLoc)
        let bossCleared = store.isLocationCleared(highestLoc)
        let isFinalMaxed = highestLoc == GameContent.locations.count && bossCleared && prog.current >= prog.required

        VStack(spacing: 0) {
            // Top bar: Points Bank + Stardust + Sound
            HStack(spacing: 8) {
                PointsBadge(amount: store.pointsBank, large: true)
                DustBadge(amount: store.stardust, large: true)

                Spacer()

                Button {
                    gameState.openHowToPlay()
                } label: {
                    Image(systemName: "questionmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.16), lineWidth: 1)
                        )
                }
                .buttonStyle(ScalePressStyle())

                Button {
                    store.soundEnabled.toggle()
                    HapticManager.shared.uiTap()
                    if store.soundEnabled { SoundEngine.shared.playUiTap() }
                } label: {
                    Image(systemName: store.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 38, height: 38)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.16), lineWidth: 1)
                        )
                }
                .buttonStyle(ScalePressStyle())
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)

            Spacer()

            // Hero Logo & Active Location Status Card
            VStack(spacing: 12) {
                Text(isFinalMaxed ? "ПОВЕЛИТЕЛЬ ГАЛАКТИКИ" : "NEON SLINGSHOT CAMPAIGN")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.2)
                    .foregroundColor(isFinalMaxed ? Color(hex: 0xFFD24D) : loc.accentColor)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background((isFinalMaxed ? Color(hex: 0xFFD24D) : loc.accentColor).opacity(0.12), in: Capsule())
                    .overlay(Capsule().stroke((isFinalMaxed ? Color(hex: 0xFFD24D) : loc.accentColor).opacity(0.40), lineWidth: 1))

                VStack(spacing: -8) {
                    Text("NOVA")
                        .font(.system(size: 58, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(
                            LinearGradient(colors: [.white, Color(hex: 0x8CF5FF)], startPoint: .top, endPoint: .bottom)
                        )
                        .shadow(color: Color(hex: 0x00F0FF, opacity: 0.45), radius: 16)

                    Text("DASH")
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: 0xFFBE2E), Color(hex: 0xFF4D8D), Color(hex: 0xA855F7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: Color(hex: 0xFF4D8D, opacity: 0.45), radius: 16)
                }

                // Active Location & Unlock Progress Card
                Button {
                    gameState.openLocations()
                } label: {
                    VStack(spacing: 8) {
                        HStack {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(loc.accentColor)
                                    .frame(width: 8, height: 8)
                                    .shadow(color: loc.accentColor, radius: 6)
                                Text("ЛОКАЦИЯ \(loc.id) • \(loc.name)")
                                    .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color.white.opacity(0.55))
                        }

                        if highestLoc < GameContent.locations.count {
                            let frac = prog.required > 0 ? min(1.0, Double(prog.current) / Double(prog.required)) : 1.0
                            VStack(spacing: 4) {
                                HStack {
                                    Text("До Локации \(highestLoc + 1): прокачка \(prog.current)/\(prog.required)")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundColor(Color.white.opacity(0.72))
                                    Spacer()
                                    Text(bossCleared ? "Босс ✓" : "Босс ✗")
                                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                                        .foregroundColor(bossCleared ? Color(hex: 0x26F7A8) : Color(hex: 0xFFBE2E))
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.white.opacity(0.12))
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [loc.accentColor, Color(hex: 0xFFBE2E)],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: geo.size.width * frac)
                                    }
                                }
                                .frame(height: 6)
                            }
                        } else {
                            HStack {
                                Text("Финальная локация • Прокачка \(prog.current)/\(prog.required)")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color(hex: 0xFFE38E))
                                Spacer()
                                Text(bossCleared ? "Пройдена ✓" : "5 этапов")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(bossCleared ? Color(hex: 0x26F7A8) : Color.white.opacity(0.75))
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(loc.accentColor.opacity(0.38), lineWidth: 1)
                    )
                }
                .buttonStyle(ScalePressStyle())
                .padding(.horizontal, 20)
                .padding(.top, 4)
            }

            Spacer()

            // Actions
            VStack(spacing: 11) {
                // Crash-recovery / Saved Run Resume Button!
                if let snap = store.savedSnapshot {
                    let snapLoc = GameContent.location(for: snap.locationID)
                    Button {
                        gameState.resumeSavedRun()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.system(size: 20, weight: .bold))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("ПРОДОЛЖИТЬ ЗАБЕГ")
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                                    .tracking(0.8)
                                Text("Лок. \(snapLoc.id): \(snapLoc.name) • Этап \(snap.stage)/\(snapLoc.stagesCount)")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color.white.opacity(0.85))
                            }
                            Spacer()
                            Image(systemName: "play.fill")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x10B981), Color(hex: 0x06B6D4)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.white.opacity(0.34), lineWidth: 1)
                        )
                        .shadow(color: Color(hex: 0x10B981, opacity: 0.42), radius: 16, x: 0, y: 5)
                    }
                    .buttonStyle(ScalePressStyle())
                }

                // Start New Run Button
                Button {
                    gameState.startNewRun()
                } label: {
                    HStack(spacing: 10) {
                        Text(store.savedSnapshot == nil ? "ИГРАТЬ • ЛОКАЦИЯ \(loc.id)" : "НОВЫЙ ЗАБЕГ • ЛОК. \(loc.id)")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                            .tracking(1.1)
                        Image(systemName: "play.fill")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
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
                        color: pulsePlay ? Color(hex: 0xFF3B8D, opacity: 0.46) : Color(hex: 0x00E5FF, opacity: 0.34),
                        radius: pulsePlay ? 20 : 12,
                        x: 0,
                        y: 6
                    )
                }
                .buttonStyle(ScalePressStyle())

                // 3 Bottom Menu Buttons: Upgrades / Locations / Skins
                HStack(spacing: 9) {
                    Button {
                        gameState.openUpgrades()
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            VStack(spacing: 4) {
                                Image(systemName: "bolt.circle.fill")
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundColor(Color(hex: 0xFFBE2E))
                                Text("Прокачка")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 58)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(
                                        store.canAffordAnyUpgrade ? Color(hex: 0xFFBE2E, opacity: 0.65) : Color.white.opacity(0.15),
                                        lineWidth: store.canAffordAnyUpgrade ? 1.4 : 1
                                    )
                            )

                            if store.canAffordAnyUpgrade {
                                Circle()
                                    .fill(Color(hex: 0xFFBE2E))
                                    .frame(width: 9, height: 9)
                                    .shadow(color: Color(hex: 0xFFBE2E), radius: 5)
                                    .padding(7)
                            }
                        }
                    }
                    .buttonStyle(ScalePressStyle())

                    Button {
                        gameState.openLocations()
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "map.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Color(hex: 0x00F0FF))
                            Text("Локации \(store.highestUnlockedLocation)/\(GameContent.locations.count)")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ScalePressStyle())

                    Button {
                        gameState.openHangar()
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Color(hex: 0xFF4D8D))
                            Text("Скины")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ScalePressStyle())
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
        .background(
            RadialGradient(
                colors: [
                    Color(hex: 0x050712, opacity: 0.14),
                    Color(hex: 0x050712, opacity: 0.64),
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
}

// MARK: - Shared Badges & Styles

struct PointsBadge: View {
    let amount: Int
    var large: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "bolt.fill")
                .font(.system(size: large ? 12 : 10, weight: .bold))
                .foregroundColor(Color(hex: 0x00F0FF))
            Text(Self.format(amount))
                .font(.system(size: large ? 13.5 : 12.5, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Color(hex: 0xB8F7FF))
        }
        .padding(.horizontal, large ? 12 : 9)
        .padding(.vertical, large ? 7 : 5)
        .background(Color(hex: 0x00F0FF, opacity: 0.14), in: Capsule())
        .overlay(Capsule().stroke(Color(hex: 0x00F0FF, opacity: 0.38), lineWidth: 1))
    }

    static func format(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000.0)
        } else if value >= 100_000 {
            return String(format: "%.1fK", Double(value) / 1_000.0)
        }
        return "\(value)"
    }
}

struct DustBadge: View {
    let amount: Int
    var large: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "sparkle")
                .font(.system(size: large ? 12 : 10, weight: .bold))
                .foregroundColor(Color(hex: 0xFFD24D))
            Text("\(amount)")
                .font(.system(size: large ? 13.5 : 12.5, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Color(hex: 0xFFE38E))
        }
        .padding(.horizontal, large ? 12 : 9)
        .padding(.vertical, large ? 7 : 5)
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
