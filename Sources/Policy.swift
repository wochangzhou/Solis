import Cocoa

struct Policy {
    var since: Double?
    var active = false
    mutating func fraction(_ lux: Double, _ now: Double, hasSession: Bool = false) -> Double {
        // Keep an established session warm without adding gain in the deadband.
        if active && hasSession && lux > 4500 && lux <= 5000 { return 0 }
        guard lux.isFinite, lux > 5000, lux < 200000 else {
            self = Policy()
            return 0
        }
        if since == nil { since = now }
        active = now - since! >= 1
        return active ? min((lux - 5000) / 3000, 1) : 0
    }
    static func ramp(_ g: Double, _ goal: Double, _ dt: Double, continuing: Bool = false) -> Double {
        // Do not charge the preceding idle interval to a new ramp.
        let factor = pow(2, min(max(0, dt), continuing ? 0.5 : 0.12) / 4)
        return min(g * factor, max(g / factor, goal))
    }
}
func eligiblePanel() -> PanelSpec? {
    let p = ProcessInfo.processInfo
    guard !p.isLowPowerModeEnabled && p.thermalState.rawValue < 2 && reading("DisplayBrightnessAuto") == 1
        && reading("DisplayBrightnessCap") >= 1000 else { return nil }
    return PanelSpec.match(sdr: reading("DisplayNitsMaxSDR"), edr: reading("DisplayNitsMaxEDR"))
}
func brightnessLimit() -> Double {
    let n = reading("DisplayNitsKey")
    return n.isFinite && n > 0 ? max(1, 1000 / n) : 1
}

actor Sensors {
    static let shared = Sensors()
    func sample(active: Bool) -> (
        lux: Double, base: Double, spec: PanelSpec?, hasBrightness: Bool, limit: Double
    ) {
        let lux = reading("AggregatedLux")
        let check = active || (lux > 5000 && lux < 200000)
        let base = check ? reading("NitsPhysical") : Double.nan
        return (
            lux, base, check ? eligiblePanel() : nil, check && reading("DisplayServicesBrightness").isFinite,
            check ? brightnessLimit() : 1
        )
    }
}
