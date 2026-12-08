import SwiftUI

// MARK: - Glass Sheet Backdrop Helper

private struct GlassModalCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Color(hex: 0x040610, opacity: 0.72)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    content
                }
                .padding(20)
                .background(
                    LinearGradient(
                        colors: [Color(hex: 0x141A38, opacity: 0.94), Color(hex: 0x0A0E20, opacity: 0.96)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.20), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.65), radius: 34, x: 0, y: 16)
                .padding(.horizontal, 18)
                .padding(.vertical, 24)
            }
            .frame(maxHeight: 680)
        }
    }
}

// MARK: - Perk Draft Overlay

struct PerkDraftOverlay: View {
    @ObservedObject var gameState: GameState

    var body: some View {
        GlassModalCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(gameState.perkKicker)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0x00F0FF))
                Text("Выбери усиление")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(spacing: 11) {
                ForEach(gameState.perkChoices) { perk in
                    let currentLvl = gameState.activePerks[perk.id] ?? 0
                    Button {
                        gameState.selectPerk(perk)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: perk.symbol)
                                .font(.system(size: 21, weight: .bold))
                                .foregroundColor(perk.rarity.accentColor)
                                .frame(width: 48, height: 48)
                                .background(perk.rarity.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(perk.rarity.borderColor, lineWidth: 1)
                                )

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(perk.name)
                                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                                        .foregroundColor(.white)
                                    Spacer()
                                    Text(currentLvl == 0 ? perk.rarity.badgeText : "УР. \(currentLvl + 1)")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundColor(perk.rarity.accentColor)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(perk.rarity.accentColor.opacity(0.16), in: Capsule())
                                }
                                Text(perk.descriptionForLevel(currentLvl))
                                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                                    .foregroundColor(Color.white.opacity(0.72))
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(13)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(perk.rarity.borderColor, lineWidth: 1.2)
                        )
                    }
                    .buttonStyle(ScalePressStyle())
                }
            }
        }
    }
}

// MARK: - Hangar / Core Skins Modal

struct HangarModalView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    var body: some View {
        GlassModalCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("КОЛЛЕКЦИЯ")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(2.0)
                        .foregroundColor(Color(hex: 0x00F0FF))
                    Text("Звёздные ядра")
                        .font(.system(size: 25, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                Spacer()
                DustBadge(amount: store.stardust, large: true)
            }

            VStack(spacing: 10) {
                ForEach(GameContent.skins) { skin in
                    let unlocked = store.unlockedSkins.contains(skin.id)
                    let equipped = store.activeSkinID == skin.id
                    let canAfford = store.stardust >= skin.cost

                    Button {
                        if store.unlockOrEquipSkin(skin) {
                            HapticManager.shared.waveClear()
                            SoundEngine.shared.playPerkPick()
                            gameState.notifySkinChanged()
                        } else {
                            HapticManager.shared.playerDamage()
                        }
                    } label: {
                        HStack(spacing: 13) {
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [.white, skin.primaryColor, skin.secondaryColor, skin.accentColor],
                                        center: .topLeading,
                                        startRadius: 2,
                                        endRadius: 24
                                    )
                                )
                                .frame(width: 44, height: 44)
                                .shadow(color: skin.primaryColor.opacity(0.65), radius: 10)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(skin.name)
                                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                Text(skin.subtitle)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundColor(Color.white.opacity(0.66))
                            }

                            Spacer()

                            if equipped {
                                Text("АКТИВНО")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(Color(hex: 0x00F0FF))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(hex: 0x00F0FF, opacity: 0.18), in: Capsule())
                            } else if unlocked {
                                Text("ВЫБРАТЬ")
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.14), in: Capsule())
                            } else {
                                HStack(spacing: 4) {
                                    Image(systemName: "sparkle")
                                        .font(.system(size: 10, weight: .bold))
                                    Text("\(skin.cost)")
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                }
                                .foregroundColor(canAfford ? Color(hex: 0xFFE38E) : Color.white.opacity(0.4))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    canAfford ? Color(hex: 0xFFBE2E, opacity: 0.22) : Color.white.opacity(0.06),
                                    in: Capsule()
                                )
                            }
                        }
                        .padding(12)
                        .background(
                            equipped ? Color(hex: 0x00F0FF, opacity: 0.10) : Color.white.opacity(0.045),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(equipped ? Color(hex: 0x00F0FF) : Color.white.opacity(0.14), lineWidth: equipped ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(ScalePressStyle())
                }
            }

            Button {
                gameState.closeSheet()
            } label: {
                Text("Назад")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(ScalePressStyle())
        }
    }
}

// MARK: - How To Play Modal

struct HowToPlayModalView: View {
    @ObservedObject var gameState: GameState

