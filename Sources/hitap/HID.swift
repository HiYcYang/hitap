import Foundation
import HitapCore
import IOKit
import IOKit.hid

/// Reads and writes `UserKeyMapping` on HID services via the HID event system.
/// Same mechanism as `/usr/bin/hidutil property --matching … --set …`, without a subprocess.
enum HID {
    struct Service {
        let client: IOHIDServiceClient
        let device: DeviceKey
        let product: String
        let transport: String
        let primaryPage: Int
        /// Keeps the event system client alive as long as the service; property calls crash otherwise.
        let owner: IOHIDEventSystemClient
    }

    /// Creates a fresh event system client on every call. A long-lived simple client keeps
    /// returning services that were unplugged, so writes after a replug would hit a dead service.
    static func services() -> [Service] {
        let system = IOHIDEventSystemClientCreateSimpleClient(kCFAllocatorDefault)
        guard let list = IOHIDEventSystemClientCopyServices(system) as? [IOHIDServiceClient] else { return [] }
        return list.compactMap { s in
            guard let vid = intProperty(s, kIOHIDVendorIDKey), let pid = intProperty(s, kIOHIDProductIDKey),
                  vid > 0 || pid > 0 else { return nil }
            return Service(
                client: s,
                device: DeviceKey(vid: UInt32(vid), pid: UInt32(pid)),
                product: stringProperty(s, kIOHIDProductKey) ?? "",
                transport: stringProperty(s, kIOHIDTransportKey) ?? "",
                primaryPage: intProperty(s, kIOHIDPrimaryUsagePageKey) ?? 0,
                owner: system
            )
        }
    }

    static func services(for device: DeviceKey) -> [Service] {
        services().filter { $0.device == device }
    }

    static func mapping(of s: Service) -> [Mapping] {
        guard let raw = IOHIDServiceClientCopyProperty(s.client, "UserKeyMapping" as CFString) as? [[String: Any]] else {
            return []
        }
        return raw.compactMap { e in
            guard let src = (e["HIDKeyboardModifierMappingSrc"] as? NSNumber)?.uint64Value,
                  let dst = (e["HIDKeyboardModifierMappingDst"] as? NSNumber)?.uint64Value else { return nil }
            return Mapping(src: Usage(encoded: src), dst: Usage(encoded: dst))
        }
    }

    /// Writes the complete array and reads it back. Returns true only when the read-back matches.
    @discardableResult
    static func setMapping(_ mappings: [Mapping], on s: Service) -> Bool {
        let value: [[String: NSNumber]] = mappings.map {
            ["HIDKeyboardModifierMappingSrc": NSNumber(value: $0.src.encoded),
             "HIDKeyboardModifierMappingDst": NSNumber(value: $0.dst.encoded)]
        }
        guard IOHIDServiceClientSetProperty(s.client, "UserKeyMapping" as CFString, value as CFArray) else { return false }
        return Set(mapping(of: s)) == Set(mappings)
    }

    private static func intProperty(_ s: IOHIDServiceClient, _ key: String) -> Int? {
        (IOHIDServiceClientCopyProperty(s, key as CFString) as? NSNumber)?.intValue
    }

    private static func stringProperty(_ s: IOHIDServiceClient, _ key: String) -> String? {
        IOHIDServiceClientCopyProperty(s, key as CFString) as? String
    }
}
