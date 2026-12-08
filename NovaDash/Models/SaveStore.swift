import Foundation
import Combine

@MainActor
final class SaveStore: ObservableObject {
    static let shared = SaveStore()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let highScore = "nd_highScore"
        static let bestCombo = "nd_bestCombo"
        static let pointsBank = "nd_pointsBank_v2"
        static let stardust = "nd_stardust"
        static let upgradeLevels = "nd_upgradeLevels_v2"
        static let selectedLocationID = "nd_selectedLocationID_v2"
        static let highestUnlockedLocation = "nd_highestUnlockedLocation_v2"
        static let clearedLocations = "nd_clearedLocations_v2"
        static let savedSnapshot = "nd_savedSnapshot_v2"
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
    @Published var bestCombo: Int
    @Published var pointsBank: Int
    @Published var stardust: Int
    @Published var upgradeLevels: [UpgradeID: Int]
    @Published var selectedLocationID: Int
    @Published var highestUnlockedLocation: Int
    @Published var clearedLocations: Set<Int>
    @Published var savedSnapshot: SavedRunSnapshot?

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

    var selectedLocation: LocationDefinition {
        GameContent.location(for: selectedLocationID)
    }

    /// Current upgrade level cap determined by the highest unlocked location
    var currentUpgradeCap: Int {
        GameContent.location(for: highestUnlockedLocation).maxUpgradeCap
    }

    func upgradeLevel(_ id: UpgradeID) -> Int {
        upgradeLevels[id] ?? 0
    }

    /// Total upgrade levels bought across all 8 upgrades (clamped to a location's cap)
    func upgradeProgress(forLocationID locID: Int) -> (current: Int, required: Int) {
        let cap = GameContent.location(for: locID).maxUpgradeCap
        var cur = 0
        for id in UpgradeID.allCases {
            cur += min(cap, upgradeLevel(id))
        }
        return (cur, cap * UpgradeID.allCases.count)
    }

    func isMaxedOut(forLocationID locID: Int) -> Bool {
        let prog = upgradeProgress(forLocationID: locID)
        return prog.current >= prog.required
    }

    func isLocationUnlocked(_ locID: Int) -> Bool {
        return locID <= highestUnlockedLocation
    }

    func isLocationCleared(_ locID: Int) -> Bool {
        return clearedLocations.contains(locID)
    }

    /// True if the player can afford at least one upgrade right now
    var canAffordAnyUpgrade: Bool {
        let cap = currentUpgradeCap
        for upg in GameContent.upgrades {
            let lvl = upgradeLevel(upg.id)
            if lvl < cap && pointsBank >= upg.cost(forCurrentLevel: lvl) {
                return true
            }
        }
        return false
    }

    private init() {
        self.highScore = defaults.integer(forKey: Keys.highScore)
        self.bestCombo = defaults.integer(forKey: Keys.bestCombo)
        self.pointsBank = defaults.integer(forKey: Keys.pointsBank)
        self.stardust = defaults.integer(forKey: Keys.stardust)

        var loadedUpgrades: [UpgradeID: Int] = [:]
        if let rawDict = defaults.dictionary(forKey: Keys.upgradeLevels) as? [String: Int] {
            for (k, v) in rawDict {
                if let id = UpgradeID(rawValue: k) {
                    loadedUpgrades[id] = max(0, min(GameContent.absoluteMaxUpgradeLevel, v))
                }
            }
        }
        self.upgradeLevels = loadedUpgrades

        let savedHighest = max(1, min(GameContent.locations.count, defaults.integer(forKey: Keys.highestUnlockedLocation)))
        self.highestUnlockedLocation = savedHighest

        let savedSelected = max(1, min(savedHighest, defaults.integer(forKey: Keys.selectedLocationID)))
        self.selectedLocationID = savedSelected

        let clearedArr = defaults.array(forKey: Keys.clearedLocations) as? [Int] ?? []
        self.clearedLocations = Set(clearedArr)

        if let snapData = defaults.data(forKey: Keys.savedSnapshot),
           let snap = try? JSONDecoder().decode(SavedRunSnapshot.self, from: snapData) {
            self.savedSnapshot = snap
        } else {
            self.savedSnapshot = nil
        }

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

        // Re-check unlock progression in case already qualified
        _ = checkAndUnlockNextLocation()
    }

    // MARK: - Live Banking & Autosave

