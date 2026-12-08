import Foundation
import Combine

@MainActor
final class SaveStore: ObservableObject {
    static let shared = SaveStore()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let highScore = "nd_highScore"
        static let bestWave = "nd_bestWave"
        static let bestCombo = "nd_bestCombo"
        static let stardust = "nd_stardust"
        static let unlockedSkins = "nd_unlockedSkins"
        static let activeSkin = "nd_activeSkin"
        static let soundEnabled = "nd_soundEnabled"
        static let hapticsEnabled = "nd_hapticsEnabled"
        static let slingshotAim = "nd_slingshotAim"
        static let tutorialDone = "nd_tutorialDone"
        static let totalKills = "nd_totalKills"
        static let totalRuns = "nd_totalRuns"
    }

    @Published var highScore: Int
    @Published var bestWave: Int
    @Published var bestCombo: Int
    @Published var stardust: Int
    @Published var unlockedSkins: Set<String>
    @Published var activeSkinID: String
    @Published var soundEnabled: Bool {
        didSet {
            defaults.set(soundEnabled, forKey: Keys.soundEnabled)
            SoundEngine.shared.isEnabled = soundEnabled
        }
    }
    @Published var hapticsEnabled: Bool {
        didSet {
            defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled)
            HapticManager.shared.isEnabled = hapticsEnabled
        }
    }
    @Published var slingshotAim: Bool {
        didSet {
            defaults.set(slingshotAim, forKey: Keys.slingshotAim)
        }
    }
    @Published var tutorialDone: Bool {
        didSet {
            defaults.set(tutorialDone, forKey: Keys.tutorialDone)
        }
    }
    @Published var totalKills: Int
    @Published var totalRuns: Int

    var activeSkin: CoreSkin {
        GameContent.skin(for: activeSkinID)
    }

    private init() {
        self.highScore = defaults.integer(forKey: Keys.highScore)
        self.bestWave = defaults.integer(forKey: Keys.bestWave)
        self.bestCombo = defaults.integer(forKey: Keys.bestCombo)
        self.stardust = defaults.integer(forKey: Keys.stardust)

        var skins = Set(defaults.stringArray(forKey: Keys.unlockedSkins) ?? [])
        skins.insert("solaris")
        self.unlockedSkins = skins

        let savedSkin = defaults.string(forKey: Keys.activeSkin) ?? "solaris"
        self.activeSkinID = skins.contains(savedSkin) ? savedSkin : "solaris"

        let hasSoundKey = defaults.object(forKey: Keys.soundEnabled) != nil
        self.soundEnabled = hasSoundKey ? defaults.bool(forKey: Keys.soundEnabled) : true

        let hasHapticsKey = defaults.object(forKey: Keys.hapticsEnabled) != nil
        self.hapticsEnabled = hasHapticsKey ? defaults.bool(forKey: Keys.hapticsEnabled) : true

        let hasAimKey = defaults.object(forKey: Keys.slingshotAim) != nil
        self.slingshotAim = hasAimKey ? defaults.bool(forKey: Keys.slingshotAim) : true

        self.tutorialDone = defaults.bool(forKey: Keys.tutorialDone)
        self.totalKills = defaults.integer(forKey: Keys.totalKills)
        self.totalRuns = defaults.integer(forKey: Keys.totalRuns)

        SoundEngine.shared.isEnabled = self.soundEnabled
        HapticManager.shared.isEnabled = self.hapticsEnabled
    }

    func recordRun(score: Int, wave: Int, maxCombo: Int, kills: Int, dustEarned: Int) -> RunResult {
        let isNewRecord = score > highScore && score > 0
        if score > highScore {
            highScore = score
            defaults.set(highScore, forKey: Keys.highScore)
        }
        if wave > bestWave {
            bestWave = wave
            defaults.set(bestWave, forKey: Keys.bestWave)
        }
        if maxCombo > bestCombo {
            bestCombo = maxCombo
            defaults.set(bestCombo, forKey: Keys.bestCombo)
        }
        stardust += max(0, dustEarned)
        totalKills += kills
        totalRuns += 1

        defaults.set(stardust, forKey: Keys.stardust)
        defaults.set(totalKills, forKey: Keys.totalKills)
        defaults.set(totalRuns, forKey: Keys.totalRuns)

        return RunResult(
            score: score,
            wave: wave,
            maxCombo: maxCombo,
            kills: kills,
            dustEarned: dustEarned,
            isNewRecord: isNewRecord
        )
    }

    func unlockOrEquipSkin(_ skin: CoreSkin) -> Bool {
        if unlockedSkins.contains(skin.id) {
            activeSkinID = skin.id
            defaults.set(activeSkinID, forKey: Keys.activeSkin)
            return true
        }
        guard stardust >= skin.cost else { return false }
        stardust -= skin.cost
        unlockedSkins.insert(skin.id)
        activeSkinID = skin.id
        defaults.set(stardust, forKey: Keys.stardust)
        defaults.set(Array(unlockedSkins), forKey: Keys.unlockedSkins)
        defaults.set(activeSkinID, forKey: Keys.activeSkin)
        return true
    }
}
