<div align="center">
  <h1>hitap</h1>
  <p><b>Turn any button into the key you want.</b></p>
  <p>A tiny macOS daemon for per-device key remapping.</p>
  <p>English · <a href="README_CN.md">中文</a></p>
</div>

## Features

- **One device only**: a wireless mic's Volume Up becomes F5; your keyboard's volume keys stay untouched
- **Zero permissions, zero polling**: never reads your keystrokes, no Input Monitoring or Accessibility, no idle CPU
- **Self-healing**: the mapping comes back after replug and sleep
- **Leaves others alone**: removes only what it wrote; a broken config keeps the last good one

## Install

Requires macOS 14+ and the Swift toolchain.

```bash
git clone https://github.com/HiYcYang/hitap.git && cd hitap
make install      # install and start the LaunchAgent
hitap list        # find your device ID
hitap probe 2ca3:4011   # press the button, see what it sends
```

Put the result in `~/.config/hitap/config.json`. It applies on save:

```json
{
  "version": 1,
  "rules": [
    { "device": { "vid": "0x2CA3", "pid": "0x4011" }, "from": "consumer.volume_up", "to": "key.f5" }
  ]
}
```

Run `hitap doctor` until everything is green. Key names: `hitap keys`.

## FAQ

- **Which devices?** Tested with a DJI Mic Mini USB receiver on two Macs running macOS 27. Bluetooth and reboot not yet verified.
- **An app won't record F5?** Press the remapped button itself, or fn+F5.
- **Want the button to do something else?** Map it to `key.f13`…`key.f24`, then bind that in any app's shortcut settings.
- **Uninstall?** `hitap uninstall` removes only what hitap wrote.

DJI is a trademark of its owner; hitap is not affiliated with DJI. MIT licensed.
