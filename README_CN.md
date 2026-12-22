<div align="center">
  <h1>hitap</h1>
  <p>让手边任何一个按键，变成你想要的那个键。一个极小的 macOS 按设备改键工具。</p>
  <p><a href="README.md">English</a> · 中文</p>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg?style=flat-square" alt="License"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black?style=flat-square" alt="macOS 14+">
</div>

> 早期项目，在日常使用中迭代。已在两台 macOS 27 电脑上用 DJI Mic Mini USB 接收器验证；蓝牙设备、重启尚未验证。请用 `make install` 从源码安装。

## 为什么

很多小设备上的按键，发给电脑的信号并没有用：无线麦克风的配对键发「音量+」，翻页笔发 PageDown，脚踏开关发一个字母。hitap 只改写**这一台设备上的这一个键**，把它变成你真正想要的键；拔插、睡眠唤醒之后都会自动恢复。

第一个用法：大疆 DJI Mic Mini 发射器的配对键变成 F5，用来开关微信输入法的语音输入。按一下开始说话，再按一下结束。

## 快速开始

需要 macOS 14 以上和 Swift 工具链（Xcode 或 Command Line Tools）。

```bash
git clone https://github.com/HiYcYang/hitap.git && cd hitap
make install                     # 编译，安装到 ~/.local/bin/hitap，启动后台服务
hitap list                       # 找到设备 ID
hitap probe 2ca3:4011            # 按一下按键，复制显示的 "from" 值
$EDITOR ~/.config/hitap/config.json
hitap doctor                     # 全部 ✓ 即可
```

配置文件（保存后一秒内生效，不用重启）：

```json
{
  "version": 1,
  "rules": [
    {
      "name": "DJI Mic Mini 配对键 → F5",
      "device": { "vid": "0x2CA3", "pid": "0x4011" },
      "from": "consumer.volume_up",
      "to": "key.f5"
    }
  ]
}
```

键名见 `hitap keys`（`key.a`…`key.f24`、方向键、修饰键、`consumer.volume_up` 等），也可以写原始值 `0x7:0x3E`。

**小技巧：** 把按键改成 `key.f13`…`key.f24`（键盘上没有的键），再到任意 App 的快捷键设置里绑定它们。不用任何额外权限，就能实现「按键 → 任意动作」。

## 特点

- **只改指定设备**：按厂商 ID 和产品 ID 匹配，你键盘自己的音量键不受影响。
- **零权限**：后台程序从不读取你的按键，不需要「输入监控」或「辅助功能」权限。只有 `hitap probe` 会读按键，而且只在它运行时读。
- **零轮询**：只响应设备插入（已验证 USB，蓝牙尚未验证）、睡眠唤醒和配置文件变化。实测空闲 CPU 0.0%，内存约 11 MB，程序约 230 KB。
- **安全**：不覆盖其他工具写入的映射；`hitap uninstall` 只移除 hitap 自己写的。配置写坏了会继续用上一份好的。
- **热加载**：保存配置即生效，编辑器「另存后替换」的保存方式也能识别。

## 命令

| 命令 | 作用 |
|---|---|
| `hitap list` | 列出已连接的 HID 设备、ID 和连接方式 |
| `hitap probe [vid:pid] [-t 秒]` | 显示按键发出的信号（终端需要「输入监控」权限） |
| `hitap status` | 后台状态，以及每条规则是否生效 |
| `hitap doctor` | 全面检查，有问题时退出码为 1 |
| `hitap install` / `uninstall` | 注册 / 移除开机自启 |
| `hitap keys` | 全部键名 |

日志：`log show --last 1h --predicate 'subsystem == "ink.ycyang.hitap"'`

## 原理

macOS 支持通过 HID 服务的 `UserKeyMapping` 属性按设备改键（`hidutil property --set` 写的就是它），但设备重新连接后就会失效。hitap 是一个很小的 LaunchAgent：监听 HID 设备出现和睡眠唤醒，然后给每台配置过的设备一次性写入合并后的映射；设备刚插上时可能还没就绪，所以在第 1、3、8 秒各写一次。

## 已验证

| 设备 | 按键发出 | macOS |
|---|---|---|
| DJI Mic Mini（接收器 `2CA3:4011`），发射器配对键 | `consumer.volume_up` | 27.0 |

在该环境下已验证：USB 拔插后自动恢复映射（后台程序不重启）、睡眠唤醒、配置热加载、删除规则、配置写坏时回退、卸载后重新安装无残留。尚未验证：蓝牙设备、重启。

在 App 的快捷键设置里录 F5 时，直接按改过的那个按键（或 fn+F5）。Mac 键盘默认单按 F5 触发的是系统功能，不是 F5，录不进去。

DJI 发射器快速连按两下只算一次，也没有「按住」状态，所以只能当开关用。

DJI 是其所有者的商标。hitap 是独立项目，与 DJI 没有关联，也未获其认可。

## 许可

MIT
