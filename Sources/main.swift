import Cocoa
import ServiceManagement

signal(SIGPIPE, SIG_IGN)
let app = NSApplication.shared
@MainActor final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    lazy var metrics = NSTextField(labelWithString: "")
    lazy var status = NSTextField(labelWithString: "")
    lazy var toggle = NSButton(checkboxWithTitle: NSLocalizedString("toggle", comment: ""), target: nil, action: nil)
    var settings: NSWindow?
    var message: String?
    var lux = Double.nan
    var loginLaunch = false
    let engine = Engine()
    var enabled = false, blocked = false
    var policy = Policy()
    var adaptive = Adaptive()
    var targetNits: Double?
    var idleSince: Double?
    var ramping = false
    var timer: Timer?
    var cycle: Task<Void, Never>?
    var quitting = false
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
            win.title = NSLocalizedString("settings", comment: "")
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
            let title = NSTextField(labelWithString: NSLocalizedString("title", comment: ""))
            title.font = .systemFont(ofSize: 17, weight: .semibold)
            put(title, 186, 23, 86, 295)
            status.font = .systemFont(ofSize: 13, weight: .medium)
            put(status, 163, 20, 86, 295)
            metrics.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
            metrics.textColor = .secondaryLabelColor
            metrics.toolTip = NSLocalizedString("targetHint", comment: "")
            put(metrics, 140, 20, 86, 295)
            toggle.target = self
            toggle.action = #selector(change)
            put(toggle, 98, 24)
            let hint = NSTextField(labelWithString: NSLocalizedString("hint", comment: ""))
            hint.font = .systemFont(ofSize: 12)
            hint.textColor = .secondaryLabelColor
            put(hint, 72, 19)
            let login = NSButton(title: NSLocalizedString("login", comment: ""), target: self, action: #selector(loginSettings))
            put(login, 18, 32, 18, 125)
            let quitButton = NSButton(title: NSLocalizedString("quit", comment: ""), target: self, action: #selector(quit))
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
                ? String(format: NSLocalizedString("active", comment: ""), engine.gain)
                : engine.window == nil ? NSLocalizedString("idle", comment: "") : NSLocalizedString("waiting", comment: ""))
        guard enabled, pauses.isEmpty, lux >= 0, lux < 200000 else {
            metrics.stringValue = ""
            return
        }
        metrics.stringValue = String(format: NSLocalizedString("lux", comment: ""), lux)
        if active, let targetNits {
            metrics.stringValue += String(format: NSLocalizedString("targetNits", comment: ""), targetNits)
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
        ramping = false
        idleSince = nil
        targetNits = nil
        adaptive = Adaptive()
        policy = Policy()
        if !(await engine.stop()) {
            if engine.conflict { blocked = true }
            message = engine.conflict ? NSLocalizedString("conflict", comment: "") : NSLocalizedString("retry", comment: "")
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
                    message = NSLocalizedString("cancelQuit", comment: "")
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
            message = NSLocalizedString("paused", comment: "")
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
        let sample = await Sensors.shared.sample(active: engine.hasSession)
        guard !Task.isCancelled else { return }
        lux = sample.lux
        guard lux.isFinite, lux >= 0, lux < 200000 else {
            message = NSLocalizedString("waitLux", comment: "")
            schedule(3)
            await releaseBoost()
            return
        }
        if lux <= 5000 { blocked = false }
        message = nil
        if blocked {
            message = NSLocalizedString("blocked", comment: "")
            schedule(2)
            return
        }
        if dt > 5 { policy = Policy() }
        let fraction = policy.fraction(lux, now, hasSession: engine.hasSession)
        if fraction == 0 && !engine.hasSession {
            schedule(lux > 5000 ? 0.5 : 2)
            return
        }
        guard let spec = sample.spec else {
            message = NSLocalizedString("limited", comment: "")
            schedule(2)
            await releaseBoost()
            return
        }
        guard sample.hasBrightness else {
            message = NSLocalizedString("waitSystem", comment: "")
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
            message = NSLocalizedString("testBuild", comment: "")
            schedule(3)
            await releaseBoost()
            return
        }
        let base = sample.base
        guard base.isFinite, base > 0 else {
            message = NSLocalizedString("waitBase", comment: "")
            schedule(3)
            await releaseBoost()
            return
        }
        if !engine.hasSession {
            guard await engine.begin(spec) else {
                message = NSLocalizedString("waitDisplay", comment: "")
                schedule(2)
                return
            }
            schedule(0.25)
            return
        }
        guard let (screen, id) = Solis.panel(), id == engine.id, spec == engine.spec else {
            await releaseBoost()
            schedule(2)
            return
        }
        let headroom = screen.maximumExtendedDynamicRangeColorComponentValue
        let gain = adaptive.target(fraction, spec: spec, headroom: headroom, now: now,
            cap: calibratedGain(base: base, spec: spec))
        let target = min(sample.limit, gain)
        let next = Policy.ramp(engine.gain, target, dt, continuing: ramping)
        if next <= 1 && fraction == 0 && !policy.active {
            schedule(2)
            await releaseBoost()
            return
        }
        let old = engine.gain
        guard await engine.set(next) else {
            if engine.conflict { blocked = true }
            message = NSLocalizedString("changed", comment: "")
            schedule(2)
            await releaseBoost()
            return
        }
        targetNits = fraction > 0
            ? adaptive.targetNits(fraction, base: base, brightnessLimit: sample.limit) : nil
        if engine.gain <= 1 && fraction > 0 {
            if idleSince == nil { idleSince = now }
            if let since = idleSince, now - since >= 6 {
                message = NSLocalizedString("noHeadroom", comment: "")
                schedule(30)
                await releaseBoost()
                return
            }
        } else {
            idleSince = nil
        }
        ramping = abs(engine.gain - old) > 0.0001 && abs(engine.gain - target) > 0.0001
        schedule(ramping ? 0.12 : 0.6)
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
