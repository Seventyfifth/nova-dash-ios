import Foundation
import SwiftUI
import UIKit

// MARK: - Color Helpers

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

// MARK: - Game Phase & Modal

enum GamePhase: Equatable {
    case title
    case playing
    case paused
    case perkDraft
    case stageVictory
    case gameOver
}

enum ActiveSheet: Equatable {
    case none
    case upgrades
    case locations
    case hangar
    case howToPlay
}

// MARK: - Permanent Upgrades (Bought with Points)

enum UpgradeID: String, CaseIterable, Identifiable, Codable, Hashable {
    case attackPower
    case shieldArmor
    case dashEnergy
    case chronoCore
    case ricochetForce
    case plasmaRadius
    case staticArc
    case scoreMultiplier

    var id: String { rawValue }
}

struct UpgradeDefinition: Identifiable {
    let id: UpgradeID
    let name: String
    let symbol: String
    let accentHex: UInt32
    let baseCost: Int
    let costGrowth: Double
    let shortEffect: (Int) -> String
    let nextEffect: (Int) -> String

    func cost(forCurrentLevel level: Int) -> Int {
        let raw = Double(baseCost) * pow(costGrowth, Double(level))
        return max(baseCost, Int((raw / 10.0).rounded()) * 10)
    }
}

// MARK: - Locations (Campaign Worlds)

struct LocationDefinition: Identifiable, Equatable {
    let id: Int // 1...6
    let name: String
    let subtitle: String
    let stagesCount: Int
    let maxUpgradeCap: Int
    let enemyHPMult: Double
    let enemySpeedMult: Double
    let rewardMult: Double
    let bossName: String
    let nebulaHex: UInt32
    let accentHex: UInt32
    let borderHex: UInt32

    var accentColor: Color { Color(hex: accentHex) }
    var nebulaUIColor: UIColor { UIColor(hex: nebulaHex) }
    var borderUIColor: UIColor { UIColor(hex: borderHex, alpha: 0.30) }
}

// MARK: - Crash-Safe Run Snapshot

struct SavedRunSnapshot: Codable, Equatable {
    let locationID: Int
    let stage: Int
    let runScore: Int
    let runDust: Int
    let hp: Int
    let maxHP: Int
    let kills: Int
    let maxCombo: Int
    let dashCharge: Double
    let activePerks: [String: Int]
    let savedAt: TimeInterval
}

// MARK: - Skins

struct CoreSkin: Identifiable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let cost: Int
    let coreHex: UInt32
    let primaryHex: UInt32
    let secondaryHex: UInt32
    let accentHex: UInt32

    var coreUIColor: UIColor { UIColor(hex: coreHex) }
    var primaryUIColor: UIColor { UIColor(hex: primaryHex) }
    var secondaryUIColor: UIColor { UIColor(hex: secondaryHex) }
    var accentUIColor: UIColor { UIColor(hex: accentHex) }

    var primaryColor: Color { Color(hex: primaryHex) }
    var secondaryColor: Color { Color(hex: secondaryHex) }
    var accentColor: Color { Color(hex: accentHex) }
}

// MARK: - In-Run Perks

enum PerkRarity: String {
    case common
    case rare
    case epic

    var borderColor: Color {
        switch self {
        case .common: return Color.white.opacity(0.20)
        case .rare:   return Color(hex: 0x00F0FF, opacity: 0.55)
        case .epic:   return Color(hex: 0xFFBE2E, opacity: 0.65)
        }
    }

    var badgeText: String {
        switch self {
        case .common: return "БАЗОВЫЙ"
        case .rare:   return "РЕДКИЙ"
        case .epic:   return "ЭПИЧЕСКИЙ"
        }
    }

    var accentColor: Color {
        switch self {
        case .common: return Color(hex: 0x8CE7FF)
        case .rare:   return Color(hex: 0x00F0FF)
        case .epic:   return Color(hex: 0xFFBE2E)
        }
    }
}

enum PerkID: String, CaseIterable, Identifiable, Hashable {
    case chainLightning
    case shockwave
    case bladeTrail
    case chronoFocus
    case supernova
    case homingSparks
    case vampiric
    case heavyCore
    case magnetSurge
    case extraShield

    var id: String { rawValue }
}

struct PerkDefinition: Identifiable {
    let id: PerkID
    let name: String
    let symbol: String
    let rarity: PerkRarity
    let maxStack: Int
    let descriptionForLevel: (Int) -> String
}

// MARK: - Enemies & Stages

enum EnemyKind {
    case shard
    case miniShard
    case spinner
    case aegis
    case sniper
    case novaBomb
    case splitter
    case boss
}

