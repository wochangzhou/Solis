# Solis

[English](#english) · [简体中文](#简体中文)

## English

Solis is a small macOS app that makes the built-in display of an M3 Max MacBook Pro easier to read outdoors. It runs in the background without a Dock or menu bar icon. macOS keeps control of the brightness slider.

**Version 1.3, build 8** was developed on macOS 27.3.1 (26C91). Solis relies on private CoreBrightness interfaces that may change with macOS updates. Compatibility with other models and system versions is unverified.

### Build and install

On a Mac with Xcode Command Line Tools installed, run these commands from the repository root.

```sh
bash build.sh
codesign --verify --strict build/Solis.app
```

The build verifies the bundled upstream files and produces an ad hoc signed, unnotarized app. Quit any running copy before copying `build/Solis.app` to `/Applications`. Launch Solis and enable **Automatically adjust brightness** in macOS Displays settings. To start Solis at login, add it in System Settings → General → Login Items & Extensions.

Run `bash Tests/check.sh` for offline checks. The script does not launch Solis or run the live display trial.

### Everyday use

The settings window is in Chinese. Double-click Solis to open it. The status shows whether boosting is active, ambient light in lux and estimated SDR white in nits (system backlight reading × gain). **自动增亮** toggles automatic boosting and remembers your choice. Closing the window keeps the app running. **退出 Solis** quits it.

Solis uses linear highlight compression above the estimated SDR white point. At full boost it calibrates the nominal target T to min(T, 0.692 × T + 73.2) before applying headroom limits. The fit comes from visual matches at 250–400 nits. At 1,000 nits it extrapolates to a 765.2-nit request. This is not a measured luminance.

With automatic boosting enabled, set the slider (0–12000 lux, 100 lux steps) and check **模拟照度（实际增亮）**. This changes actual display output while simulating only the light sensor input to Solis. Uncheck it, close or minimize settings, or pause boosting to return to the sensor. Simulation is never saved.

- Above 5,000 lux, Solis waits one second for confirmation. The target gain increases with ambient light up to 8,000 lux. At or below 5,000 lux, it starts fading back to normal.
- Solis uses a small EDR window and a scaled copy of the RGB display transfer table. The estimated gain is capped at 1.667× and depends on current EDR headroom. The 1,000-nit limit is an estimate. Actual luminance, color accuracy and HDR highlight preservation are unverified.
- Boosting requires an unmirrored built-in display, automatic brightness, sufficient display capacity, Low Power Mode off and a thermal state below serious. Adjusting the brightness slider keeps outdoor boost active while these conditions hold.

### Restore the display

Avoid running other brightness boosters or utilities that continuously rewrite the display transfer table. Pause Solis before uninstalling. It checks the original table on restore and yields if another app has changed the table. If restoration cannot be confirmed after three attempts, Solis cancels the quit request and retries in the background. Once restoration succeeds, quit again.

### Upstream updates

Once a week, Solis checks [XDR Boost](https://github.com/raycast/extensions/tree/main/extensions/xdr-boost/swift/Sources/XDRBoostHelper). The adaptive headroom share follows XDR Boost (bundled value 0.60, accepted range 0.50–0.65). It accepts only recognized tuning changes within predefined limits, applied on the next boost. Other code changes require manual review. Solis never executes downloaded source code.

### License

Solis is licensed under the [MIT License](LICENSE). Copyright © 2026 wochangzhou.

Solis uses the [XDR Boost Swift core](Upstream/ORIGIN) by Chris Messina. See the [third-party notices](Upstream/NOTICE.md) for the credits and MIT license terms for Headroom, xdr-lift and Illuminate.

## 简体中文

Solis 是一款为 M3 Max MacBook Pro 内屏设计的 macOS 户外增亮工具。它在后台运行，不显示 Dock 或菜单栏图标，系统亮度滑块仍由 macOS 管理。

**1.3 版，构建 8** 的开发环境为 macOS 27.3.1（26C91）。Solis 依赖私有 CoreBrightness 接口，系统更新后可能失效。其他机型和系统版本的兼容性尚未验证。

### 构建与安装

在已安装 Xcode 命令行工具的 Mac 上，进入仓库根目录执行以下命令。

```sh
bash build.sh
codesign --verify --strict build/Solis.app
```

构建脚本会校验随附的上游文件，生成本机临时签名、未经公证的应用。先正常退出已运行的旧版，再将 `build/Solis.app` 复制到 `/Applications`。启动 Solis，并在 macOS 显示器设置中开启**自动调节亮度**。如需登录时启动，在系统设置 → 通用 → 登录项与扩展中添加 Solis。

运行 `bash Tests/check.sh` 可执行离线检查。脚本不会启动 Solis 或运行实屏测试。

### 日常使用

双击 Solis 打开设置。设置窗口顶部显示增亮状态、环境照度（lux）和估算 SDR 白亮度（系统背光读数 × 增益，单位为 nits）。**自动增亮**开关会记住上次选择。关窗后继续监听，点击**退出 Solis** 结束运行。

增亮时自动估算 SDR 白点，白点以上线性压缩高光。满档目标 T 按 min(T, 0.692 × T + 73.2) 校准，并受实时余量限制。拟合依据为 250–400 nits 的目视匹配，1000 nits 目标外推为 765.2 nits 请求值，实际出光未经测量。

开启自动增亮后，可先拖动滑块选择照度（0–12000 lux，每档 100 lux），再勾选**模拟照度（实际增亮）**。仅替换 Solis 使用的环境光读数，屏幕会实际增亮。取消勾选、关窗、最小化或暂停增亮会结束模拟。模拟状态不保存。

- 照度超过 5000 lux 并持续确认 1 秒后，目标增益随照度升高，达到 8000 lux 时取当前上限。照度降至 5000 lux 或以下时开始渐退。
- Solis 使用微型 EDR 窗口和按比例放大的 RGB 显示色表副本。估算增益最高为 1.667 倍，受实时 EDR 余量限制。1000 nits 是估算上限，实际亮度、色准及 HDR 高光保留情况尚未经过光学验证。
- 增亮要求内屏未镜像、系统自动亮度已开启、显示能力充足、低电量模式已关闭，且系统热状态低于严重级别。满足增亮条件时，调节亮度滑块不会中断增亮。

### 恢复显示

避免同时运行其他增亮程序或持续改写显示色表的工具。卸载前请先暂停增亮。Solis 会在恢复时校验原表，发现其他程序已改写色表时会让出控制。若退出时连续三次无法确认恢复，Solis 会取消退出并在后台重试。恢复成功后请再次退出。

### 上游更新

Solis 每周检查一次 [XDR Boost](https://github.com/raycast/extensions/tree/main/extensions/xdr-boost/swift/Sources/XDRBoostHelper)。自适应余量系数跟随 XDR Boost（内置值 0.60，允许范围 0.50–0.65）。仅同步可识别且在预设范围内的参数变更，下次增亮时生效。其他代码变更需人工审核。Solis 不会执行下载的源码。

### 开源许可

Solis 采用 [MIT 许可证](LICENSE)。版权所有 © 2026 wochangzhou。

Solis 使用了 Chris Messina 的 [XDR Boost Swift 核心代码](Upstream/ORIGIN)。Headroom、xdr-lift 和 Illuminate 的作者署名与 MIT 许可条款见[第三方声明](Upstream/NOTICE.md)。
