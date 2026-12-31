# Solis

[English](#english) · [简体中文](#简体中文)

## English

**M4-style automatic outdoor brightness for M1, M2 and M3 MacBook Pro models with Liquid Retina XDR.**

Solis aims to bring the native outdoor brightness experience of M4, M5 and future MacBook Pro generations to earlier XDR displays. Walk into sunlight and the screen gradually brightens. Step back into the shade and the extra brightness fades away. macOS still controls automatic brightness and the brightness slider. Leave System Integrity Protection (SIP) enabled.

**Watching HDR video outdoors is a core design goal.** Solis brightens everyday SDR content while reserving room for HDR highlights, so you can still see detail in bright clouds or sunlight reflected on water. Solis approximates Apple’s behavior independently. Exact HDR rendering can vary with the display, player and content.

If you’ve used Vivid, Lunar, BetterDisplay or BrightIntosh to raise brightness manually, the difference here is how you use Solis. Enable it once and let ambient light control the boost. There’s no extra brightness slider to manage.

Solis runs locally, with no Dock icon, menu bar item, network requests or telemetry. Settings follow your language preferences and are available in English and Simplified Chinese.

### Which Macs can use it?

**1.8.3 · Build 25** uses ambient light, display limits and available HDR headroom to adjust the display automatically. The calibration reference uses 2× the base reading on 500-nit panels and 5/3× on 600-nit panels, capped at 1,000 nits.

| Built-in Liquid Retina XDR display | Nominal SDR / peak HDR | Panel gain limit | Status |
| --- | --- | --- | --- |
| 14″ and 16″ MacBook Pro, M1 Pro/Max or M2 Pro/Max | 500 / 1600 nits | 2× | Experimental, awaiting hardware feedback |
| 14″ and 16″ MacBook Pro, M3 family | 600 / 1600 nits | 5/3× | Developed on M3 Max, macOS 27.3.1 |

External monitors, mirrored displays, MacBook Air and 13″ MacBook Pro are outside the scope of this build. The Apple silicon build targets macOS 13 and later. Actual compatibility depends on private CoreBrightness readings, which can vary by model and OS version. Missing required readings prevent boosting.

### Build and get started

Install Xcode Command Line Tools. From the repository root, run:

```sh
bash Tests/check.sh
bash build.sh
codesign --verify --deep --strict build/Solis.app
```

The checks run offline without changing the display. The build verifies the bundled upstream files and produces an ad hoc signed, unnotarized app.

1. If upgrading, turn off **Automatic Boost** and quit Solis. Copy the entire `build/Solis.app` to `/Applications`.
2. Turn on **Automatically adjust brightness** in macOS Displays settings. Open Solis and enable **Automatic Boost**.
3. Close the window to keep Solis running. Double-click Solis to reopen settings or quit. To launch at login, add Solis in System Settings → General → Login Items.

### Preview indoors

With macOS automatic brightness and Solis **Automatic Boost** enabled, open Solis settings. Point a flashlight or your phone’s LED in flashlight mode at the ambient light sensor near the camera at the top of the display. Watch the lux reading. If it stays above 5,000 lux for one second and system conditions allow, the boost will gradually increase. Move the light away to watch the boost fade as the reading drops back to 5,000 lux or below.

This previews the automatic transition. A flashlight cannot reproduce daylight or measure screen brightness.

### What to expect outdoors

Solis gradually brightens the screen after one second above 5,000 lux. It requests the full available boost at 8,000 lux and fades back to normal at 5,000 lux or below. To avoid repeated starts near the threshold, Solis keeps the session open until light drops to 4,500 lux or below and the fade finishes. Low Power Mode, high temperatures or a system brightness cap below 1,000 nits can prevent boosting.

Solis brightens everyday content while gradually compressing HDR highlights to preserve detail.

**Target brightness** is the theoretical target before calibration, up to 1,000 nits. The **multiplier** shows how much boost Solis is applying right now. The target is not a measurement of screen output.

### Recovery and feedback

Avoid running multiple utilities that rewrite the display color table. The bundled SolisLUT helper saves the original table, checks ownership before writing and attempts recovery if the app exits unexpectedly. It yields to external changes. If restoration is unconfirmed, Solis cancels quitting and retries. Wait for recovery and quit again before uninstalling. Killing both processes or losing the display service can prevent recovery.

[Report an issue](https://github.com/wochangzhou/Solis/issues) with your Mac model, screen size, macOS version, display preset, Solis status and approximate lux reading. Feedback from M1 and M2 owners is especially helpful. Please omit serial numbers.

### License

[MIT](LICENSE) © 2026 wochangzhou. Includes the [XDR Boost Swift core](Upstream/ORIGIN) by Chris Messina. See [third-party notices](Upstream/NOTICE.md) for Headroom, xdr-lift and Illuminate credits and MIT terms.

## 简体中文

**让配备 Liquid Retina XDR 屏幕的 M1、M2、M3 系列 MacBook Pro 也能像 M4 一样，在户外自动增亮。**

Solis 的目标是让早期机型也能用上 M4、M5 及后续新款 MacBook Pro 的原生户外亮度体验。走到阳光下，屏幕逐渐变亮。回到阴凉处，额外增益自动淡出。自动亮度和亮度滑块仍由 macOS 管理，请保持系统完整性保护（SIP）开启。

**在户外也能正常观看 HDR 视频，是 Solis 的核心设计目标。** Solis 在提亮日常 SDR 内容的同时，为 HDR 高光保留亮度余量，尽量让你看清亮云的层次和水面反光的细节。Solis 通过独立实现模拟苹果的原生行为，实际 HDR 表现会受屏幕、播放器和片源影响。

如果你用过 Vivid、Lunar、BetterDisplay 或 BrightIntosh 手动调高亮度，Solis 的使用方式会有所不同。开启一次后，环境光决定何时增亮、增亮多少，无需再调一根亮度滑块。

Solis 在本地后台运行，不显示 Dock 或菜单栏图标，不联网、不收集遥测数据。设置界面跟随系统语言偏好，支持英文和简体中文。

### 适用机型

**1.8.3 版 · 构建 25** 根据环境光、屏幕规格和可用 HDR 余量自动调节屏幕亮度。校准参考值按基础亮度读数计算，500 nits 面板乘以 2，600 nits 面板乘以 5/3，均以 1000 nits 为上限。

| 内置 Liquid Retina XDR 屏幕 | 标称 SDR / HDR 峰值 | 面板增益上限 | 验证情况 |
| --- | --- | --- | --- |
| 14、16 英寸 MacBook Pro，M1 Pro/Max 或 M2 Pro/Max | 500 / 1600 nits | 2 倍 | 实验性支持，待实机反馈 |
| 14、16 英寸 MacBook Pro，M3 系列 | 600 / 1600 nits | 5/3 倍 | 开发基线为 M3 Max、macOS 27.3.1 |

本版不支持外接显示器、镜像屏幕、MacBook Air 或 13 英寸 MacBook Pro。构建目标为 Apple 芯片和 macOS 13 及以上。实际兼容性取决于 CoreBrightness 私有接口，机型或系统版本不同可能导致读数变化。缺少必要读数时不会增亮。

### 构建与使用

安装 Xcode 命令行工具后，在仓库根目录运行以下命令。

```sh
bash Tests/check.sh
bash build.sh
codesign --verify --deep --strict build/Solis.app
```

离线检查不会改变屏幕显示。构建脚本会校验随附的上游文件，生成临时签名、未经公证的应用。

1. 升级前先关闭**自动增亮**并正常退出 Solis。将整个 `build/Solis.app` 复制到 `/Applications`。
2. 在 macOS 显示器设置中开启**自动调节亮度**，打开 Solis 并开启**自动增亮**。
3. 关窗后继续运行。双击 Solis 可重新打开设置或退出。需要开机自启时，在系统设置 → 通用 → 登录项中添加 Solis。

### 在室内预览效果

开启 macOS 的**自动调节亮度**和 Solis 的**自动增亮**，打开 Solis 设置窗口。用手电筒或手机闪光灯（手电筒模式）照向屏幕顶部摄像头附近的环境光传感器，观察窗口中的照度读数。照度持续超过 5000 lux 满 1 秒且系统条件允许时，增益会逐渐升高。移开光源，照度回落到 5000 lux 或以下后，增益会逐渐退回正常水平。

这个方法可以预览自动增亮和恢复的过程。手电筒无法复现真实日光，也不能用来测量屏幕亮度。

### 户外表现

环境照度超过 5000 lux 并持续 1 秒后，屏幕开始逐渐变亮。达到 8000 lux 时，Solis 会请求当前可用的最大增益。回落到 5000 lux 或以下时，屏幕逐渐恢复。为避免在临界点反复启停，Solis 会保留增亮会话，直到照度降至 4500 lux 或以下且渐退完成。低电量模式、严重发热或系统亮度上限低于 1000 nits 时会停用增亮。

Solis 提亮日常内容，同时平滑压缩 HDR 高光，尽量保留亮部细节。

设置页的**目标亮度**表示校准前的理论目标，最高为 1000 nits。**倍率**表示 Solis 此刻实际施加的增益。目标亮度仅供参考，屏幕实际亮度未经仪器测量。

### 恢复与反馈

避免同时运行多个改写显示色表的工具。随附的 SolisLUT 助手会保存原表、写入前检查归属，在主程序意外退出时尝试恢复。其他程序接管色表后，Solis 会让出控制。若无法确认恢复，Solis 会取消退出并重试。请等恢复完成后再次退出，再卸载应用。两个进程同时被强制结束或显示服务不可用时，无法保证恢复。

欢迎[提交反馈](https://github.com/wochangzhou/Solis/issues)，尤其期待 M1、M2 用户的实机体验。请提供机型、屏幕尺寸、macOS 版本、显示器预设、Solis 状态和大致照度，无需提供序列号。

### 开源许可

[MIT 许可证](LICENSE) © 2026 wochangzhou。使用了 Chris Messina 的 [XDR Boost Swift 核心代码](Upstream/ORIGIN)。Headroom、xdr-lift 和 Illuminate 的作者署名与 MIT 许可条款见[第三方声明](Upstream/NOTICE.md)。