struct StageEnemySpawn {
    let kind: EnemyKind
    let bossTier: Int
    let bossName: String

    init(_ kind: EnemyKind, bossTier: Int = 1, bossName: String = "") {
        self.kind = kind
        self.bossTier = bossTier
        self.bossName = bossName
    }
}

struct StageSpec {
    let location: LocationDefinition
    let stage: Int // 1...5
    let isBoss: Bool
    let spawns: [StageEnemySpawn]
}

// MARK: - Run Summary

struct RunResult: Equatable {
    let locationID: Int
    let locationName: String
    let stageReached: Int
    let totalStages: Int
    let victory: Bool
    let scoreEarned: Int
    let maxCombo: Int
    let kills: Int
    let dustEarned: Int
    let isNewRecord: Bool
    let unlockedNextLocationName: String?
}

// MARK: - Game Content Catalog

enum GameContent {
    static let absoluteMaxUpgradeLevel = 20

    static let locations: [LocationDefinition] = [
        LocationDefinition(
            id: 1,
            name: "Пояс Осколков",
            subtitle: "Орбитальный сектор • Базовая угроза",
            stagesCount: 5,
            maxUpgradeCap: 3,
            enemyHPMult: 1.0,
            enemySpeedMult: 1.0,
            rewardMult: 1.0,
            bossName: "ЯДРО ЗАТМЕНИЯ",
            nebulaHex: 0x162C6E,
            accentHex: 0x00F0FF,
            borderHex: 0x38BDF8
        ),
        LocationDefinition(
            id: 2,
            name: "Янтарный Реактор",
            subtitle: "Раскалённые пушки и щитовые стражи",
            stagesCount: 5,
            maxUpgradeCap: 6,
            enemyHPMult: 1.85,
            enemySpeedMult: 1.12,
            rewardMult: 1.85,
            bossName: "СОЛНЕЧНЫЙ СТРАЖ",
            nebulaHex: 0x5A2C0A,
            accentHex: 0xFFAE2B,
            borderHex: 0xFFB84D
        ),
        LocationDefinition(
            id: 3,
            name: "Неоновая Бездна",
            subtitle: "Лазерные снайперы и плотные рои",
            stagesCount: 5,
            maxUpgradeCap: 9,
            enemyHPMult: 3.1,
            enemySpeedMult: 1.24,
            rewardMult: 3.2,
            bossName: "ТИТАН ПРИЗМЫ",
            nebulaHex: 0x520F46,
            accentHex: 0xFF3BA7,
            borderHex: 0xFF5EB8
        ),
        LocationDefinition(
            id: 4,
            name: "Изумрудный Разлом",
            subtitle: "Элитные сплиттеры и цепные мины",
            stagesCount: 5,
            maxUpgradeCap: 12,
            enemyHPMult: 4.9,
            enemySpeedMult: 1.35,
            rewardMult: 5.5,
            bossName: "ИЗУМРУДНЫЙ ЖНЕЦ",
            nebulaHex: 0x0A4A36,
            accentHex: 0x26F7A8,
            borderHex: 0x34D399
        ),
        LocationDefinition(
            id: 5,
            name: "Шторм Пустоты",
            subtitle: "Сверхбыстрые враги и ураганный огонь",
            stagesCount: 5,
            maxUpgradeCap: 15,
            enemyHPMult: 7.8,
            enemySpeedMult: 1.46,
            rewardMult: 9.2,
            bossName: "АРХОНТ ПУСТОТЫ",
            nebulaHex: 0x2F1166,
            accentHex: 0xA855F7,
            borderHex: 0xC084FC
        ),
        LocationDefinition(
            id: 6,
            name: "Сердце Сверхновой",
            subtitle: "Финальная цитадель • Максимальная мощь",
            stagesCount: 5,
            maxUpgradeCap: 20,
            enemyHPMult: 12.0,
            enemySpeedMult: 1.58,
            rewardMult: 15.0,
            bossName: "ПОЖИРАТЕЛЬ ЗВЁЗД",
            nebulaHex: 0x5C1515,
            accentHex: 0xFFD24D,
            borderHex: 0xFBBF24
        )
    ]

    static func location(for id: Int) -> LocationDefinition {
        locations.first(where: { $0.id == id }) ?? locations[0]
    }