    var body: some View {
        GlassModalCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("УПРАВЛЕНИЕ")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0x00F0FF))
                Text("Как стать мастером")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(spacing: 13) {
                tipRow(num: "1", color: Color(hex: 0x00F0FF), title: "Тяни и отпускай",
                       bodyText: "Зажми палец в любом месте и оттяни назад, как рогатку. Мир замедлится — наведи пунктир сквозь врагов!")
                tipRow(num: "2", color: Color(hex: 0xFFBE2E), title: "Рикошет и комбо",
                       bodyText: "Отскок от стен усиливает урон. Каждый сбитый враг мгновенно возвращает заряд рывка — строй бесконечные серии!")
                tipRow(num: "3", color: Color(hex: 0xFF4D8D), title: "Не стой под огнём",
                       bodyText: "Во время быстрого рывка ты неуязвим и режешь пули. Когда скорость падает — уворачивайся от выстрелов и лазеров!")
                tipRow(num: "4", color: Color(hex: 0xA855F7), title: "Мины и Боссы",
                       bodyText: "Золотые Нова-Мины взрывают всех вокруг. Каждые 5 волн появляется Босс — бей его и получай редкие усиления!")
            }

            Button {
                gameState.closeSheet()
            } label: {
                Text("Понятно!")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: 0x00E5FF), Color(hex: 0x3B7BFF), Color(hex: 0xFF3B8D)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
            .buttonStyle(ScalePressStyle())
        }
    }

    private func tipRow(num: String, color: Color, title: String, bodyText: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(num)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundColor(color)
                .frame(width: 28, height: 28)
                .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(bodyText)
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.70))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Pause Overlay

struct PauseOverlayView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    var body: some View {
        GlassModalCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("ПАУЗА")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0x00F0FF))
                Text("Передышка")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(spacing: 10) {
                settingToggle(title: "Звуковые эффекты", isOn: $store.soundEnabled)
                settingToggle(title: "Виброотклик (Taptic)", isOn: $store.hapticsEnabled)
                settingToggle(title: "Прицел «рогатка» (тянуть назад)", isOn: $store.slingshotAim)
            }

            VStack(spacing: 10) {
                Button {
                    gameState.resumeGame()
                } label: {
                    Text("Продолжить")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x00E5FF), Color(hex: 0x3B7BFF), Color(hex: 0xFF3B8D)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                }
                .buttonStyle(ScalePressStyle())

                Button {
                    gameState.startNewRun()
                } label: {
                    Text("Начать заново")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(ScalePressStyle())

                Button {
                    gameState.returnToTitle()
                } label: {
                    Text("В главное меню")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.68))
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                }
            }
        }
    }

    private func settingToggle(title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
            Spacer()
            Button {
                isOn.wrappedValue.toggle()
                HapticManager.shared.uiTap()
                SoundEngine.shared.playUiTap()
                gameState.scene?.slingshotAimEnabled = store.slingshotAim
            } label: {
                Text(isOn.wrappedValue ? "ВКЛ" : "ВЫКЛ")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundColor(isOn.wrappedValue ? Color(hex: 0x00F0FF) : Color.white.opacity(0.55))
                    .frame(width: 62, height: 32)
                    .background(
                        isOn.wrappedValue ? Color(hex: 0x00F0FF, opacity: 0.20) : Color.white.opacity(0.08),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule().stroke(
                            isOn.wrappedValue ? Color(hex: 0x00F0FF, opacity: 0.55) : Color.white.opacity(0.14),
                            lineWidth: 1
                        )
                    )
            }
            .buttonStyle(ScalePressStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }
}

// MARK: - Game Over Overlay

struct GameOverOverlayView: View {
    @ObservedObject var gameState: GameState

    var body: some View {
        let res = gameState.lastResult ?? RunResult(score: 0, wave: 1, maxCombo: 0, kills: 0, dustEarned: 0, isNewRecord: false)

        GlassModalCard {
            VStack(alignment: .leading, spacing: 4) {
                Text("ЗАБЕГ ЗАВЕРШЁН")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0xFF4D8D))
                Text("Ядро разрушено")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(spacing: 6) {
                Text("ИТОГОВЫЙ СЧЁТ")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.8)
                    .foregroundColor(Color.white.opacity(0.6))
                Text("\(res.score)")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(colors: [.white, Color(hex: 0x92F5FF)], startPoint: .top, endPoint: .bottom)
                    )
                if res.isNewRecord {
                    Text("НОВЫЙ РЕКОРД!")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(Color(hex: 0xFFE38E))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0xFFBE2E, opacity: 0.22), in: Capsule())
                        .overlay(Capsule().stroke(Color(hex: 0xFFBE2E, opacity: 0.65), lineWidth: 1))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RadialGradient(
                    colors: [Color(hex: 0x00F0FF, opacity: 0.14), Color.white.opacity(0.03)],
                    center: .top,
                    startRadius: 10,
                    endRadius: 180
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                resultCell(label: "Волна", value: "\(res.wave)", accent: false)
                resultCell(label: "Макс. комбо", value: "x\(res.maxCombo)", accent: false)
                resultCell(label: "Уничтожено", value: "\(res.kills)", accent: false)
                resultCell(label: "Пыль получена", value: "+\(res.dustEarned)", accent: true)
            }

            VStack(spacing: 10) {
                Button {
                    gameState.startNewRun()
                } label: {
                    Text("Ещё раз")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x00E5FF), Color(hex: 0x3B7BFF), Color(hex: 0xFF3B8D)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                }
                .buttonStyle(ScalePressStyle())

                HStack(spacing: 10) {
                    Button {
                        gameState.openHangar()
                    } label: {
                        Text("Ядра")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    .buttonStyle(ScalePressStyle())

                    Button {
                        gameState.returnToTitle()
                    } label: {
                        Text("В меню")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    .buttonStyle(ScalePressStyle())
                }
            }
        }
    }

    private func resultCell(label: String, value: String, accent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(Color.white.opacity(0.62))
            Text(value)
                .font(.system(size: 19, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(accent ? Color(hex: 0xFFD966) : .white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            accent ? Color(hex: 0xFFBE2E, opacity: 0.10) : Color.white.opacity(0.045),
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(accent ? Color(hex: 0xFFBE2E, opacity: 0.36) : Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}
