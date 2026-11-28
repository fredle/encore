import UIKit

@MainActor
final class Haptics {
    static let shared = Haptics()

    /// Default true; persisted in UserDefaults key "haptics".
    var isEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: "haptics")
        }
    }

    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()
    private let selection = UISelectionFeedbackGenerator()

    private var lastPop: Double = 0
    private var lastBurst: Double = 0
    private let minGap: Double = 0.030

    private init() {
        if UserDefaults.standard.object(forKey: "haptics") == nil {
            isEnabled = true
        } else {
            isEnabled = UserDefaults.standard.bool(forKey: "haptics")
        }
    }

    func prepare() {
        guard isEnabled else { return }
        light.prepare()
        medium.prepare()
        heavy.prepare()
        rigid.prepare()
        soft.prepare()
        notification.prepare()
        selection.prepare()
    }

    /// Live pop: light, crisper and stronger as the combo rises.
    func pop(combo: Int) {
        guard isEnabled else { return }
        let now = CACurrentMediaTime()
        if now - lastPop < minGap { return }
        lastPop = now
        let c = min(max(combo, 1), 10)
        let intensity = CGFloat(0.5 + 0.5 * Double(c - 1) / 9.0)
        if c >= 6 {
            rigid.impactOccurred(intensity: intensity)
            rigid.prepare()
        } else {
            light.impactOccurred(intensity: intensity)
            light.prepare()
        }
    }

    func burst() {
        guard isEnabled else { return }
        let now = CACurrentMediaTime()
        if now - lastBurst < minGap { return }
        lastBurst = now
        heavy.impactOccurred()
        heavy.prepare()
    }

    func leak() {
        guard isEnabled else { return }
        soft.impactOccurred()
        soft.prepare()
    }

    func refuse() {
        guard isEnabled else { return }
        rigid.impactOccurred(intensity: 0.4)
        rigid.prepare()
    }

    func roundClear() {
        guard isEnabled else { return }
        notification.notificationOccurred(.success)
    }

    func gameOver() {
        guard isEnabled else { return }
        notification.notificationOccurred(.error)
    }

    func select() {
        guard isEnabled else { return }
        selection.selectionChanged()
        selection.prepare()
    }
}
