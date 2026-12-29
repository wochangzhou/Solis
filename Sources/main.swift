import Cocoa
import ServiceManagement

signal(SIGPIPE, SIG_IGN)
let app = NSApplication.shared
@MainActor final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    lazy var metrics = NSTextField(labelWithString: "")
    lazy var status = NSTextField(labelWithString: "")
    lazy var toggle = NSButton(checkboxWithTitle: "自动增亮", target: nil, action: nil)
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
    var cycle: Task<Void, Never>?
    var quitting = false
    var whiteBase = Double.nan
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
                MainActor.assumeIsolated { self?.pause(off.rawValue, true) }
            }
            ws.addObserver(forName: on, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pause(off.rawValue, false) }
            }
        }
        for (n, v) in [("com.apple.screenIsLocked", true), ("com.apple.screenIsUnlocked", false)] {
            DistributedNotificationCenter.default().addObserver(forName: .init(n), object: nil, queue: .main)
            { [weak self] _ in MainActor.assumeIsolated { self?.pause("lock", v) } }
        }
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
                contentRect: NSRect(x: 0, y: 0, width: 400, height: 232),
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
            put(icon, 145, 58, 18, 58)
            let title = NSTextField(labelWithString: "内屏户外增亮")
            title.font = .systemFont(ofSize: 17, weight: .semibold)
            put(title, 186, 23, 86, 295)
            status.font = .systemFont(ofSize: 13, weight: .medium)
            put(status, 163, 20, 86, 295)
            metrics.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
            metrics.textColor = .secondaryLabelColor
            metrics.toolTip = "环境照度与估算 SDR 白亮度。亮度由系统背光读数乘以 Solis 增益得到。"
            put(metrics, 140, 20, 86, 295)
            toggle.target = self
            toggle.action = #selector(change)
            put(toggle, 98, 24)
            let hint = NSTextField(labelWithString: "关闭窗口后继续在后台运行。双击 Solis 可再次打开。")
            hint.font = .systemFont(ofSize: 12)
            hint.textColor = .secondaryLabelColor
            put(hint, 72, 19)
            let login = NSButton(title: "登录项设置…", target: self, action: #selector(loginSettings))
            put(login, 18, 32, 18, 125)
            let quitButton = NSButton(title: "退出 Solis", target: self, action: #selector(quit))
            put(quitButton, 18, 32, 270, 110)
            win.delegate = self
            win.center()
            settings = win
        }
        refreshStatus()
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
    func windowDidDeminiaturize(_ notification: Notification) { refreshStatus() }
    func refreshStatus() {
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
        let white = whiteBase * engine.gain
        metrics.stringValue = String(format: "照度 %.0f lux", lux)
        if white.isFinite, white > 0, !blocked, !engine.conflict {
            metrics.stringValue += String(format: "   ·   估算 %.0f nits", white)
        }
    }
    @objc func loginSettings() { SMAppService.openSystemSettingsLoginItems() }
    var showingSettings: Bool { settings?.isVisible == true && settings?.isMiniaturized == false }
    func pause(_ key: String, _ flag: Bool) {
        if flag {
            pauses.insert(key)
        } else {
            pauses.remove(key)
        }
        checkPause()
        tick()
    }
    // A sparse fallback exists only while enabled and paused, including when
    // every resume notification is lost. No light sensor reads while paused.
    func checkPause() {
        wakeCheck?.invalidate()
        if enabled && !pauses.isEmpty { verifyWake() }
    }
    func verifyWake(delay: Double = 2) {
        wakeCheck?.invalidate()
        wakeCheck = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkSession() }
        }
    }
    func checkSession() {
        guard enabled, !pauses.isEmpty else { return }
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        let awake = Solis.panel().map { CGDisplayIsAsleep($0.1) == 0 } ?? false
        if Wake.ready(session, awake: awake) {
            self.pauses.removeAll()
            self.tick()
        } else if self.enabled {
            self.verifyWake(delay: 30)
        }
    }
    func schedule(_ delay: Double) {
        timer?.invalidate()
        let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
    }
    func releaseBoost() async {
        idleSince = nil
        adaptive = Adaptive()
        policy = Policy()
        if !(await engine.stop()) {
            if engine.conflict { blocked = true }
            message = engine.conflict ? "显示配置已改变，已让出控制" : "恢复待确认，正在重试"
            if engine.hasSession { schedule(1) }
        }
    }
    @objc func change() {
        enabled.toggle()
        checkPause()
        blocked = false
        UserDefaults.standard.set(enabled, forKey: "enabled")
        tick()
    }

    @objc func quit() { NSApp.terminate(nil) }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        quitting = true
        tick()
        return .terminateLater
    }

    // Only one cycle can hold the display. Coalesce UI and power events during I/O.
    func tick() {
        timer?.invalidate()
        if let cycle {
            cycle.cancel()
            return
        }
        cycle = Task { @MainActor in
            if !Task.isCancelled && !quitting { await sample() }
            let again = Task.isCancelled
            if quitting {
                timer?.invalidate()
                for _ in 0..<3 {
                    await engine.stop()
                    if !engine.hasSession { break }
                    try? await Task.sleep(nanoseconds: 50_000_000)
                }
                if engine.hasSession {
                    blocked = true
                    message = "恢复未确认，已取消退出，正在重试"
                    schedule(1)
                }
                quitting = false
                cycle = nil
                if showingSettings { refreshStatus() }
                NSApp.reply(toApplicationShouldTerminate: !engine.hasSession)
                return
            }
            cycle = nil
            if again { tick() } else if showingSettings { refreshStatus() }
        }
    }

    func sample() async {
        guard enabled, pauses.isEmpty else {
            message = "已暂停"
            await releaseBoost()
            return
        }
        if engine.hasSession && engine.window == nil {
            await releaseBoost()
            if !engine.hasSession { schedule(2) }
            return
        }
        let now = ProcessInfo.processInfo.systemUptime
        let dt = now - previous
        previous = now
        let visible = showingSettings
        let sample = await Sensors.shared.sample(visible: visible, active: engine.hasSession)
        guard !Task.isCancelled else { return }
        lux = sample.lux
        whiteBase = sample.base
        guard lux.isFinite, lux >= 0, lux < 200000 else {
            message = "等待环境光读数"
            schedule(3)
            await releaseBoost()
            return
        }
        if lux <= 5000 { blocked = false }
        message = nil
        if blocked {
            message = "已让出控制 · 等待光线回落"
            schedule(2)
            return
        }
        if dt > 5 { policy = Policy() }
        let goal = policy.target(lux, now)
        if goal == 1 && !engine.hasSession {
            schedule(lux > 5000 ? 0.5 : 2)
            return
        }
        guard sample.allowed else {
            message = "系统限制 · 原生显示"
            schedule(2)
            await releaseBoost()
            return
        }
        guard sample.hasBrightness else {
            message = "等待系统亮度读数"
            schedule(2)
            await releaseBoost()
            return
        }
        guard let idPrefix = Bundle.main.bundleIdentifier else {
            await releaseBoost()
            return
        }
        if NSWorkspace.shared.runningApplications.contains(where: {
            guard let id = $0.bundleIdentifier else { return false }
            return id != idPrefix && id.hasPrefix(idPrefix)
        }) {
            message = "测试版运行中，已暂停"
            schedule(3)
            await releaseBoost()
            return
        }
        let base = sample.base
        guard base.isFinite, base > 0 else {
            message = "等待基础亮度"
            schedule(3)
            await releaseBoost()
            return
        }
        if !engine.hasSession {
            guard await engine.begin() else {
                message = "等待内屏、色彩表或 EDR 就绪"
                schedule(2)
                return
            }
            schedule(0.25)
            return
        }
        guard let (screen, id) = Solis.panel(), id == engine.id else {
            await releaseBoost()
            schedule(2)
            return
        }
        let headroom = screen.maximumExtendedDynamicRangeColorComponentValue
        let target = min(sample.limit, adaptive.target(goal, headroom: headroom, now: now))
        let next = Policy.ramp(engine.gain, target, dt)
        if next <= 1 && goal <= 1 {
            schedule(2)
            await releaseBoost()
            return
        }
        let old = engine.gain
        guard await engine.set(next) else {
            if engine.conflict { blocked = true }
            message = "显示状态变化，正在重试"
            schedule(2)
            await releaseBoost()
            return
        }
        if engine.gain <= 1 {
            if idleSince == nil { idleSince = now }
            if let since = idleSince, now - since >= 6 {
                message = "暂无增亮余量"
                schedule(30)
                await releaseBoost()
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
let delegate = MainActor.assumeIsolated { Controller() }
app.delegate = delegate
app.run()
