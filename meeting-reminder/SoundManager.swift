import AppKit
import AVFoundation

enum SoundManager {
    private static var audioPlayer: AVAudioPlayer?

    static func playForThreshold(minutes: Int) {
        switch minutes {
        case 5:
            playSystemSound(named: "Glass")
        case 1:
            playSystemSound(named: "Ping")
        default:
            break
        }
    }

    static func playForSeconds(seconds: Int) {
        if seconds >= 1 && seconds <= 2 {
            playClockTick()
        }
    }

    static func playStarted() {
        playSystemSound(named: "Hero")
    }

    private static func playClockTick() {
        if let existing = audioPlayer, existing.isPlaying { return }
        guard let url = Bundle.main.url(forResource: "clock_tick", withExtension: "mp3") else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            audioPlayer = player
            player.numberOfLoops = 0
            player.play()
        } catch {}
    }

    private static func playSystemSound(named name: String) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.play()
    }
}
