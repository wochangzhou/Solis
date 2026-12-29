import Cocoa
import ServiceManagement

let app = NSApplication.shared
final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    lazy var metrics = NSTextField(labelWithString: "")
    lazy var status = NSTextField(labelWithString: "")
    lazy var toggle = NSButton(checkboxWithTitle: "自动增亮", target: nil, action: nil)
    lazy var update = NSTextField(wrappingLabelWithString: "")
    lazy var simulate = NSButton(
        checkboxWithTitle: "模拟照度（实际增亮）", target: self, action: #selector(changeSimulation))
    lazy var slider = NSSlider(
        value: 8000, minValue: 0, maxValue: 12000, target: self, action: #selector(adjustLux))
    lazy var selection = NSTextField(labelWithString: "")
    var simulatedLux: Double?
    var settings: NSWindow?
    var message: String?
    var lux = Double.nan
    var loginLaunch = false
    let engine = Engine()
    var enabled = false, blocked = false
    var policy = Policy()
    var adaptive = Adaptive()
    var idleSince: Double?
    var timer: Timer?
    var previous = ProcessInfo.processInfo.systemUptime
    var pauses = Set<String>()
    var wakeCheck: Timer?
    func detectLogin() {
        let event = NSAppleEventManager.shared().currentAppleEvent
        loginLaunch =
            loginLaunch || event?.paramDescriptor(forKeyword: AEKeyword(keyAELaunchedAsLogInItem)) != nil
            || event?.attributeDescriptor(forKeyword: AEKeyword(keyAELaunchedAsLogInItem)) != nil
            || event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
                == OSType(keyAELaunchedAsLogInItem)
    }
    func applicationWillFinishLaunching(_ notification: Notification) { detectLogin() }
    func applicationDidFinishLaunching(_ notification: Notification) {
        detectLogin()
        let install = CommandLine.arguments.contains("--install-silent")
        if install && SMAppService.mainApp.status == .notRegistered {
            do { try SMAppService.mainApp.register() } catch {
                NSLog("Solis login registration: %@", error.localizedDescription)
            }
        }
        let ws = NSWorkspace.shared.notificationCenter
        for (off, on) in [
            (NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification),
            (NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification),
            (NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification),
        ] {
            ws.addObserver(forName: off, object: nil, queue: .main) { [weak self] _ in
                self?.pause(off.rawValue, true)
            }
            ws.addObserver(forName: on, object: nil, queue: .main) { [weak self] _ in
                self?.pause(off.rawValue, false)
            }
        }
        for (n, v) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
            DistributedNotificationCenter.default().addObserver(forName: .init(n), object: nil, queue: .main)
            { [weak self] _ in self?.pause("lock", v) }
        }
        check()
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in self?.check() }
        enabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true
        tick()
        if !install && !loginLaunch { showSettings() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        if !pauses.isEmpty { verifyWake() }
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func showSettings() {
        if settings == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 398),
                styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            win.title = "Solis 设置"
            win.isReleasedWhenClosed = false
            let body = win.contentView!
            func put(_ v: NSView, _ y: Int, _ h: Int, _ x: Int = 24, _ width: Int = 352) {
                v.frame = NSRect(x: x, y: y, width: width, height: h)
                body.addSubview(v)
            }
            let icon = NSImageView()
            icon.image = NSApp.applicationIconImage
            icon.imageScaling = .scaleProportionallyUpOrDown
            put(icon, 311, 58, 18, 58)
            let title = NSTextField(labelWithString: "内屏户外增亮")
            title.font = .systemFont(ofSize: 17, weight: .semibold)
            put(title, 352, 23, 86, 295)
            status.font = .systemFont(ofSize: 13, weight: .medium)
            put(status, 329, 20, 86, 295)
            metrics.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
            metrics.textColor = .secondaryLabelColor
            metrics.toolTip = "环境照度与估算 SDR 白亮度。亮度由系统背光读数乘以 Solis 增益得到。"
            put(metrics, 306, 20, 86, 295)
            toggle.target = self
            toggle.action = #selector(change)
            put(toggle, 264, 24)
            let hint = NSTextField(labelWithString: "关闭窗口后继续在后台运行。双击 Solis 可再次打开。")
            hint.font = .systemFont(ofSize: 12)
            hint.textColor = .secondaryLabelColor
            put(hint, 238, 19)
            put(simulate, 203, 24, 24, 246)
            selection.alignment = .right
            selection.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
            put(selection, 205, 20, 270, 106)
            slider.isContinuous = true
            slider.setAccessibilityLabel("模拟照度（lux）")
            put(slider, 173, 24)
            let note = NSTextField(labelWithString: "0–12000 lux · 关窗或最小化后恢复环境光采样")
            note.font = .systemFont(ofSize: 12)
            note.textColor = .secondaryLabelColor
            put(note, 148, 19)
            let line = NSBox()
            line.boxType = .separator
            put(line, 132, 1)
            let menu = NSPopUpButton(frame: .zero, pullsDown: true)
            menu.addItem(withTitle: "上游记录")
            let entry = NSMenuItem(title: "XDR Boost", action: #selector(history(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = "raycast/extensions/main/" + XDR.path
            menu.menu?.addItem(entry)
            update.font = .systemFont(ofSize: 12)
            put(update, 76, 41, 24, 235)
            put(menu, 83, 32, 271, 108)
            let login = NSButton(title: "登录项设置…", target: self, action: #selector(loginSettings))
            put(login, 18, 32, 18, 125)
            let quitButton = NSButton(title: "退出 Solis", target: self, action: #selector(quit))
            put(quitButton, 18, 32, 270, 110)
            win.delegate = self
            win.center()
            settings = win
        }
        refreshSettings()
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) { endSimulation() }
    func windowWillMiniaturize(_ notification: Notification) { endSimulation() }
    func endSimulation() {
        guard simulatedLux != nil else { return }
        simulatedLux = nil
        tick()
    }
    @objc func changeSimulation() {
        simulatedLux = simulate.state == .on ? slider.doubleValue : nil
        tick()
    }
    @objc func adjustLux() {
        slider.doubleValue = (slider.doubleValue / 100).rounded() * 100
        selection.stringValue = String(format: "%.0f lux", slider.doubleValue)
        guard let old = simulatedLux, old != slider.doubleValue else { return }
        simulatedLux = slider.doubleValue
        // Wake an idle sampler immediately, but keep display writes on the existing timer.
        if (old <= 5000) != (slider.doubleValue <= 5000) { tick() }
    }
    func windowDidDeminiaturize(_ notification: Notification) { refreshSettings() }
    func refreshSettings() {
        update.stringValue = UserDefaults.standard.string(forKey: "xdrSummary1") ?? "每周检查上游更新"
        refreshStatus()
    }
    func refreshStatus() {
        simulate.isEnabled = enabled && pauses.isEmpty
        simulate.state = simulatedLux == nil ? .off : .on
        selection.stringValue = String(format: "%.0f lux", slider.doubleValue)
        toggle.state = enabled ? .on : .off
        let active = engine.gain > 1 && message == nil
        status.textColor = active ? .systemGreen : .labelColor
        status.stringValue =
            message
            ?? (active
                ? String(format: "已触发 · 正在增亮 ×%.2f", engine.gain)
                : engine.window == nil ? "未触发 · 原生显示" : "等待增亮")
        guard enabled, pauses.isEmpty, lux >= 0, lux < 200000 else {
            metrics.stringValue = ""
            return
        }
        let white = reading("NitsPhysical") * engine.gain
        metrics.stringValue = String(format: simulatedLux == nil ? "照度 %.0f lux" : "模拟 %.0f lux", lux)
        if white.isFinite, white > 0, !blocked, !engine.conflict {
            metrics.stringValue += String(format: "   ·   估算 %.0f nits", white)
        }
    }
    @objc func loginSettings() { SMAppService.openSystemSettingsLoginItems() }
    var showingSettings: Bool { settings?.isVisible == true && settings?.isMiniaturized == false }
    func check() {
        Updates.check { [weak self] s in
            if let self, self.showingSettings { self.update.stringValue = s }
        }
    }
    @objc func history(_ item: NSMenuItem) {
        guard let path = item.representedObject as? String else { return }
        NSWorkspace.shared.open(
            URL(
                string: "https://github.com/"
                    + path.replacingOccurrences(of: "/main/", with: "/commits/main/"))!)
    }
    func pause(_ key: String, _ flag: Bool) {
        wakeCheck?.invalidate()
        if flag {
            pauses.insert(key)
        } else {
            pauses.remove(key)
            if !pauses.isEmpty { verifyWake() }
        }
        tick()
    }
    // A wake or unlock may arrive without every matching resume notification.
    func verifyWake(retry: Bool = true) {
        wakeCheck?.invalidate()
        wakeCheck = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            guard let self, !self.pauses.isEmpty else { return }
            let session = CGSessionCopyCurrentDictionary() as? [String: Any]
            let awake = Solis.panel().map { CGDisplayIsAsleep($0.1) == 0 } ?? false
            if Wake.ready(session, awake: awake) {
                self.pauses.removeAll()
                self.tick()
            } else if retry {
                self.verifyWake(retry: false)
            }
        }
    }
    func schedule(_ delay: Double) {
        timer?.invalidate()
        let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in self?.tick() }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }
    func releaseBoost() {
        idleSince = nil
        adaptive = Adaptive()
        policy = Policy()
        if !engine.stop() {
            if engine.conflict { blocked = true }
            message = engine.conflict ? "显示配置已改变，已让出控制" : "恢复待确认，正在重试"
            if engine.base != nil { schedule(1) }
        }
    }
    @objc func change() {
        enabled.toggle()
        blocked = false
        UserDefaults.standard.set(enabled, forKey: "enabled")
        tick()
    }

    @objc func quit() { NSApp.terminate(nil) }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        timer?.invalidate()
        for attempt in 0..<3 {
            if attempt > 0 { Thread.sleep(forTimeInterval: 0.05) }
            engine.stop()
            if engine.base == nil { return .terminateNow }  // Restored or another app took over.
        }
        blocked = true
        message = "恢复未确认，已取消退出，正在重试"
        schedule(1)
        if showingSettings { refreshStatus() }
        return .terminateCancel
    }
    func tick() {
        timer?.invalidate()
        defer { if showingSettings { refreshStatus() } }
        guard enabled, pauses.isEmpty else {
            simulatedLux = nil
            message = "已暂停"
            releaseBoost()
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - previous
        previous = now
        lux = simulatedLux ?? reading("AggregatedLux")
        guard lux.isFinite, lux >= 0, lux < 200000 else {
            message = "等待环境光读数"
            schedule(3)
            releaseBoost()
            return
        }
        if lux <= 5000 { blocked = false }
        message = nil
        if engine.base != nil && engine.window == nil {
            releaseBoost()
            if engine.base == nil { schedule(2) }
            return
        }
        if blocked {
            message = "已让出控制 · 等待光线回落"
            schedule(2)
            return
        }
        if dt > 5 { policy = Policy() }
        let goal = policy.target(lux, now)
        if goal == 1 && engine.base == nil {
            schedule(lux > 5000 ? 0.5 : 2)
            return
        }
        guard safe() else {
            message = "系统限制 · 原生显示"
            schedule(2)
            releaseBoost()
            return
        }
        guard reading("DisplayServicesBrightness").isFinite else {
            message = "等待系统亮度读数"
            schedule(2)
            releaseBoost()
            return
        }
        guard let idPrefix = Bundle.main.bundleIdentifier else {
            releaseBoost()
            return
        }
        if NSWorkspace.shared.runningApplications.contains(where: {
            guard let id = $0.bundleIdentifier else { return false }
            return id != idPrefix && id.hasPrefix(idPrefix)
        }) {
            message = "测试版运行中，已暂停"
            schedule(3)
            releaseBoost()
            return
        }
        let base = reading("NitsPhysical")
        guard base.isFinite, base > 0 else {
            message = "等待基础亮度"
            schedule(3)
            releaseBoost()
            return
        }
        let fullGain = calibratedGain(base: base)
        if engine.base == nil {
            guard engine.begin() else {
                message = "等待内屏、色彩表或 EDR 就绪"
                schedule(2)
                return
            }
            schedule(0.25)
            return
        }
        guard let (screen, id) = Solis.panel(), id == engine.id else {
            releaseBoost()
            schedule(2)
            return
        }
        let headroom = screen.maximumExtendedDynamicRangeColorComponentValue
        let target = bounded(
            adaptive.target(goal, headroom: headroom, now: now, tuning: engine.tuning, fullGain: fullGain))
        let next = Policy.ramp(engine.gain, target, dt)
        if next <= 1 && goal <= 1 {
            schedule(2)
            releaseBoost()
            return
        }
        let old = engine.gain
        guard engine.set(next) else {
            if engine.conflict { blocked = true }
            message = "显示状态变化，正在重试"
            schedule(2)
            releaseBoost()
            return
        }
        if engine.gain <= 1 {
            if idleSince == nil { idleSince = now }
            if let since = idleSince, now - since >= 6 {
                message = "暂无增亮余量"
                schedule(30)
                releaseBoost()
                return
            }
        } else {
            idleSince = nil
        }
        schedule(abs(engine.gain - old) > 0.0001 ? 0.12 : 0.6)
    }
}
if NSRunningApplication.runningApplications(withBundleIdentifier: "local.wochang.Solis").contains(where: {
    $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
}) {
    exit(0)
}
let delegate = Controller()
app.delegate = delegate
app.run()
