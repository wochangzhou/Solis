import Cocoa

struct Policy {
    var since: Double?
    var active = false
    mutating func target(_ lux: Double, _ now: Double) -> Double {
        guard lux.isFinite, lux > 5000, lux < 200000 else {
            self = Policy()
            return 1
        }
        if since == nil { since = now }
        active = now - since! >= 1
        return active ? 1 + min((lux - 5000) / 3000, 1) * 2 / 3 : 1
    }
    static func ramp(_ g: Double, _ goal: Double, _ dt: Double) -> Double {
        let factor = pow(2, min(max(0, dt), 0.5) / 4)
        return min(g * factor, max(g / factor, goal))
    }
}
func safe() -> Bool {
    let p = ProcessInfo.processInfo
    return !p.isLowPowerModeEnabled && p.thermalState.rawValue < 2 && reading("DisplayBrightnessAuto") == 1
        && reading("DisplayBrightnessCap") >= 1000 && abs(reading("DisplayNitsMaxSDR") - 600) < 1
        && abs(reading("DisplayNitsMaxEDR") - 1600) < 1
}
func brightnessLimit() -> Double {
    let n = reading("DisplayNitsKey")
    return n.isFinite && n > 0 ? max(1, 1000 / n) : 1
}

actor Sensors {
    static let shared = Sensors()
    func sample(visible: Bool, active: Bool) -> (
        lux: Double, base: Double, allowed: Bool, hasBrightness: Bool, limit: Double
    ) {
        let lux = reading("AggregatedLux")
        let check = active || (lux > 5000 && lux < 200000)
        let base = visible || check ? reading("NitsPhysical") : Double.nan
        return (
            lux, base, check && safe(), check && reading("DisplayServicesBrightness").isFinite,
            check ? brightnessLimit() : 1
        )
    }
}
