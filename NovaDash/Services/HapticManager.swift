import UIKit

@MainActor
final class HapticManager {
    static let shared = HapticManager()

    var isEnabled: Bool = true

    private let lightGen = UIImpactFeedbackGenerator(style: .light)
    private let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private let rigidGen = UIImpactFeedbackGenerator(style: .rigid)
    private let softGen = UIImpactFeedbackGenerator(style: .soft)
    private let selectGen = UISelectionFeedbackGenerator()
    private let notifyGen = UINotificationFeedbackGenerator()

    private init() {
        prepareAll()
    }

    func prepareAll() {
        lightGen.prepare()
        mediumGen.prepare()
        heavyGen.prepare()
        rigidGen.prepare()
        softGen.prepare()
        selectGen.prepare()
        notifyGen.prepare()
    }

    func uiTap() {
        guard isEnabled else { return }
        selectGen.selectionChanged()
        selectGen.prepare()
    }

    func aimStart() {
        guard isEnabled else { return }
        softGen.impactOccurred(intensity: 0.65)
        softGen.prepare()
    }

    func dashLaunch(power: CGFloat) {
        guard isEnabled else { return }
        let intensity = min(1.0, max(0.55, power))
        mediumGen.impactOccurred(intensity: intensity)
        mediumGen.prepare()
    }

    func ricochet() {
        guard isEnabled else { return }
        rigidGen.impactOccurred(intensity: 0.72)
        rigidGen.prepare()
    }

    func enemyHit(combo: Int, killed: Bool) {
        guard isEnabled else { return }
        if !killed {
            lightGen.impactOccurred(intensity: 0.65)
            lightGen.prepare()
            return
        }
        if combo >= 4 {
            heavyGen.impactOccurred(intensity: 0.95)
            heavyGen.prepare()
        } else {
            mediumGen.impactOccurred(intensity: 0.85)
            mediumGen.prepare()
        }
    }

    func shieldClang() {
        guard isEnabled else { return }
        rigidGen.impactOccurred(intensity: 0.95)
        rigidGen.prepare()
    }

    func explosion(big: Bool) {
        guard isEnabled else { return }
        heavyGen.impactOccurred(intensity: 1.0)
        if big {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.065) { [weak self] in
                self?.rigidGen.impactOccurred(intensity: 0.85)
            }
        }
        heavyGen.prepare()
    }

    func playerDamage() {
        guard isEnabled else { return }
        notifyGen.notificationOccurred(.error)
        notifyGen.prepare()
    }

    func waveClear() {
        guard isEnabled else { return }
        notifyGen.notificationOccurred(.success)
        notifyGen.prepare()
    }

    func bossAlert() {
        guard isEnabled else { return }
        notifyGen.notificationOccurred(.warning)
        notifyGen.prepare()
    }
}
