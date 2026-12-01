import FarmEngine
import Foundation

/// Keeps the game in a file, `save.json` in the app's Application Support
/// folder. The game saves itself each morning (see `FarmScene.endDay`), so
/// quitting mid-day goes back to that morning.
public enum SaveStore {
    /// Bump when the save format changes in a way old files can't follow.
    static let formatVersion = 1

    struct SaveFile: Codable {
        var version: Int
        var game: Game
    }

    public static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Farming Game", isDirectory: true)
            .appendingPathComponent("save.json")
    }

    /// The saved game, or `nil` if there is none (or it can't be read).
    public static func load(from url: URL = url) -> Game? {
        guard let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(SaveFile.self, from: data),
              file.version == formatVersion
        else { return nil }
        return file.game
    }

    /// Writes `game`, replacing the file in one step so a crash never
    /// leaves half a save.
    public static func save(_ game: Game, to url: URL = url) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(SaveFile(version: formatVersion, game: game))
        try data.write(to: url, options: .atomic)
    }

    public static func delete(at url: URL = url) {
        try? FileManager.default.removeItem(at: url)
    }
}
