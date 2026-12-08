import SwiftUI

// MARK: - Glass Sheet Backdrop Helper

private struct GlassModalCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            Color(hex: 0x040610, opacity: 0.76)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 15) {
                    content
                }
                .padding(20)
                .background(
                    LinearGradient(
                        colors: [Color(hex: 0x141A38, opacity: 0.95), Color(hex: 0x0A0E20, opacity: 0.97)],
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
                .padding(.horizontal, 16)
                .padding(.vertical, 20)
            }
            .frame(maxHeight: 740)
        }
    }
}

// MARK: - Permanent Upgrades Lab (Bought with Points!)

struct UpgradesModalView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    var body: some View {
        let highestLoc = store.highestUnlockedLocation
        let locDef = GameContent.location(for: highestLoc)
        let cap = store.currentUpgradeCap
        let prog = store.upgradeProgress(forLocationID: highestLoc)
        let bossDone = store.isLocationCleared(highestLoc)
        let progressFrac = prog.required > 0 ? min(1.0, Double(prog.current) / Double(prog.required)) : 1.0

        GlassModalCard {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ЛАБОРАТОРИЯ ЯДРА")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(2.0)
                        .foregroundColor(Color(hex: 0xFFBE2E))
                    Text("Прокачка за очки")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                }
                Spacer()
                PointsBadge(amount: store.pointsBank, large: true)
            }

            // Location Cap Progress Box
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(highestLoc < GameContent.locations.count
                         ? "Прогресс Локации \(highestLoc) (лимит Ур.\(cap))"
                         : "Финальная прокачка (лимит Ур.\(cap))")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(prog.current)/\(prog.required)")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(Color(hex: 0xFFBE2E))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [locDef.accentColor, Color(hex: 0xFFBE2E)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * progressFrac)
                    }
                }
                .frame(height: 7)

                if highestLoc < GameContent.locations.count {
                    Text(upgradeHintText(highestLoc: highestLoc, cap: cap, prog: prog, bossDone: bossDone))
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.72))
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(locDef.accentColor.opacity(0.35), lineWidth: 1))

            // 8 Permanent Upgrades
            VStack(spacing: 10) {
                ForEach(GameContent.upgrades) { upg in
                    let lvl = store.upgradeLevel(upg.id)
                    let isAtCap = lvl >= cap
                    let isMaxEver = lvl >= GameContent.absoluteMaxUpgradeLevel
                    let cost = upg.cost(forCurrentLevel: lvl)
                    let canBuy = !isAtCap && store.pointsBank >= cost
                    let accent = Color(hex: upg.accentHex)

                    HStack(spacing: 12) {
                        Image(systemName: upg.symbol)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(accent)
                            .frame(width: 42, height: 42)
                            .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(accent.opacity(0.4), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(upg.name)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundColor(.white)
                                Text("УР.\(lvl)/\(cap)")
                                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                                    .foregroundColor(isAtCap ? Color(hex: 0x26F7A8) : accent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background((isAtCap ? Color(hex: 0x26F7A8) : accent).opacity(0.16), in: Capsule())
                            }
                            Text(upg.shortEffect(lvl))
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundColor(Color.white.opacity(0.84))
                            if !isAtCap {
                                Text(upg.nextEffect(lvl))
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundColor(Color.white.opacity(0.55))
                            }
                        }

                        Spacer(minLength: 4)

                        if isAtCap {
                            Text(isMaxEver ? "МАКС" : "ЛИМИТ")
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundColor(Color(hex: 0x26F7A8))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Color(hex: 0x26F7A8, opacity: 0.16), in: Capsule())
                        } else {
                            Button {
                                let res = store.buyUpgrade(upg.id)
                                if res.bought {
                                    HapticManager.shared.waveClear()
                                    SoundEngine.shared.playPerkPick()
                                    if let unlocked = res.unlockedLocationName {
                                        gameState.showUnlockToast("Открыта новая локация: \(unlocked)!")
                                    }
                                } else {
                                    HapticManager.shared.playerDamage()
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "bolt.fill")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(PointsBadge.format(cost))
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                        .monospacedDigit()
                                }
                                .foregroundColor(canBuy ? .white : Color.white.opacity(0.4))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(
                                    canBuy
                                        ? LinearGradient(colors: [Color(hex: 0x00C6FF), Color(hex: 0x3B7BFF)], startPoint: .leading, endPoint: .trailing)
                                        : LinearGradient(colors: [Color.white.opacity(0.08), Color.white.opacity(0.08)], startPoint: .leading, endPoint: .trailing),
                                    in: Capsule()
                                )
                            }
                            .buttonStyle(ScalePressStyle())
                            .disabled(!canBuy)
                        }
                    }
                    .padding(11)
                    .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(canBuy ? accent.opacity(0.45) : Color.white.opacity(0.11), lineWidth: 1)
                    )
                }
            }

            Button {
                gameState.closeSheet()
            } label: {
                Text("Готово")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(ScalePressStyle())
        }
    }

    private func upgradeHintText(highestLoc: Int, cap: Int, prog: (current: Int, required: Int), bossDone: Bool) -> String {
        if prog.current >= prog.required && !bossDone {
            return "Максимум прокачки достигнут! Пройди Босса Локации \(highestLoc), чтобы открыть Локацию \(highestLoc + 1)!"
        } else if bossDone {
            return "Босс повержен ✓ Докачай все модули до Ур.\(cap), чтобы открыть Локацию \(highestLoc + 1)!"
        } else {
            return "Прокачай всё до Ур.\(cap) и победи Босса Локации \(highestLoc) для перехода дальше."
        }
    }
}

