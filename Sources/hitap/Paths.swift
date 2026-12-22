import Foundation
import HitapCore
import OSLog

enum Paths {
    static let label = "ink.ycyang.hitap"
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let configDir = home.appendingPathComponent(".config/hitap")
    static let config = configDir.appendingPathComponent("config.json")
    static let stateDir = home.appendingPathComponent("Library/Application Support/hitap")
    static let state = stateDir.appendingPathComponent("state.json")
    static let launchAgent = home.appendingPathComponent("Library/LaunchAgents/\(label).plist")
}

let log = Logger(subsystem: Paths.label, category: "hitap")

enum ConfigFile {
    /// Missing file means no rules. A broken file is an error.
    static func load() throws -> Config {
        guard let data = try? Data(contentsOf: Paths.config) else { return .empty }
        return try Config.parse(data)
    }
}

/// What hitap wrote to each device, so it only ever removes its own mappings.
enum StateFile {
    static func load() -> [DeviceKey: [Mapping]] {
        guard let data = try? Data(contentsOf: Paths.state),
              let raw = try? JSONDecoder().decode([String: [Mapping]].self, from: data) else { return [:] }
        var r: [DeviceKey: [Mapping]] = [:]
        for (k, v) in raw { if let key = DeviceKey.parse(k) { r[key] = v } }
        return r
    }

    static func save(_ owned: [DeviceKey: [Mapping]]) {
        var raw: [String: [Mapping]] = [:]
        for (k, v) in owned where !v.isEmpty { raw[k.description] = v }
        try? FileManager.default.createDirectory(at: Paths.stateDir, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(raw) { try? data.write(to: Paths.state, options: .atomic) }
    }
}
