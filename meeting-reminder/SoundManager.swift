import AppKit

enum SoundManager {
    static func playForThreshold(minutes: Int) {
        switch minutes {
        case 5:
            playSound(named: "Glass", times: 1)
        case 1:
            playSound(named: "Ping", times: 2)
        default:
            break
        }
    }

    static func playForSeconds(seconds: Int) {
        if seconds > 0 {
            playSound(named: "Tink", times: 1)
        }
    }

    static func playStarted() {
        playSound(named: "Hero", times: 1)
    }

    private static func playSound(named name: String, times: Int) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.play()
        if times > 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                guard let sound2 = NSSound(named: NSSound.Name(name)) else { return }
                sound2.play()
            }
        }
    }
}
