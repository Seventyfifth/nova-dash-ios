import Foundation
import SwiftUI
import Combine

@MainActor
final class GameState: ObservableObject {
    @Published var phase: GamePhase = .title
    @Published var activeSheet: ActiveSheet = .none

    @Published var locationID: Int = 1
    @Published var locationName: String = "Пояс Осколков"
    @Published var stage: Int = 1
    @Published var totalStages: Int = 5

    @Published var score: Int = 0
    @Published var combo: Int = 0
    @Published var comboPulseID: Int = 0
    @Published var hp: Int = 4
    @Published var maxHP: Int = 4
    @Published var dashCharge: CGFloat = 3.0
    @Published var maxDashCharges: Int = 3
    @Published var runDust: Int = 0

    @Published var showBossBar: Bool = false
    @Published var bossName: String = ""
    @Published var bossHPFraction: Double = 1.0

    @Published var showBanner: Bool = false
    @Published var bannerTitle: String = ""
    @Published var bannerSubtitle: String = ""
    @Published var bannerIsBoss: Bool = false

    @Published var perkChoices: [PerkDefinition] = []
    @Published var perkKicker: String = "ЭТАП ПРОЙДЕН"
    @Published var activePerks: [PerkID: Int] = [:]

    @Published var lastResult: RunResult? = nil
    @Published var unlockToastMessage: String? = nil

    weak var scene: NovaDashScene?

    private var bannerTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    var sortedActivePerks: [(PerkDefinition, Int)] {
        activePerks
            .filter { $0.value > 0 }
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map { (GameContent.perk(for: $0.key), $0.value) }
    }

    func startNewRun(locationID customLocID: Int? = nil) {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        let locID = customLocID ?? SaveStore.shared.selectedLocationID
        SaveStore.shared.selectLocation(locID)
        SaveStore.shared.clearRunSnapshot()

        let loc = GameContent.location(for: locID)
        self.locationID = loc.id
        self.locationName = loc.name
        self.totalStages = loc.stagesCount
        self.stage = 1
        self.activeSheet = .none
        self.lastResult = nil
        self.phase = .playing
        scene?.startNewGame(locationID: loc.id)
    }

    func resumeSavedRun() {
        guard let snap = SaveStore.shared.savedSnapshot else {
            startNewRun()
            return
        }
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        let loc = GameContent.location(for: snap.locationID)
        self.locationID = loc.id
        self.locationName = loc.name
        self.totalStages = loc.stagesCount
        self.stage = snap.stage
        self.activeSheet = .none
        self.lastResult = nil
        self.phase = .playing
        scene?.resumeFromSnapshot(snap)
    }

    func pauseGame() {
        guard phase == .playing else { return }
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        scene?.saveProgressNow()
        phase = .paused
        scene?.setSimulationPaused(true)
    }

    func resumeGame() {
        guard phase == .paused else { return }
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        phase = .playing
        scene?.setSimulationPaused(false)
    }

    func saveAndReturnToTitle() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        if phase == .playing || phase == .paused || phase == .perkDraft {
            scene?.saveProgressNow()
        }
        activeSheet = .none
        showBossBar = false
        showBanner = false
        phase = .title
        scene?.enterTitleMode()
    }

    func openUpgrades() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        activeSheet = .upgrades
    }

    func openLocations() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        activeSheet = .locations
    }

    func openHangar() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        activeSheet = .hangar
    }

    func openHowToPlay() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        activeSheet = .howToPlay
    }

    func closeSheet() {
        HapticManager.shared.uiTap()
        SoundEngine.shared.playUiTap()
        activeSheet = .none
    }

    func selectPerk(_ perk: PerkDefinition) {
        HapticManager.shared.waveClear()
        SoundEngine.shared.playPerkPick()
        phase = .playing
        scene?.applySelectedPerk(perk.id)
    }

    func notifySkinChanged() {
        scene?.applyActiveSkin()
    }

    func showUnlockToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
            unlockToastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_400_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.35)) {
                self?.unlockToastMessage = nil
            }
        }
    }

    func presentWaveBanner(subtitle: String, title: String, isBoss: Bool) {
        bannerTask?.cancel()
        bannerSubtitle = subtitle
        bannerTitle = title
        bannerIsBoss = isBoss
        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
            showBanner = true
        }
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_550_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.32)) {
                self?.showBanner = false
            }
        }
    }

    func presentPerkDraft(choices: [PerkDefinition], kicker: String) {
        perkChoices = choices
        perkKicker = kicker
        phase = .perkDraft
    }

    func finishRun(
        locationID: Int,
        stageReached: Int,
        victory: Bool,
        scoreEarned: Int,
        maxCombo: Int,
        kills: Int,
        dustEarned: Int
    ) {
        let result = SaveStore.shared.recordRunCompletion(
            locationID: locationID,
            stageReached: stageReached,
            victory: victory,
            runScore: scoreEarned,
            maxCombo: maxCombo,
            kills: kills,
            dustEarned: dustEarned
        )
        lastResult = result
        showBossBar = false
        showBanner = false
        phase = victory ? .stageVictory : .gameOver
        if victory {
            SoundEngine.shared.playWaveClear()
            HapticManager.shared.waveClear()
        } else {
            SoundEngine.shared.playGameOver()
        }
    }
}
