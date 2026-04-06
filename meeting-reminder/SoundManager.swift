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
        switch seconds {
        case 30:
            playSound(named: "Tink", times: 1)
        case 1...10:
            playSound(named: "Pop", times: 1)
        default:
            break
        }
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