// MARK: - Locations Map Modal (6 Escalating Worlds)

struct LocationsModalView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    var body: some View {
        GlassModalCard {
            VStack(alignment: .leading, spacing: 3) {
                Text("ЗВЁЗДНАЯ КАРТА")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0x00F0FF))
                Text("Локации кампании")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            Text("Прокачай все характеристики до лимита локации и победи её Босса, чтобы открыть следующую — враги станут сильнее, но вся твоя прокачка сохранится!")
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundColor(Color.white.opacity(0.68))

            VStack(spacing: 10) {
                ForEach(GameContent.locations) { loc in
                    let unlocked = store.isLocationUnlocked(loc.id)
                    let selected = store.selectedLocationID == loc.id
                    let cleared = store.isLocationCleared(loc.id)
                    let prevProg: (current: Int, required: Int) = loc.id > 1
                        ? store.upgradeProgress(forLocationID: loc.id - 1)
                        : (current: 0, required: 0)
                    let prevBossDone = loc.id > 1 ? store.isLocationCleared(loc.id - 1) : true

                    Button {
                        guard unlocked else {
                            HapticManager.shared.playerDamage()
                            return
                        }
                        HapticManager.shared.uiTap()
                        SoundEngine.shared.playUiTap()
                        store.selectLocation(loc.id)
                        gameState.scene?.enterTitleMode()
                        gameState.closeSheet()
                    } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                HStack(spacing: 8) {
                                    Text("\(loc.id)")
                                        .font(.system(size: 13, weight: .black, design: .rounded))
                                        .foregroundColor(unlocked ? .white : Color.white.opacity(0.45))
                                        .frame(width: 26, height: 26)
                                        .background(unlocked ? loc.accentColor.opacity(0.28) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(loc.name)
                                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                                            .foregroundColor(unlocked ? .white : Color.white.opacity(0.55))
                                        Text(loc.subtitle)
                                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                            .foregroundColor(Color.white.opacity(0.58))
                                    }
                                }

                                Spacer()

                                if !unlocked {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(Color.white.opacity(0.42))
                                } else if selected {
                                    Text("ВЫБРАНА")
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundColor(loc.accentColor)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(loc.accentColor.opacity(0.18), in: Capsule())
                                } else if cleared {
                                    Text("ПРОЙДЕНА ✓")
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundColor(Color(hex: 0x26F7A8))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color(hex: 0x26F7A8, opacity: 0.16), in: Capsule())
                                } else {
                                    Text("ОТКРЫТА")
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.white.opacity(0.14), in: Capsule())
                                }
                            }

                            HStack(spacing: 10) {
                                statTag("Враги ×\(String(format: "%.1f", loc.enemyHPMult))", color: Color(hex: 0xFF4D6D))
                                statTag("Очки ×\(String(format: "%.1f", loc.rewardMult))", color: Color(hex: 0x00F0FF))
                                statTag("Лимит Ур.\(loc.maxUpgradeCap)", color: Color(hex: 0xFFBE2E))
                            }

                            if !unlocked && loc.id == store.highestUnlockedLocation + 1 {
                                Text("Чтобы открыть: прокачка в Лок. \(loc.id - 1) (\(prevProg.current)/\(prevProg.required)) и Босс \(prevBossDone ? "✓" : "✗")")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color(hex: 0xFFE38E))
                            }
                        }
                        .padding(13)
                        .background(
                            selected ? loc.accentColor.opacity(0.12) : Color.white.opacity(unlocked ? 0.05 : 0.025),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(selected ? loc.accentColor : Color.white.opacity(unlocked ? 0.15 : 0.08), lineWidth: selected ? 1.5 : 1)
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
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(ScalePressStyle())
        }
    }

    private func statTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .foregroundColor(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.14), in: Capsule())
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
                Text("Усиление на забег")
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
                Text("УПРАВЛЕНИЕ И ПРОГРЕСС")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(Color(hex: 0x00F0FF))
                Text("Как играть")
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            VStack(spacing: 13) {
                tipRow(num: "1", color: Color(hex: 0x00F0FF), title: "Тяни и руби в замедлении",
                       bodyText: "Зажми палец в любом месте и оттяни назад. Мир замедлится — наведи пунктир рикошетом сквозь врагов и отпусти!")
                tipRow(num: "2", color: Color(hex: 0xFFBE2E), title: "Качай ядро за очки",
                       bodyText: "Все заработанные очки сохраняются в банке! Трать их в «Прокачке» на урон, щиты, заряды рывка, молнию и множитель очков.")
                tipRow(num: "3", color: Color(hex: 0xFF4D8D), title: "6 Локаций с боссами",
                       bodyText: "В каждой локации 5 этапов и Босс. Чтобы открыть следующую локацию — победи Босса и прокачай все 8 модулей до лимита текущей локации!")
                tipRow(num: "4", color: Color(hex: 0x26F7A8), title: "Автосохранение забега",
                       bodyText: "Игра сохраняет очки и текущий этап каждые 3 секунды. Даже если свернуть или закрыть игру — сможешь продолжить с того же места!")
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
                Text("ПАУЗА • ПРОГРЕСС СОХРАНЁН")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.8)
                    .foregroundColor(Color(hex: 0x26F7A8))
                Text("Лок. \(gameState.locationID) • Этап \(gameState.stage)/\(gameState.totalStages)")
                    .font(.system(size: 22, weight: .black, design: .rounded))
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
                    gameState.saveAndReturnToTitle()
                } label: {
                    Text("Сохранить и в меню")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(Color(hex: 0x8CF5FF))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Color(hex: 0x00F0FF, opacity: 0.12), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color(hex: 0x00F0FF, opacity: 0.35), lineWidth: 1))
                }
                .buttonStyle(ScalePressStyle())

                Button {
                    gameState.startNewRun()
                } label: {
                    Text("Начать локацию заново")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.65))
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

