import UIKit
import AudioToolbox

final class SoundHapticsManager {
    static let shared = SoundHapticsManager()

    enum RoundFeedback {
        case success
        case miss
        case setback
    }

    var soundEnabled: Bool = true
    var hapticsEnabled: Bool = true

    private lazy var lightImpact = UIImpactFeedbackGenerator(style: .light)
    private lazy var mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private lazy var heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private lazy var rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private lazy var softImpact = UIImpactFeedbackGenerator(style: .soft)
    private lazy var notification = UINotificationFeedbackGenerator()
    private var soundIDs: [String: SystemSoundID] = [:]

    private init() {}

    func tap() {
        if hapticsEnabled {
            lightImpact.impactOccurred()
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(1104)
        }
    }

    func tick() {
        if hapticsEnabled {
            lightImpact.impactOccurred(intensity: 0.7)
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(1103)
        }
    }

    func urgentTick() {
        if hapticsEnabled {
            mediumImpact.impactOccurred()
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(1057)
        }
    }

    func success() {
        if hapticsEnabled {
            notification.notificationOccurred(.success)
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(1025)
        }
    }

    func roundResult(_ game: GameType, feedback: RoundFeedback = .success) {
        roundResult(named: game.rawValue, feedback: feedback)
    }

    func oneNightResult(townWon: Bool) {
        roundResult(named: "oneNightMafia", feedback: townWon ? .success : .setback)
    }

    func timeUp(for game: GameType? = nil) {
        impactFeedback()
        let name = game.map { "\($0.rawValue)-timeout" } ?? "timeout"
        play(name)
    }

    func roundImpact(_ game: GameType) {
        impactFeedback()
        play(game.rawValue)
    }

    private func roundResult(named name: String, feedback: RoundFeedback) {
        switch feedback {
        case .success:
            if hapticsEnabled {
                notification.notificationOccurred(.success)
            }
            play(name)
        case .miss:
            if hapticsEnabled {
                notification.notificationOccurred(.warning)
            }
            play("\(name)-miss")
        case .setback:
            impactFeedback()
            play("\(name)-miss")
        }
    }

    private func impactFeedback() {
        guard hapticsEnabled else { return }
        heavyImpact.impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            guard self.hapticsEnabled else { return }
            self.notification.notificationOccurred(.error)
        }
    }

    func toothClick(tension: Double) {
        let clamped = max(0, min(1, tension))
        if hapticsEnabled {
            if clamped > 0.65 {
                rigidImpact.impactOccurred(intensity: CGFloat(0.75 + clamped * 0.25))
            } else {
                mediumImpact.impactOccurred(intensity: CGFloat(0.55 + clamped * 0.35))
            }
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(clamped > 0.7 ? 1105 : 1104)
        }
    }

    func chomp() {
        if hapticsEnabled {
            heavyImpact.impactOccurred(intensity: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                guard self.hapticsEnabled else { return }
                self.rigidImpact.impactOccurred(intensity: 1.0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                guard self.hapticsEnabled else { return }
                self.notification.notificationOccurred(.error)
            }
        }
        play(GameType.crocBite.rawValue)
    }

    func balloonPump(pressure: Double) {
        let clamped = max(0, min(1, pressure))
        if hapticsEnabled {
            if clamped > 0.75 {
                rigidImpact.impactOccurred(intensity: CGFloat(0.8 + clamped * 0.2))
            } else if clamped > 0.4 {
                mediumImpact.impactOccurred(intensity: CGFloat(0.6 + clamped * 0.35))
            } else {
                softImpact.impactOccurred(intensity: CGFloat(0.65 + clamped * 0.35))
            }
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(clamped > 0.65 ? 1057 : 1103)
        }
    }

    func balloonPop() {
        if hapticsEnabled {
            heavyImpact.impactOccurred(intensity: 1.0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                guard self.hapticsEnabled else { return }
                self.rigidImpact.impactOccurred(intensity: 1.0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
                guard self.hapticsEnabled else { return }
                self.notification.notificationOccurred(.error)
            }
        }
        play(GameType.balloonPop.rawValue)
    }

    private func play(_ name: String) {
        guard soundEnabled else { return }
        if let soundID = soundIDs[name] {
            AudioServicesPlaySystemSound(soundID)
            return
        }
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "GameSounds") else {
            return
        }
        var soundID: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &soundID) == kAudioServicesNoError else { return }
        soundIDs[name] = soundID
        AudioServicesPlaySystemSound(soundID)
    }
}