    static let upgrades: [UpgradeDefinition] = [
        UpgradeDefinition(
            id: .attackPower,
            name: "Сила удара",
            symbol: "bolt.horizontal.fill",
            accentHex: 0xFF4D6D,
            baseCost: 140,
            costGrowth: 1.44,
            shortEffect: { lvl in
                let dmg = 1.0 + Double(lvl) * 0.55
                return String(format: "Урон рывка: %.1f", dmg)
            },
            nextEffect: { _ in "+0.55 к урону рывка" }
        ),
        UpgradeDefinition(
            id: .shieldArmor,
            name: "Броня ядра",
            symbol: "shield.fill",
            accentHex: 0x38BDF8,
            baseCost: 160,
            costGrowth: 1.46,
            shortEffect: { lvl in
                let shields = 4 + (lvl + 1) / 3
                let grace = 1.2 + Double(lvl) * 0.08
                return String(format: "%d щит. • %.1fс защита", shields, grace)
            },
            nextEffect: { lvl in
                let nextShield = ((lvl + 2) / 3) > ((lvl + 1) / 3)
                return nextShield ? "+1 макс. щит и +0.08с защиты" : "+0.08с неуязвимости после удара"
            }
        ),
        UpgradeDefinition(
            id: .dashEnergy,
            name: "Реактор рывков",
            symbol: "flame.fill",
            accentHex: 0x00F0FF,
            baseCost: 150,
            costGrowth: 1.45,
            shortEffect: { lvl in
                let charges = 3 + (lvl >= 6 ? 1 : 0) + (lvl >= 12 ? 1 : 0)
                let pct = lvl * 12
                return "\(charges) зар. • +\(pct)% скорость"
            },
            nextEffect: { lvl in
                if lvl + 1 == 6 || lvl + 1 == 12 {
                    return "+1 доп. заряд рывка и +12% зарядки!"
                }
                return "+12% к скорости заряда рывков"
            }
        ),
        UpgradeDefinition(
            id: .chronoCore,
            name: "Хроно-ядро",
            symbol: "hourglass",
            accentHex: 0xA855F7,
            baseCost: 130,
            costGrowth: 1.43,
            shortEffect: { lvl in
                let bounces = lvl >= 3 ? 2 : 1
                let pct = lvl * 10
                return "\(bounces) отск. прицел • +\(pct)% время"
            },
            nextEffect: { lvl in
                if lvl + 1 == 3 {
                    return "Открывает 2-й рикошет в прицеле!"
                }
                return "+10% к длительности замедления"
            }
        ),
        UpgradeDefinition(
            id: .ricochetForce,
            name: "Мощь рикошета",
            symbol: "arrow.triangle.2.circlepath",
            accentHex: 0xFFBE2E,
            baseCost: 145,
            costGrowth: 1.44,
            shortEffect: { lvl in
                let bonus = 35 + lvl * 18
                return "+\(bonus)% урон за отскок"
            },
            nextEffect: { lvl in
                if lvl + 1 == 4 {
                    return "+18% урона + ударная волна от стен!"
                }
                return "+18% к бонусному урону рикошета"
            }
        ),
        UpgradeDefinition(
            id: .plasmaRadius,
            name: "Плазменная аура",
            symbol: "circle.dashed",
            accentHex: 0xFF3BA7,
            baseCost: 135,
            costGrowth: 1.43,
            shortEffect: { lvl in
                let pct = lvl * 6
                let pierce = lvl >= 5 ? " • Пробой щита" : ""
                return "+\(pct)% радиус удара\(pierce)"
            },
            nextEffect: { lvl in
                if lvl + 1 == 5 {
                    return "+6% радиуса + пробитие щитов Стражей!"
                }
                return "+6% к радиусу поражения рывка"
            }
        ),
        UpgradeDefinition(
            id: .staticArc,
            name: "Разряд Теслы",
            symbol: "bolt.fill",
            accentHex: 0x67E8F9,
            baseCost: 170,
            costGrowth: 1.46,
            shortEffect: { lvl in
                if lvl == 0 { return "Не открыто" }
                let dmg = 0.4 + Double(lvl) * 0.35
                return String(format: "Молния при ударе (%.1f ур.)", dmg)
            },
            nextEffect: { lvl in
                lvl == 0 ? "Бьёт молнией соседа при каждом ударе" : "+0.35 урона пассивной молнии"
            }
        ),
        UpgradeDefinition(
            id: .scoreMultiplier,
            name: "Звёздный магнит",
            symbol: "sparkle",
            accentHex: 0x26F7A8,
            baseCost: 120,
            costGrowth: 1.42,
            shortEffect: { lvl in
                let pct = lvl * 18
                return "+\(pct)% к очкам и пыли"
            },
            nextEffect: { _ in "+18% ко всем очкам и звёздной пыли" }
        )
    ]

    static func upgrade(for id: UpgradeID) -> UpgradeDefinition {
        upgrades.first(where: { $0.id == id }) ?? upgrades[0]
    }