    /// Immediately banks newly earned points & stardust during gameplay so crashes never lose currency!
    func bankIncremental(points: Int, dust: Int, kills: Int, combo: Int) {
        if points > 0 {
            pointsBank += points
            defaults.set(pointsBank, forKey: Keys.pointsBank)
        }
        if dust > 0 {
            stardust += dust
            defaults.set(stardust, forKey: Keys.stardust)
        }
        if kills > 0 {
            totalKills += kills
            defaults.set(totalKills, forKey: Keys.totalKills)
        }
        if combo > bestCombo {
            bestCombo = combo
            defaults.set(bestCombo, forKey: Keys.bestCombo)
        }
    }

    func saveRunSnapshot(_ snapshot: SavedRunSnapshot) {
        savedSnapshot = snapshot
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: Keys.savedSnapshot)
        }
    }

    func clearRunSnapshot() {
        savedSnapshot = nil
        defaults.removeObject(forKey: Keys.savedSnapshot)
    }

    // MARK: - Upgrades & Locations

    @discardableResult
    func buyUpgrade(_ id: UpgradeID) -> (bought: Bool, unlockedLocationName: String?) {
        let def = GameContent.upgrade(for: id)
        let current = upgradeLevel(id)
        let cap = currentUpgradeCap
        guard current < cap else { return (false, nil) }

        let price = def.cost(forCurrentLevel: current)
        guard pointsBank >= price else { return (false, nil) }

        pointsBank -= price
        upgradeLevels[id] = current + 1

        var rawDict: [String: Int] = [:]
        for (k, v) in upgradeLevels { rawDict[k.rawValue] = v }
        defaults.set(pointsBank, forKey: Keys.pointsBank)
        defaults.set(rawDict, forKey: Keys.upgradeLevels)

        let unlocked = checkAndUnlockNextLocation()
        defaults.synchronize()
        return (true, unlocked)
    }

    func selectLocation(_ locID: Int) {
        guard isLocationUnlocked(locID) else { return }
        selectedLocationID = locID
        defaults.set(locID, forKey: Keys.selectedLocationID)
        defaults.synchronize()
    }

    @discardableResult
    func checkAndUnlockNextLocation() -> String? {
        guard highestUnlockedLocation < GameContent.locations.count else { return nil }
        let curLoc = highestUnlockedLocation
        // To unlock next location: clear the current location's Boss AND max out all upgrades in it!
        if clearedLocations.contains(curLoc) && isMaxedOut(forLocationID: curLoc) {
            highestUnlockedLocation = curLoc + 1
            selectedLocationID = highestUnlockedLocation
            defaults.set(highestUnlockedLocation, forKey: Keys.highestUnlockedLocation)
            defaults.set(selectedLocationID, forKey: Keys.selectedLocationID)
            defaults.synchronize()
            return GameContent.location(for: highestUnlockedLocation).name
        }
        return nil
    }

    func recordRunCompletion(
        locationID: Int,
        stageReached: Int,
        victory: Bool,
        runScore: Int,
        maxCombo: Int,
        kills: Int,
        dustEarned: Int
    ) -> RunResult {
        clearRunSnapshot()

        let isNewRecord = runScore > highScore && runScore > 0
        if runScore > highScore {
            highScore = runScore
            defaults.set(highScore, forKey: Keys.highScore)
        }
        if maxCombo > bestCombo {
            bestCombo = maxCombo
            defaults.set(bestCombo, forKey: Keys.bestCombo)
        }

        totalRuns += 1
        defaults.set(totalRuns, forKey: Keys.totalRuns)

        var unlockedName: String? = nil
        if victory {
            clearedLocations.insert(locationID)
            defaults.set(Array(clearedLocations), forKey: Keys.clearedLocations)
            unlockedName = checkAndUnlockNextLocation()
        }

        defaults.synchronize()

        let loc = GameContent.location(for: locationID)
        return RunResult(
            locationID: locationID,
            locationName: loc.name,
            stageReached: stageReached,
            totalStages: loc.stagesCount,
            victory: victory,
            scoreEarned: runScore,
            maxCombo: maxCombo,
            kills: kills,
            dustEarned: dustEarned,
            isNewRecord: isNewRecord,
            unlockedNextLocationName: unlockedName
        )
    }

    func unlockOrEquipSkin(_ skin: CoreSkin) -> Bool {
        if unlockedSkins.contains(skin.id) {
            activeSkinID = skin.id
            defaults.set(activeSkinID, forKey: Keys.activeSkin)
            defaults.synchronize()
            return true
        }
        guard stardust >= skin.cost else { return false }
        stardust -= skin.cost
        unlockedSkins.insert(skin.id)
        activeSkinID = skin.id
        defaults.set(stardust, forKey: Keys.stardust)
        defaults.set(Array(unlockedSkins), forKey: Keys.unlockedSkins)
        defaults.set(activeSkinID, forKey: Keys.activeSkin)
        defaults.synchronize()
        return true
    }
}
