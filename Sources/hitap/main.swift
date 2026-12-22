import Foundation
import HitapCore

let version = "0.1.0"

func err(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }

let usage = """
hitap \(version) — turn any button into the key you want.

Usage: hitap <command>

  list                 Connected HID devices and their IDs
  probe [vid:pid] [-t seconds]
                       Show what a button sends (needs Input Monitoring)
  status               Daemon, rules, and whether each mapping is live
  doctor               Check everything; exit 1 if something is wrong
  install              Start hitap at login (LaunchAgent) and create the config
  uninstall            Stop hitap and remove only the mappings it wrote
  keys                 All key names usable in "from" / "to"
  daemon               Run in the foreground (used by launchd)

Config: \(Paths.config.path.replacingOccurrences(of: Paths.home.path, with: "~"))
"""

func mark(_ ok: Bool?) -> String { ok == nil ? "!" : (ok! ? "✓" : "✗") }

func cmdList() -> Int32 {
    let configured = Set((try? ConfigFile.load())?.mappingsByDevice.keys.map { $0 } ?? [])
    var seen: [DeviceKey: (product: String, transport: String, mappings: Int)] = [:]
    for s in HID.services() {
        var e = seen[s.device] ?? (s.product, s.transport, 0)
        if e.product.isEmpty { e.product = s.product }
        e.mappings = max(e.mappings, HID.mapping(of: s).count)
        seen[s.device] = e
    }
    print("ID          TRANSPORT            MAPPED  DEVICE")
    for (d, e) in seen.sorted(by: { $0.key < $1.key }) {
        let t = e.transport.padding(toLength: 20, withPad: " ", startingAt: 0)
        let m = (e.mappings > 0 ? "\(e.mappings)" : "-").padding(toLength: 6, withPad: " ", startingAt: 0)
        print("\(d)   \(t) \(m)  \(e.product)\(configured.contains(d) ? "  ← in config" : "")")
    }
    return 0
}

/// One line per rule: is the device here, and is the mapping actually live.
func ruleLines(_ config: Config) -> [(ok: Bool?, text: String)] {
    let all = HID.services()
    return config.rules.map { r in
        let services = all.filter { $0.device == r.device }
        let label = "\(r.name): \(r.device) \(r.mapping)"
        if services.isEmpty { return (nil, "\(label)  (device not connected)") }
        let live = services.contains { HID.mapping(of: $0).contains(r.mapping) }
        return (live, live ? label : "\(label)  (not applied)")
    }
}

func cmdStatus() -> Int32 {
    print("daemon   \(LaunchAgent.state() ?? "not installed")")
    do {
        let config = try ConfigFile.load()
        print("config   \(Paths.config.path)  (\(config.rules.count) rule(s))")
        for l in ruleLines(config) { print("  \(mark(l.ok)) \(l.text)") }
        return 0
    } catch {
        print("config   ✗ \(error)")
        return 2
    }
}

func cmdDoctor() -> Int32 {
    var failed = false
    func check(_ ok: Bool?, _ text: String) {
        print("\(mark(ok)) \(text)")
        if ok == false { failed = true }
    }
    var config = Config.empty
    if FileManager.default.fileExists(atPath: Paths.config.path) {
        do { config = try ConfigFile.load(); check(true, "config valid (\(config.rules.count) rule(s))") }
        catch { check(false, "config: \(error)") }
    } else {
        check(nil, "no config yet: run `hitap install`")
    }
    let state = LaunchAgent.state()
    check(state == "running", "daemon \(state ?? "not installed")")
    if let dict = NSDictionary(contentsOf: Paths.launchAgent), let args = dict["ProgramArguments"] as? [String], let bin = args.first {
        check(FileManager.default.isExecutableFile(atPath: bin), "LaunchAgent runs \(bin)")
    }
    if LaunchAgent.state(label: "com.yc.dji-mic-f5") != nil {
        check(nil, "legacy dji-mic-f5 agent still loaded; remove it to avoid two writers")
    }
    for l in ruleLines(config) { check(l.ok, l.text) }
    return failed ? 1 : 0
}

func cmdInstall() -> Int32 {
    let binary = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().path
    let fm = FileManager.default
    if !fm.fileExists(atPath: Paths.config.path) {
        try? fm.createDirectory(at: Paths.configDir, withIntermediateDirectories: true)
        try? Data("{\n  \"version\": 1,\n  \"rules\": []\n}\n".utf8).write(to: Paths.config)
        print("created \(Paths.config.path)")
    }
    do { try LaunchAgent.install(binary: binary) } catch {
        err("install failed: \(error)")
        return 1
    }
    print("installed LaunchAgent \(Paths.label) → \(binary) daemon")
    return 0
}

func cmdUninstall() -> Int32 {
    LaunchAgent.uninstall()
    let lines = Applier.apply(.empty, desiredOverride: [:])
    for l in lines where l.kind == .blocked || l.kind == .failed { err("\(l.device): \(l.text)") }
    if StateFile.load().isEmpty { try? FileManager.default.removeItem(at: Paths.state) }
    print("uninstalled; config kept at \(Paths.config.path)")
    return 0
}

var args = Array(CommandLine.arguments.dropFirst())
let command = args.isEmpty ? "help" : args.removeFirst()
let code: Int32
switch command {
case "list": code = cmdList()
case "probe":
    var device: DeviceKey?
    var seconds = 30.0
    var i = 0
    while i < args.count {
        if args[i] == "-t", i + 1 < args.count, let s = Double(args[i + 1]) { seconds = s; i += 2; continue }
        device = DeviceKey.parse(args[i])
        if device == nil { err("bad device id \(args[i]), expected vid:pid like 2ca3:4011"); exit(2) }
        i += 1
    }
    code = Probe.run(device: device, seconds: seconds)
case "status": code = cmdStatus()
case "doctor": code = cmdDoctor()
case "install": code = cmdInstall()
case "uninstall": code = cmdUninstall()
case "keys": Usage.allNames.forEach { print($0) }; code = 0
case "daemon": Daemon().run()
case "version", "--version", "-v": print("hitap \(version)"); code = 0
case "help", "--help", "-h": print(usage); code = 0
default: err("unknown command \(command)\n\n\(usage)"); code = 2
}
exit(code)