    static let skins: [CoreSkin] = [
        CoreSkin(
            id: "solaris",
            name: "Солярис",
            subtitle: "Электрический циан и солнечное золото",
            cost: 0,
            coreHex: 0xFFFFFF,
            primaryHex: 0x00F0FF,
            secondaryHex: 0xFFBE2E,
            accentHex: 0xFF3B7F
        ),
        CoreSkin(
            id: "sakura",
            name: "Сакура Неон",
            subtitle: "Розовая плазма и фиолетовые искры",
            cost: 120,
            coreHex: 0xFFF5FB,
            primaryHex: 0xFF4DA6,
            secondaryHex: 0xFFB3DF,
            accentHex: 0x9B5CFF
        ),
        CoreSkin(
            id: "emerald",
            name: "Изумрудный Импульс",
            subtitle: "Кислотный изумруд и мятный разряд",
            cost: 220,
            coreHex: 0xF0FFF9,
            primaryHex: 0x26F7A8,
            secondaryHex: 0x00E5FF,
            accentHex: 0xD9FF4D
        ),
        CoreSkin(
            id: "amethyst",
            name: "Аметист Бездны",
            subtitle: "Ультрафиолет и космический индиго",
            cost: 350,
            coreHex: 0xF7F2FF,
            primaryHex: 0xA76BFF,
            secondaryHex: 0x52E5FF,
            accentHex: 0xFF5EB8
        ),
        CoreSkin(
            id: "supernova",
            name: "Сверхновая",
            subtitle: "Расплавленное золото и ослепительный белый",
            cost: 500,
            coreHex: 0xFFFFFF,
            primaryHex: 0xFFD24D,
            secondaryHex: 0xFF6F3B,
            accentHex: 0x00F0FF
        )
    ]

    static func skin(for id: String) -> CoreSkin {
        skins.first(where: { $0.id == id }) ?? skins[0]
    }

