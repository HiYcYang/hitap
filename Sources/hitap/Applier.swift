import Foundation
import HitapCore

/// Brings every connected, configured device in line with the config.
enum Applier {
    struct Line {
        enum Kind { case ok, changed, waiting, blocked, failed }
        let kind: Kind
        let device: DeviceKey
        let text: String
    }

    /// `desired` overrides the config, e.g. `[:]` on uninstall to remove everything hitap owns.
    static func apply(_ config: Config, desiredOverride: [DeviceKey: [Mapping]]? = nil) -> [Line] {
        let desiredAll = desiredOverride ?? config.mappingsByDevice
        var owned = StateFile.load()
        var lines: [Line] = []
        let devices = Set(desiredAll.keys).union(owned.keys).sorted()
        let all = HID.services()

        for device in devices {
            let desired = desiredAll[device] ?? []
            let services = all.filter { $0.device == device }
            guard !services.isEmpty else {
                if !desired.isEmpty { lines.append(Line(kind: .waiting, device: device, text: "not connected")) }
                continue
            }
            var allGood = true
            var changed = false
            for s in services {
                let current = HID.mapping(of: s)
                switch plan(desired: desired, current: current, owned: owned[device] ?? []) {
                case .noop:
                    break
                case .write(let target):
                    if HID.setMapping(target, on: s) { changed = true } else {
                        allGood = false
                        lines.append(Line(kind: .failed, device: device, text: "write failed on \(s.product)"))
                    }
                case .blocked(let foreign):
                    allGood = false
                    lines.append(Line(kind: .blocked, device: device,
                                      text: "left alone: mapping not written by hitap (\(foreign.map(\.description).joined(separator: ", ")))"))
                }
            }
            if allGood {
                owned[device] = desired
                let summary = desired.isEmpty ? "cleared" : desired.map(\.description).joined(separator: ", ")
                lines.append(Line(kind: changed ? .changed : .ok, device: device, text: summary))
            }
        }
        StateFile.save(owned)
        return lines
    }
}
