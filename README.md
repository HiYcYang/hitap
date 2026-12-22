<div align="center">
  <h1>hitap</h1>
  <p>Turn any button into the key you want. A tiny macOS daemon for per-device key remapping.</p>
  <p>English · <a href="README_CN.md">中文</a></p>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square" alt="License"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?style=flat-square" alt="macOS 14+">
</div>

> Early-stage project, built from daily use. Tested with a DJI Mic Mini USB receiver on two Macs running macOS 27. Bluetooth devices and reboot are not yet verified. Build from source with `make install`.

## Why

Lots of gadgets have a button that sends something useless to your Mac: a wireless mic's link button sends Volume Up, a presenter sends Page Down, a foot pedal sends a letter. hitap rewrites that one button, on that one device only, into the key you actually want, and keeps it that way across replugging and sleep.

First use case: the link button on a DJI Mic Mini transmitter becomes F5, which starts and stops WeType (微信输入法) voice input. Press once to talk, press again to stop.

## Quick Start

Requires macOS 14+ and the Swift toolchain (Xcode or Command Line Tools).

```bash
git clone https://github.com/HiYcYang/hitap.git && cd hitap
make install                     # builds, installs ~/.local/bin/hitap, starts the LaunchAgent
hitap list                       # find your device ID
hitap probe 2ca3:4011            # press the button, copy the "from" value
$EDITOR ~/.config/hitap/config.json
hitap doctor                     # everything green?
```

Config (changes apply within a second, no restart):

```json
{
  "version": 1,
  "rules": [
    {
      "name": "DJI Mic Mini link button → F5",
      "device": { "vid": "0x2CA3", "pid": "0x4011" },
      "from": "consumer.volume_up",
      "to": "key.f5"
    }
  ]
}
```

Key names: `hitap keys` (`key.a`…`key.f24`, arrows, modifiers, `consumer.volume_up`, …) or raw `0x7:0x3E`.

**Tip:** map buttons to `key.f13`…`key.f24` (keys your keyboard doesn't have), then bind those in any app's shortcut settings. That gives you "button → any action" with zero extra permissions.

## Features

- **Per-device only**: rules match by vendor/product ID. Your keyboard's own volume keys are untouched.
- **Zero permissions**: the daemon never reads your keystrokes and needs no Input Monitoring or Accessibility. Only `hitap probe` reads input, and only while it runs.
- **Zero polling**: reacts to device arrival (USB tested; Bluetooth not yet), wake from sleep, and config file changes. Measured 0.0% idle CPU, ~11 MB RSS, ~230 KB binary.
- **Safe**: never overwrites mappings written by other tools, and `hitap uninstall` removes only what hitap wrote. A broken config keeps the last good one.
- **Hot reload**: save the config and it applies, including edits via rename-on-save.

## Commands

| Command | What it does |
|---|---|
| `hitap list` | Connected HID devices with IDs and transport |
| `hitap probe [vid:pid] [-t s]` | Print what a button sends (needs Input Monitoring for your terminal) |
| `hitap status` | Daemon state and whether each rule is live |
| `hitap doctor` | Full check, exit 1 on failure |
| `hitap install` / `uninstall` | Register / remove the LaunchAgent |
| `hitap keys` | All key names |

Logs: `log show --last 1h --predicate 'subsystem == "ink.ycyang.hitap"'`

## How it works

macOS supports per-device key remapping through the `UserKeyMapping` property on HID services (the same thing `hidutil property --set` writes), but it resets whenever the device reconnects. hitap is a small LaunchAgent that watches for HID devices appearing and for wake, then writes one merged mapping per configured device, retrying at 1/3/8 s while a freshly attached device settles.

## Tested

| Device | Button sends | macOS |
|---|---|---|
| DJI Mic Mini (receiver `2CA3:4011`), transmitter link button | `consumer.volume_up` | 27.0 |

Verified on that setup: USB replug restores the mapping automatically (daemon kept running), sleep/wake, config hot reload, rule removal, broken config fallback, clean uninstall and reinstall. Not yet verified: Bluetooth devices, reboot.

To bind F5 in an app's shortcut recorder, press the remapped button itself (or fn+F5). By default, F5 alone on a Mac keyboard triggers a system function, not F5.

Quick double presses on the DJI transmitter arrive as one press, and it has no press-and-hold, so it works as a toggle only.

DJI is a trademark of its owner. hitap is an independent project, not affiliated with or endorsed by DJI.

## License

MIT
