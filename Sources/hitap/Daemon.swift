import AppKit
import Foundation
import HitapCore
import IOKit

/// Long-running mode started by launchd. Event-driven only: HID device arrival, wake, config file changes.
final class Daemon {
    private let queue = DispatchQueue(label: "\(Paths.label).apply", qos: .utility)
    private var pending: [DispatchWorkItem] = []
    private var config = Config.empty
    private var configSource: DispatchSourceFileSystemObject?
    private var notifyPort: IONotificationPortRef?
    private var iterator: io_iterator_t = 0

    /// A freshly attached device may not accept properties immediately, so retry a few times.
    private let retryDelays: [TimeInterval] = [1, 3, 8]

    func run() -> Never {
        reloadConfig()
        schedule(delays: [0])
        watchHIDArrivals()
        watchConfigDir()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            log.notice("system woke")
            self?.schedule()
        }
        log.notice("daemon started")
        CFRunLoopRun()
        exit(0)
    }

    /// Cancels pending attempts, then applies at each delay. Bursts of events collapse into one round.
    private func schedule(delays: [TimeInterval]? = nil) {
        queue.async { [self] in
            pending.forEach { $0.cancel() }
            pending = (delays ?? retryDelays).map { delay in
                let item = DispatchWorkItem { [weak self] in self?.applyNow() }
                queue.asyncAfter(deadline: .now() + delay, execute: item)
                return item
            }
        }
    }

    private func applyNow() {
        for line in Applier.apply(config) {
            switch line.kind {
            case .changed: log.notice("\(line.device, privacy: .public) applied: \(line.text, privacy: .public)")
            case .blocked, .failed: log.error("\(line.device, privacy: .public) \(line.text, privacy: .public)")
            case .ok, .waiting: break
            }
        }
    }

    private func reloadConfig() {
        do {
            let new = try ConfigFile.load()
            queue.sync { config = new }
            log.notice("config loaded: \(new.rules.count) rule(s)")
        } catch {
            // Keep the last good config; a half-saved file must not drop working mappings.
            log.error("config error, keeping previous: \(String(describing: error), privacy: .public)")
        }
    }

    /// Any HID device appearing (USB or Bluetooth) triggers a round; the applier ignores unconfigured ones.
    private func watchHIDArrivals() {
        notifyPort = IONotificationPortCreate(kIOMainPortDefault)
        guard let port = notifyPort else { return log.error("cannot create IOKit notification port") }
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
        let me = Unmanaged.passUnretained(self).toOpaque()
        let kr = IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching("IOHIDDevice"), { ctx, it in
            guard let ctx else { return }
            let daemon = Unmanaged<Daemon>.fromOpaque(ctx).takeUnretainedValue()
            if Daemon.drain(it) { daemon.schedule() }
        }, me, &iterator)
        if kr != KERN_SUCCESS { return log.error("cannot watch HID devices: \(kr)") }
        _ = Daemon.drain(iterator) // arm the notification; startup already applies
    }

    private static func drain(_ it: io_iterator_t) -> Bool {
        var any = false
        while case let s = IOIteratorNext(it), s != 0 {
            any = true
            IOObjectRelease(s)
        }
        return any
    }

    private var fileSource: DispatchSourceFileSystemObject?
    private var debounce: DispatchWorkItem?
    private var lastConfigData: Data?

    /// Watches the directory (editors that save via rename, file created later)
    /// and the file itself (in-place writes such as `cp` over it).
    private func watchConfigDir() {
        try? FileManager.default.createDirectory(at: Paths.configDir, withIntermediateDirectories: true)
        lastConfigData = try? Data(contentsOf: Paths.config)
        configSource = watch(Paths.configDir.path, [.write, .rename, .delete])
        rearmFileWatch()
    }

    private func rearmFileWatch() {
        fileSource?.cancel()
        fileSource = watch(Paths.config.path, [.write, .extend, .rename, .delete])
    }

    private func watch(_ path: String, _ mask: DispatchSource.FileSystemEvent) -> DispatchSourceFileSystemObject? {
        let fd = open(path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: mask, queue: .main)
        src.setEventHandler { [weak self] in self?.configChanged() }
        src.setCancelHandler { close(fd) }
        src.resume()
        return src
    }

    /// Debounced; skips when the bytes did not change.
    private func configChanged() {
        debounce?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            rearmFileWatch()
            let data = try? Data(contentsOf: Paths.config)
            guard data != lastConfigData else { return }
            lastConfigData = data
            reloadConfig()
            schedule(delays: [0])
        }
        debounce = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: item)
    }
}
