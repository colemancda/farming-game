import AVFoundation
import Foundation

/// Plays the game's sounds (`Sounds/<name>.m4a` in the bundle) and its
/// music. Music and sound effects can each be turned off; the choice is
/// remembered between launches.
@MainActor
public final class SoundBoard {
    public static let shared = SoundBoard()

    /// Each effect has a few players, so a sound can start again before the
    /// last one ends (footsteps, quick swings).
    private var effects: [String: [AVAudioPlayer]] = [:]
    private var nextPlayer: [String: Int] = [:]
    private var music: AVAudioPlayer?
    private let defaults = UserDefaults.standard

    public var musicEnabled: Bool {
        get { defaults.object(forKey: "music") as? Bool ?? true }
        set {
            defaults.set(newValue, forKey: "music")
            newValue ? startMusic() : music?.pause()
        }
    }

    public var effectsEnabled: Bool {
        get { defaults.object(forKey: "soundEffects") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "soundEffects") }
    }

    private init() {
        #if os(iOS)
        // Mixes with other audio and follows the silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
    }

    nonisolated static func url(_ name: String) -> URL? {
        Bundle.module.url(forResource: name, withExtension: "m4a", subdirectory: "Sounds")
    }

    /// Plays the effect `name` (if effects are on and the file exists).
    public func play(_ name: String, volume: Float = 1) {
        guard effectsEnabled else { return }
        if effects[name] == nil {
            guard let url = Self.url(name) else { return }
            effects[name] = (0..<3).compactMap { _ in
                let player = try? AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                return player
            }
        }
        guard let players = effects[name], !players.isEmpty else { return }
        let index = nextPlayer[name, default: 0] % players.count
        nextPlayer[name] = index + 1
        let player = players[index]
        player.volume = volume
        player.currentTime = 0
        player.play()
    }

    /// Starts the farm's music, looping (if music is on).
    public func startMusic() {
        guard musicEnabled else { return }
        if music == nil, let url = Self.url("music-farm") {
            music = try? AVAudioPlayer(contentsOf: url)
            music?.numberOfLoops = -1
            music?.volume = 0.35
            music?.prepareToPlay()
        }
        if music?.isPlaying == false { music?.play() }
    }

    /// Softer music in the evening, as the farm darkens.
    public func setMusicVolume(_ volume: Float) {
        music?.setVolume(volume, fadeDuration: 1)
    }
}