    static let perks: [PerkDefinition] = [
        PerkDefinition(
            id: .chainLightning,
            name: "Цепная молния",
            symbol: "bolt.fill",
            rarity: .rare,
            maxStack: 4,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Удар рывком бьёт молнией в 2 ближайших врагов."
                : "Молния сильнее и поражает до \(2 + lvl) врагов."
            }
        ),
        PerkDefinition(
            id: .shockwave,
            name: "Ударная волна",
            symbol: "burst.fill",
            rarity: .rare,
            maxStack: 4,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Каждый отскок от стены выпускает ударное кольцо энергии."
                : "Радиус и урон волны при рикошете увеличены (ур. \(lvl + 1))."
            }
        ),
        PerkDefinition(
            id: .bladeTrail,
            name: "Плазменный след",
            symbol: "flame.fill",
            rarity: .rare,
            maxStack: 3,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Рывок оставляет раскалённый шлейф, разрезающий врагов."
                : "Шлейф шире, держится дольше и наносит больше урона."
            }
        ),
        PerkDefinition(
            id: .chronoFocus,
            name: "Хроно-фокус",
            symbol: "hourglass",
            rarity: .epic,
            maxStack: 3,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Глубже замедление, 2 отскока в прицеле и +35% к урону рикошета."
                : "Ещё дольше замедление и +\(35 * (lvl + 1))% к урону рикошета."
            }
        ),
        PerkDefinition(
            id: .supernova,
            name: "Сверхновая",
            symbol: "sparkles",
            rarity: .epic,
            maxStack: 3,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Сбей 3 врагов за один рывок — прогремит мощнейший взрыв."
                : "Взрыв Сверхновой ещё мощнее и накрывает пол-арены."
            }
        ),
        PerkDefinition(
            id: .homingSparks,
            name: "Искры-охотники",
            symbol: "star.fill",
            rarity: .common,
            maxStack: 4,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Каждый рывок выпускает 2 самонаводящиеся звёздные искры."
                : "Запускает \(2 + lvl) самонаводящиеся искры при рывке."
            }
        ),
        PerkDefinition(
            id: .vampiric,
            name: "Вампиризм комбо",
            symbol: "heart.fill",
            rarity: .epic,
            maxStack: 2,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Комбо x5 восстанавливает +1 щит (1 раз за этап)."
                : "Порог лечения снижен до комбо x4 (1 раз за этап)."
            }
        ),
        PerkDefinition(
            id: .heavyCore,
            name: "Тяжёлое ядро",
            symbol: "diamond.fill",
            rarity: .rare,
            maxStack: 3,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "+35% к урону рывка, шире аура и пробитие щитов Стражей."
                : "Ещё +35% к урону рывка и увеличенный радиус удара."
            }
        ),
        PerkDefinition(
            id: .magnetSurge,
            name: "Магнитный вихрь",
            symbol: "hurricane",
            rarity: .common,
            maxStack: 3,
            descriptionForLevel: { lvl in
                lvl == 0
                ? "Притягивает пыль со всей арены и ускоряет рывки на +30%."
                : "Ускоряет заряд рывков ещё на +25% и даёт бонус к очкам."
            }
        ),
        PerkDefinition(
            id: .extraShield,
            name: "Усиленный щит",
            symbol: "shield.fill",
            rarity: .common,
            maxStack: 4,
            descriptionForLevel: { _ in
                "+1 к максимуму щита и немедленно восстанавливает 2 заряда."
            }
        )
    ]

    static func perk(for id: PerkID) -> PerkDefinition {
        perks.first(where: { $0.id == id }) ?? perks[0]
    }

    static func pickPerkChoices(currentPerks: [PerkID: Int], count: Int = 3, isBossReward: Bool = false) -> [PerkDefinition] {
        var pool = perks.filter { (currentPerks[$0.id] ?? 0) < $0.maxStack }
        var result: [PerkDefinition] = []

        while result.count < count && !pool.isEmpty {
            let weights: [Double] = pool.map { p in
                if isBossReward {
                    switch p.rarity {
                    case .epic: return 3.2
                    case .rare: return 2.2
                    case .common: return 0.9
                    }
                } else {
                    switch p.rarity {
                    case .epic: return 1.15
                    case .rare: return 1.55
                    case .common: return 1.80
                    }
                }
            }
            let total = weights.reduce(0, +)
            guard total > 0 else { break }
            var roll = Double.random(in: 0..<total)
            var chosenIndex = 0
            for (idx, w) in weights.enumerated() {
                roll -= w
                if roll <= 0 {
                    chosenIndex = idx
                    break
                }
            }
            result.append(pool.remove(at: chosenIndex))
        }
        return result
    }

    static func generateStage(locationID: Int, stage: Int) -> StageSpec {
        let loc = location(for: locationID)
        let clampedStage = max(1, min(loc.stagesCount, stage))
        let isBoss = clampedStage == loc.stagesCount

        if isBoss {
            var bossSpawns: [StageEnemySpawn] = [
                StageEnemySpawn(.boss, bossTier: loc.id, bossName: loc.bossName),
                StageEnemySpawn(.novaBomb),
                StageEnemySpawn(.shard),
                StageEnemySpawn(.shard)
            ]
            if loc.id >= 3 {
                bossSpawns.append(StageEnemySpawn(.spinner))
            }
            if loc.id >= 5 {
                bossSpawns.append(StageEnemySpawn(.novaBomb))
            }
            return StageSpec(location: loc, stage: clampedStage, isBoss: true, spawns: bossSpawns)
        }

        var spawns: [StageEnemySpawn] = []
        let locIndex = loc.id

        // Tailored composition per location + stage
        let shardCount = 3 + clampedStage + (locIndex >= 4 ? 1 : 0)
        for _ in 0..<shardCount {
            spawns.append(StageEnemySpawn(.shard))
        }

        if clampedStage >= 2 || locIndex >= 2 {
            let spinners = min(4, 1 + (clampedStage / 2) + (locIndex >= 3 ? 1 : 0))
            for _ in 0..<spinners { spawns.append(StageEnemySpawn(.spinner)) }
        }

        if clampedStage >= 3 || locIndex >= 2 {
            let aegisCount = min(3, (clampedStage >= 3 ? 1 : 0) + (locIndex >= 2 ? 1 : 0))
            for _ in 0..<aegisCount { spawns.append(StageEnemySpawn(.aegis)) }
        }

        if clampedStage >= 3 && locIndex >= 2 || clampedStage >= 4 {
            let snipers = min(3, 1 + (locIndex >= 4 ? 1 : 0))
            for _ in 0..<snipers { spawns.append(StageEnemySpawn(.sniper)) }
        }

        if clampedStage >= 2 && locIndex >= 3 || clampedStage >= 4 {
            let splitters = min(3, 1 + (locIndex >= 4 ? 1 : 0))
            for _ in 0..<splitters { spawns.append(StageEnemySpawn(.splitter)) }
        }

        let bombCount = (clampedStage >= 3 || locIndex >= 4) ? 2 : 1
        for _ in 0..<bombCount {
            spawns.append(StageEnemySpawn(.novaBomb))
        }

        return StageSpec(location: loc, stage: clampedStage, isBoss: false, spawns: spawns)
    }
}
