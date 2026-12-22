import Foundation

/// A HID usage, encoded the way macOS `UserKeyMapping` expects: `(page << 32) | usage`.
public struct Usage: Hashable, Codable, Sendable, CustomStringConvertible {
    public let page: UInt32
    public let usage: UInt32

    public init(page: UInt32, usage: UInt32) {
        self.page = page
        self.usage = usage
    }

    public init(encoded: UInt64) {
        self.init(page: UInt32(truncatingIfNeeded: encoded >> 32), usage: UInt32(truncatingIfNeeded: encoded))
    }

    public var encoded: UInt64 { (UInt64(page) << 32) | UInt64(usage) }

    /// Readable name such as `key.f5`, or raw `0x7:0x3E` when unnamed.
    public var description: String {
        Usage.nameByUsage[self] ?? "0x\(String(page, radix: 16, uppercase: true)):0x\(String(usage, radix: 16, uppercase: true))"
    }

    /// Parses `key.f5`, `consumer.volume_up`, `0x7:0x3E`, or `0x70000003E`.
    public static func parse(_ text: String) -> Usage? {
        let s = text.trimmingCharacters(in: .whitespaces).lowercased()
        if let u = usageByName[s] { return u }
        if s.contains(":") {
            let parts = s.split(separator: ":")
            guard parts.count == 2, let p = parseInt(String(parts[0])), let u = parseInt(String(parts[1])),
                  p <= UInt64(UInt32.max), u <= UInt64(UInt32.max) else { return nil }
            return Usage(page: UInt32(p), usage: UInt32(u))
        }
        if let v = parseInt(s), v > 0xFFFF_FFFF { return Usage(encoded: v) }
        return nil
    }

    static let keyboardPage: UInt32 = 0x07
    static let consumerPage: UInt32 = 0x0C

    static let usageByName: [String: Usage] = {
        var m: [String: Usage] = [:]
        func key(_ name: String, _ u: UInt32) { m["key." + name] = Usage(page: keyboardPage, usage: u) }
        for (i, c) in "abcdefghijklmnopqrstuvwxyz".enumerated() { key(String(c), 0x04 + UInt32(i)) }
        for (i, c) in "123456789".enumerated() { key(String(c), 0x1E + UInt32(i)) }
        key("0", 0x27)
        for i in 1...12 { key("f\(i)", 0x3A + UInt32(i - 1)) }
        for i in 13...24 { key("f\(i)", 0x68 + UInt32(i - 13)) }
        let named: [(String, UInt32)] = [
            ("enter", 0x28), ("escape", 0x29), ("backspace", 0x2A), ("tab", 0x2B), ("space", 0x2C),
            ("caps_lock", 0x39), ("insert", 0x49), ("home", 0x4A), ("page_up", 0x4B), ("delete", 0x4C),
            ("end", 0x4D), ("page_down", 0x4E), ("right", 0x4F), ("left", 0x50), ("down", 0x51), ("up", 0x52),
            ("left_control", 0xE0), ("left_shift", 0xE1), ("left_option", 0xE2), ("left_command", 0xE3),
            ("right_control", 0xE4), ("right_shift", 0xE5), ("right_option", 0xE6), ("right_command", 0xE7),
        ]
        for (n, u) in named { key(n, u) }
        let consumer: [(String, UInt32)] = [
            ("volume_up", 0xE9), ("volume_down", 0xEA), ("mute", 0xE2), ("play_pause", 0xCD),
            ("next_track", 0xB5), ("previous_track", 0xB6),
        ]
        for (n, u) in consumer { m["consumer." + n] = Usage(page: consumerPage, usage: u) }
        return m
    }()

    static let nameByUsage: [Usage: String] = {
        var r: [Usage: String] = [:]
        for (n, u) in usageByName { r[u] = n }
        return r
    }()

    /// All readable names, sorted, for help output.
    public static var allNames: [String] { usageByName.keys.sorted() }
}

/// Parses decimal or `0x`-prefixed hex.
func parseInt(_ s: String) -> UInt64? {
    let t = s.trimmingCharacters(in: .whitespaces).lowercased()
    if t.hasPrefix("0x") { return UInt64(t.dropFirst(2), radix: 16) }
    return UInt64(t)
}
