import Foundation
import HitapCore
import IOKit.hid

/// `hitap probe`: prints what a button sends. The only command that reads input, and only while it runs.
enum Probe {
    static func run(device: DeviceKey?, seconds: Double) -> Int32 {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        var match: [String: Any] = [:]
        if let d = device {
            match[kIOHIDVendorIDKey] = d.vid
            match[kIOHIDProductIDKey] = d.pid
        }
        IOHIDManagerSetDeviceMatching(manager, match.isEmpty ? nil : match as CFDictionary)
        IOHIDManagerRegisterInputValueCallback(manager, { _, _, _, value in
            let e = IOHIDValueGetElement(value)
            let v = IOHIDValueGetIntegerValue(value)
            let page = IOHIDElementGetUsagePage(e), usage = IOHIDElementGetUsage(e)
            // Only key-down of usages that make sense as a "from" key.
            guard v == 1, page == 0x07 || page == 0x0C, usage > 0, usage < 0xFFFF else { return }
            let device = IOHIDElementGetDevice(e)
            let name = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? "?"
            let vid = (IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? NSNumber)?.uint32Value ?? 0
            let pid = (IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? NSNumber)?.uint32Value ?? 0
            let u = Usage(page: page, usage: usage)
            print("\(DeviceKey(vid: vid, pid: pid))  \(name)  →  \"from\": \"\(u)\"")
            fflush(stdout)
        }, nil)
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let kr = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        if kr == kIOReturnNotPermitted {
            err("probe needs Input Monitoring: System Settings → Privacy & Security → Input Monitoring → allow your terminal")
            return 3
        }
        if kr != kIOReturnSuccess {
            err("cannot open HID devices (\(kr))")
            return 1
        }
        print("Press buttons\(device.map { " on \($0)" } ?? ""). Listening \(Int(seconds))s, Ctrl-C to stop.")
        print("Note: keys already remapped by hitap show their new value.")
        fflush(stdout)
        CFRunLoopRunInMode(.defaultMode, seconds, false)
        return 0
    }
}
