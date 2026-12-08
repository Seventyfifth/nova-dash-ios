import SwiftUI

struct HUDView: View {
    @ObservedObject var gameState: GameState

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                // Top Row: Score + Wave + Dust/Pause
                HStack(alignment: .center, spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("СЧЁТ")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .tracking(1.4)
                                .foregroundColor(Color.white.opacity(0.6))
                            Text("\(gameState.score)")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                                .shadow(color: Color(hex: 0x00F0FF, opacity: 0.35), radius: 8)
                        }

                        if gameState.combo >= 2 {
                            Text("x\(gameState.combo)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(Color(hex: 0xFFE38E))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(
                                    LinearGradient(
                                        colors: [Color(hex: 0xFFBE2E, opacity: 0.35), Color(hex: 0xFF3B7F, opacity: 0.35)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: Capsule()
                                )
                                .overlay(Capsule().stroke(Color(hex: 0xFFBE2E, opacity: 0.72), lineWidth: 1))
                                .id(gameState.comboPulseID)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .allowsHitTesting(false)

                    Spacer()

                    // Wave Pill
                    HStack(spacing: 6) {
                        Circle()
                            .fill(gameState.showBossBar ? Color(hex: 0xFF3B7F) : Color(hex: 0x00F0FF))
                            .frame(width: 6, height: 6)
                            .shadow(color: gameState.showBossBar ? Color(hex: 0xFF3B7F) : Color(hex: 0x00F0FF), radius: 5)
                        Text("ВОЛНА \(gameState.wave)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .tracking(1.1)
                            .foregroundColor(Color.white.opacity(0.92))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
                    .allowsHitTesting(false)

                    Spacer()

                    // Dust + Pause
                    HStack(spacing: 8) {
                        DustBadge(amount: gameState.runDust)

                        Button {
                            gameState.pauseGame()
                        } label: {
                            Image(systemName: "pause.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .stroke(Color.white.opacity(0.16), lineWidth: 1)
                                )
                        }
                        .buttonStyle(ScalePressStyle())
                    }
                }

                // Sub Row: Shield Hearts + Dash Charge Bars
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<gameState.maxHP, id: \.self) { index in
                            let filled = index < gameState.hp
                            Image(systemName: filled ? "shield.fill" : "shield")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(filled ? Color(hex: 0xFF4D8D) : Color.white.opacity(0.22))
                                .shadow(color: filled ? Color(hex: 0xFF4D8D, opacity: 0.65) : .clear, radius: 6)
                                .scaleEffect(filled ? 1.0 : 0.88)
                        }
                    }

                    Spacer()

                    // Dash charges
                    HStack(spacing: 6) {
                        ForEach(0..<gameState.maxDashCharges, id: \.self) { index in
                            let fill = max(0.0, min(1.0, Double(gameState.dashCharge) - Double(index)))
                            let isReady = fill >= 0.999
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.white.opacity(0.12))
                                    Capsule()
                                        .fill(
                                            isReady
                                            ? LinearGradient(
                                                colors: [Color(hex: 0x00F0FF), Color(hex: 0x99FAFF)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                            : LinearGradient(
                                                colors: [Color(hex: 0x00F0FF, opacity: 0.45), Color(hex: 0x00F0FF, opacity: 0.45)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: geo.size.width * fill)
                                        .shadow(color: isReady ? Color(hex: 0x00F0FF, opacity: 0.7) : .clear, radius: 5)
                                }
                            }
                            .frame(width: 28, height: 7)
                        }
                    }
                }
                .padding(.horizontal, 2)
                .allowsHitTesting(false)

                // Boss HP Bar
                if gameState.showBossBar {
                    VStack(spacing: 5) {
                        HStack {
                            Text(gameState.bossName)
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .tracking(1.6)
                                .foregroundColor(Color(hex: 0xFF94B8))
                            Spacer()
                            Text("\(Int(round(gameState.bossHPFraction * 100)))%")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.12))
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: 0xFF3B7F), Color(hex: 0xFF8D3B), Color(hex: 0xFFDF5E)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(0, geo.size.width * gameState.bossHPFraction))
                                    .shadow(color: Color(hex: 0xFF3B7F, opacity: 0.7), radius: 6)
                            }
                        }
                        .frame(height: 8)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color(hex: 0x1D0820, opacity: 0.82), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color(hex: 0xFF3B7F, opacity: 0.50), lineWidth: 1)
                    )
                    .allowsHitTesting(false)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                // Active perks mini strip at bottom
                let perks = gameState.sortedActivePerks
                if !perks.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(perks.prefix(6), id: \.0.id) { perk, lvl in
                            HStack(spacing: 3) {
                                Image(systemName: perk.symbol)
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(perk.rarity.accentColor)
                                if lvl > 1 {
                                    Text("\(lvl)")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        }
                    }
                    .padding(.bottom, 4)
                    .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)

            // Center Wave Announcement Banner
            if gameState.showBanner {
                VStack(spacing: 4) {
                    Text(gameState.bannerSubtitle)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(2.6)
                        .foregroundColor(gameState.bannerIsBoss ? Color(hex: 0xFF7BA6) : Color(hex: 0x00F0FF))
                    Text(gameState.bannerTitle)
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .tracking(1.5)
                        .foregroundStyle(
                            LinearGradient(
                                colors: gameState.bannerIsBoss
                                    ? [Color(hex: 0xFFF1C2), Color(hex: 0xFF4F8B)]
                                    : [.white, Color(hex: 0x9AEFFF)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(
                            color: gameState.bannerIsBoss
                                ? Color(hex: 0xFF3B7F, opacity: 0.65)
                                : Color(hex: 0x00F0FF, opacity: 0.55),
                            radius: 16
                        )
                }
                .allowsHitTesting(false)
                .offset(y: -48)
                .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
        }
    }
}
