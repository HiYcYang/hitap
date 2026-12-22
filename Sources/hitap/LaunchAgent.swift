import Foundation

enum LaunchAgent {
    static var domain: String { "gui/\(getuid())" }

    static func plist(binary: String) -> [String: Any] {
        [
            "Label": Paths.label,
            "ProgramArguments": [binary, "daemon"],
            "RunAtLoad": true,
            "KeepAlive": true,
            "ThrottleInterval": 30,
            "ProcessType": "Background",
        ]
    }

    static func install(binary: String) throws {
        try FileManager.default.createDirectory(at: Paths.launchAgent.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: plist(binary: binary), format: .xml, options: 0)
        try data.write(to: Paths.launchAgent, options: .atomic)
        _ = launchctl(["bootout", "\(domain)/\(Paths.label)"])
        let (code, out) = launchctl(["bootstrap", domain, Paths.launchAgent.path])
        if code != 0 { throw ConfigErrorText("launchctl bootstrap failed: \(out)") }
    }

    static func uninstall() {
        _ = launchctl(["bootout", "\(domain)/\(Paths.label)"])
        try? FileManager.default.removeItem(at: Paths.launchAgent)
    }

    /// `running`, `loaded`, or nil when not loaded.
    static func state(label: String = Paths.label) -> String? {
        let (code, out) = launchctl(["print", "\(domain)/\(label)"])
        guard code == 0 else { return nil }
        return out.contains("state = running") ? "running" : "loaded"
    }

    static func launchctl(_ args: [String]) -> (Int32, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return (-1, "\(error)") }
        let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        return (p.terminationStatus, out)
    }
}

struct ConfigErrorText: Error, CustomStringConvertible {
    let description: String
    init(_ d: String) { description = d }
}
