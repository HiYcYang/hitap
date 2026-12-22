# hitap

macOS tool that remaps buttons on one specific HID device (by VID/PID) using `UserKeyMapping`, kept alive by a LaunchAgent.

## Principles (do not break)

1. Never read the user's keys by default. Only `hitap probe` reads input, and only while it runs.
2. Never ask for extra permissions by default (no Input Monitoring, no Accessibility for the remap path).
3. No polling when idle. React to HID arrival, wake, and config file events only.
4. Only touch devices matched explicitly in the config.
5. Only remove mappings hitap wrote itself (`state.json`); leave foreign mappings alone.

## Layout

- `Sources/HitapCore`: pure logic (config parsing, usage names, `plan`). No IOKit, files, or processes. Everything here is unit-tested.
- `Sources/hitap`: macOS boundary (IOKit HID services, daemon, launchd, CLI).
- `Tests/HitapCoreTests`: swift-testing.

## Commands

- `make build`, `make test`, `make install`, `make size`
- Hardware checks are manual: plug/unplug the device, sleep/wake, edit the config, then `hitap doctor`.

## Conventions

- `UserKeyMapping` is replaced as a whole per service: always write one merged array per device.
- Identifier: `ink.ycyang.hitap` (LaunchAgent label, log subsystem).
- Keep the binary small: no third-party dependencies without measuring `make size` first.
