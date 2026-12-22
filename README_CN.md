<div align="center">
  <h1>hitap</h1>
  <p><b>让手边任何一个按键，变成你想要的那个键。</b></p>
  <p>一个极小的 macOS 按设备改键工具。</p>
  <p><a href="README.md">English</a> · 中文</p>
</div>

## 特点

- **只改指定设备**：无线麦克风的「音量+」变成 F5，键盘自己的音量键不受影响
- **零权限、零轮询**：不读你的按键，不要「输入监控」「辅助功能」，空闲不占 CPU
- **自动恢复**：拔插、睡眠唤醒之后映射自己回来
- **不碰别人的**：只删自己写的映射，配置写坏了继续用上一份好的

## 安装

需要 macOS 14 以上和 Swift 工具链。

```bash
git clone https://github.com/HiYcYang/hitap.git && cd hitap
make install      # 安装并启动后台服务
hitap list        # 找到设备 ID
hitap probe 2ca3:4011   # 按一下按键，看它发出什么
```

把结果写进 `~/.config/hitap/config.json`，保存即生效：

```json
{
  "version": 1,
  "rules": [
    { "device": { "vid": "0x2CA3", "pid": "0x4011" }, "from": "consumer.volume_up", "to": "key.f5" }
  ]
}
```

`hitap doctor` 全部 ✓ 就好了。键名见 `hitap keys`。

## 常见问题

- **支持哪些设备？** 已在两台 macOS 27 电脑上用 DJI Mic Mini USB 接收器验证；蓝牙设备、重启尚未验证。
- **App 里录不进 F5？** 直接按改过的那个按键，或 fn+F5。
- **想让按键做别的事？** 改成 `key.f13`…`key.f24`，再到任意 App 的快捷键里绑定。
- **怎么卸载？** `hitap uninstall`，只移除 hitap 自己写的东西。

DJI 是其所有者的商标，hitap 与 DJI 无关。MIT 许可。