// MARK: - Victory & Game Over Run Summary Overlay

struct RunSummaryOverlayView: View {
    @ObservedObject var gameState: GameState
    @ObservedObject var store: SaveStore

    var body: some View {
        let res = gameState.lastResult ?? RunResult(
            locationID: 1,
            locationName: "Пояс Осколков",
            stageReached: 1,
            totalStages: 5,
            victory: false,
            scoreEarned: 0,
            maxCombo: 0,
            kills: 0,
            dustEarned: 0,
            isNewRecord: false,
            unlockedNextLocationName: nil
        )
        let prog = store.upgradeProgress(forLocationID: store.highestUnlockedLocation)

        GlassModalCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(res.victory ? "ЛОКАЦИЯ \(res.locationID) ЗАЧИЩЕНА!" : "ЗАБЕГ ЗАВЕРШЁН")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(2.0)
                    .foregroundColor(res.victory ? Color(hex: 0x26F7A8) : Color(hex: 0xFF4D8D))
                Text(res.victory ? "Победа!" : "Ядро разрушено")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }

            // Unlocked Next Location Celebration Banner!
            if let unlocked = res.unlockedNextLocationName {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Color(hex: 0xFFD24D))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ОТКРЫТА НОВАЯ ЛОКАЦИЯ!")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .tracking(1.3)
                            .foregroundColor(Color(hex: 0xFFE38E))
                        Text(unlocked)
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                    }
                    Spacer()
                }
                .padding(12)
                .background(
                    LinearGradient(
                        colors: [Color(hex: 0xFFBE2E, opacity: 0.24), Color(hex: 0xFF3B7F, opacity: 0.16)],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color(hex: 0xFFBE2E, opacity: 0.65), lineWidth: 1.2))
            }

            VStack(spacing: 5) {
                Text("ОЧКОВ ДОБАВЛЕНО В БАНК")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.6)
                    .foregroundColor(Color.white.opacity(0.6))
                Text("+\(res.scoreEarned)")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(
                            colors: res.victory ? [Color(hex: 0xD9FFE8), Color(hex: 0x26F7A8)] : [.white, Color(hex: 0x92F5FF)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Text("Всего в банке: \(store.pointsBank)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: 0x8CF5FF))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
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
                resultCell(label: "Этап", value: "\(res.stageReached)/\(res.totalStages)", accent: false)
                resultCell(label: "Макс. комбо", value: "x\(res.maxCombo)", accent: false)
                resultCell(label: "Уничтожено", value: "\(res.kills)", accent: false)
                resultCell(label: "Пыль", value: "+\(res.dustEarned)", accent: true)
            }

            if res.victory && res.unlockedNextLocationName == nil && store.highestUnlockedLocation < GameContent.locations.count {
                Text("Босс повержен! Докачай все модули (\(prog.current)/\(prog.required)), чтобы открыть Локацию \(store.highestUnlockedLocation + 1).")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(hex: 0xFFE38E))
            }

            VStack(spacing: 10) {
                if store.canAffordAnyUpgrade {
                    Button {
                        gameState.openUpgrades()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.circle.fill")
                                .font(.system(size: 18, weight: .bold))
                            Text("Прокачаться за очки")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0xF59E0B), Color(hex: 0xEC4899)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                    }
                    .buttonStyle(ScalePressStyle())
                }

                Button {
                    gameState.startNewRun()
                } label: {
                    Text(res.unlockedNextLocationName != nil ? "В новую Локацию \(store.selectedLocationID)!" : "Ещё раз • Локация \(store.selectedLocationID)")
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
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                }
                .buttonStyle(ScalePressStyle())

                HStack(spacing: 10) {
                    Button {
                        gameState.openUpgrades()
                    } label: {
                        Text("Прокачка")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    .buttonStyle(ScalePressStyle())

                    Button {
                        gameState.saveAndReturnToTitle()
                    } label: {
                        Text("В меню")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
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
                .font(.system(size: 18, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(accent ? Color(hex: 0xFFD966) : .white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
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
