import Foundation

/// Identifies one physical device model by USB/Bluetooth vendor and product ID.
public struct DeviceKey: Hashable, Codable, Sendable, Comparable, CustomStringConvertible {
    public let vid: UInt32
    public let pid: UInt32

    public init(vid: UInt32, pid: UInt32) {
        self.vid = vid
        self.pid = pid
    }

    /// `2CA3:4011`
    public var description: String { String(format: "%04X:%04X", vid, pid) }

    /// Parses `2ca3:4011` or `0x2CA3:0x4011`.
    public static func parse(_ s: String) -> DeviceKey? {
        let parts = s.split(separator: ":")
        guard parts.count == 2 else { return nil }
        func hex(_ p: Substring) -> UInt32? {
            let t = p.lowercased().hasPrefix("0x") ? String(p.dropFirst(2)) : String(p)
            return UInt32(t, radix: 16)
        }
        guard let v = hex(parts[0]), let p = hex(parts[1]) else { return nil }
        return DeviceKey(vid: v, pid: p)
    }

    public static func < (a: DeviceKey, b: DeviceKey) -> Bool { (a.vid, a.pid) < (b.vid, b.pid) }
}

/// One `from → to` entry in a device's `UserKeyMapping`.
public struct Mapping: Hashable, Codable, Sendable, CustomStringConvertible {
    public let src: Usage
    public let dst: Usage

    public init(src: Usage, dst: Usage) {
        self.src = src
        self.dst = dst
    }

    public var description: String { "\(src) → \(dst)" }
}

public struct Rule: Sendable, Equatable {
    public let name: String
    public let device: DeviceKey
    public let mapping: Mapping
}

public struct Config: Sendable, Equatable {
    public let rules: [Rule]

    /// Desired mappings per device, merged so each device gets one complete array.
    public var mappingsByDevice: [DeviceKey: [Mapping]] {
        var r: [DeviceKey: [Mapping]] = [:]
        for rule in rules where !(r[rule.device]?.contains(rule.mapping) ?? false) {
            r[rule.device, default: []].append(rule.mapping)
        }
        return r
    }

    public static let empty = Config(rules: [])

    /// Parses and validates config JSON. Unknown keys and conflicting rules are errors, not warnings.
    public static func parse(_ data: Data) throws -> Config {
        let any: Any
        do { any = try JSONSerialization.jsonObject(with: data) } catch {
            throw ConfigError("invalid JSON: \(error.localizedDescription)")
        }
        guard let root = any as? [String: Any] else { throw ConfigError("top level must be an object") }
        try checkKeys(root, allowed: ["version", "rules"], at: "config")
        guard let version = root["version"] as? Int, version == 1 else {
            throw ConfigError("\"version\" must be 1")
        }
        let rawRules = root["rules"] ?? []
        guard let list = rawRules as? [[String: Any]] else { throw ConfigError("\"rules\" must be an array of objects") }

        var rules: [Rule] = []
        var seen: [DeviceKey: [Usage: (Usage, String)]] = [:]
        for (i, r) in list.enumerated() {
            let at = "rules[\(i)]"
            try checkKeys(r, allowed: ["name", "device", "from", "to"], at: at)
            let name = (r["name"] as? String) ?? at
            guard let dev = r["device"] as? [String: Any] else { throw ConfigError("\(at): \"device\" is required") }
            try checkKeys(dev, allowed: ["vid", "pid"], at: "\(at).device")
            guard let vid = number(dev["vid"]), let pid = number(dev["pid"]), vid <= 0xFFFF, pid <= 0xFFFF else {
                throw ConfigError("\(at).device: \"vid\" and \"pid\" are required, e.g. \"0x2CA3\"")
            }
            guard let fromText = r["from"] as? String, let from = Usage.parse(fromText) else {
                throw ConfigError("\(at): unknown \"from\" key \(String(describing: r["from"] ?? "missing"))")
            }
            guard let toText = r["to"] as? String, let to = Usage.parse(toText) else {
                throw ConfigError("\(at): unknown \"to\" key \(String(describing: r["to"] ?? "missing"))")
            }
            let key = DeviceKey(vid: UInt32(vid), pid: UInt32(pid))
            if let (prevTo, prevName) = seen[key]?[from], prevTo != to {
                throw ConfigError("\(at) \"\(name)\": \(from) on \(key) is already mapped to \(prevTo) by \"\(prevName)\"")
            }
            seen[key, default: [:]][from] = (to, name)
            rules.append(Rule(name: name, device: key, mapping: Mapping(src: from, dst: to)))
        }
        return Config(rules: rules)
    }

    private static func checkKeys(_ obj: [String: Any], allowed: Set<String>, at: String) throws {
        let unknown = Set(obj.keys).subtracting(allowed)
        if !unknown.isEmpty { throw ConfigError("\(at): unknown field(s) \(unknown.sorted().joined(separator: ", "))") }
    }

    /// Accepts JSON numbers or strings like `"0x2CA3"`.
    private static func number(_ v: Any?) -> UInt64? {
        if let s = v as? String { return parseInt(s) }
        if let n = v as? NSNumber, n.int64Value >= 0 { return n.uint64Value }
        return nil
    }
}

public struct ConfigError: Error, CustomStringConvertible, Equatable {
    public let description: String
    public init(_ d: String) { description = d }
}
