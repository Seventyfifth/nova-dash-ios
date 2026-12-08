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
    case gameOver
}

enum ActiveSheet: Equatable {
    case none
    case hangar
    case howToPlay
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

// MARK: - Perks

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

// MARK: - Enemies & Waves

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

struct WaveEnemySpawn {
    let kind: EnemyKind
    let bossTier: Int
    let bossName: String

    init(_ kind: EnemyKind, bossTier: Int = 1, bossName: String = "") {
        self.kind = kind
        self.bossTier = bossTier
        self.bossName = bossName
    }
}

struct WaveSpec {
    let wave: Int
    let isBoss: Bool
    let bossName: String
    let bossTier: Int
    let spawns: [WaveEnemySpawn]
}

// MARK: - Run Summary

struct RunResult: Equatable {
    let score: Int
    let wave: Int
    let maxCombo: Int
    let kills: Int
    let dustEarned: Int
    let isNewRecord: Bool
}

// MARK: - Game Content Catalog

enum GameContent {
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
                ? "Глубже замедление, прогноз 2 рикошетов и +35% к урону отскока."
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
                ? "Комбо x5 восстанавливает +1 щит (1 раз за волну)."
                : "Порог лечения снижен до комбо x4 (1 раз за волну)."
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
                ? "+1 к базовому урону рывка, шире аура и пробитие щитов Стражей."
                : "Ещё +1 к урону рывка и увеличенный радиус удара."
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
                ? "Притягивает звёздную пыль со всей арены и ускоряет рывки на +30%."
                : "Ускоряет заряд рывков ещё на +25% и даёт бонус к пыли."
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

    static let bossNames = [
        "ЯДРО ЗАТМЕНИЯ",
        "ТИТАН ПРИЗМЫ",
        "АРХОНТ ПУСТОТЫ",
        "ПОЖИРАТЕЛЬ ЗВЁЗД"
    ]

    static func generateWave(_ wave: Int) -> WaveSpec {
        if wave % 5 == 0 {
            let tier = max(1, wave / 5)
            let name = bossNames[(tier - 1) % bossNames.count]
            return WaveSpec(
                wave: wave,
                isBoss: true,
                bossName: name,
                bossTier: tier,
                spawns: [
                    WaveEnemySpawn(.boss, bossTier: tier, bossName: name),
                    WaveEnemySpawn(.novaBomb),
                    WaveEnemySpawn(.shard),
                    WaveEnemySpawn(.shard)
                ]
            )
        }

        var spawns: [WaveEnemySpawn] = []
        switch wave {
        case 1:
            spawns = [
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.novaBomb)
            ]
        case 2:
            spawns = [
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.spinner),
                WaveEnemySpawn(.spinner),
                WaveEnemySpawn(.novaBomb)
            ]
        case 3:
            spawns = [
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.aegis),
                WaveEnemySpawn(.aegis),
                WaveEnemySpawn(.spinner),
                WaveEnemySpawn(.novaBomb)
            ]
        case 4:
            spawns = [
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.shard),
                WaveEnemySpawn(.sniper),
                WaveEnemySpawn(.splitter),
                WaveEnemySpawn(.spinner),
                WaveEnemySpawn(.aegis),
                WaveEnemySpawn(.novaBomb)
            ]
        default:
            let totalBudget = min(26.0, 6.0 + Double(wave) * 1.45)
            let shardCount = min(8, 3 + Int(Double(wave) * 0.45))
            for _ in 0..<shardCount {
                spawns.append(WaveEnemySpawn(.shard))
            }
            let specials: [EnemyKind] = [.spinner, .aegis, .sniper, .splitter]
            var remaining = totalBudget - Double(shardCount)
            while remaining > 0 {
                let kind = specials.randomElement() ?? .spinner
                let cost = (kind == .sniper || kind == .aegis) ? 2.0 : 1.65
                spawns.append(WaveEnemySpawn(kind))
                remaining -= cost
            }
            let bombCount = wave >= 8 ? 2 : 1
            for _ in 0..<bombCount {
                spawns.append(WaveEnemySpawn(.novaBomb))
            }
        }

        return WaveSpec(
            wave: wave,
            isBoss: false,
            bossName: "",
            bossTier: 0,
            spawns: spawns
        )
    }
}
