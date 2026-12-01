import AVFoundation
@testable import FarmScene
import Testing

@Suite("Sounds")
struct SoundTests {
    /// Every sound the scene plays is in the bundle and opens as audio.
    @Test(arguments: [
        "music-farm", "step-1", "step-2", "step-3", "hoe", "watering-can", "sickle", "hammer", "axe",
        "stump-falls", "sow", "harvest", "refill", "coins", "collect", "pet", "door", "passed-out",
        "new-day", "new-animal", "menu-move", "menu-close", "error",
    ])
    func theSoundIsThere(_ name: String) throws {
        let url = try #require(SoundBoard.url(name), "no \(name).m4a")
        let player = try AVAudioPlayer(contentsOf: url)
        #expect(player.duration > 0)
    }
}
