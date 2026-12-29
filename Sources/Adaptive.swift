import Foundation

func calibratedGain(base: Double) -> Double {
    let target = min(1000, base * 5 / 3)
    return max(1, min(target, 0.692 * target + 73.2) / base)
}

struct Adaptive {
    private var limit = 1.0
    private var dip: Double?

    // Read the same stabilized ceiling after target(), without E+ calibration or ramping.
    func targetNits(_ fraction: Double, base: Double, brightnessLimit: Double) -> Double {
        min(1000, base * min(brightnessLimit, 1 + fraction * (limit - 1)))
    }

    mutating func target(
        _ fraction: Double, spec: PanelSpec, headroom: Double, now: Double, fullGain: Double = .infinity
    ) -> Double {
        // Solis reserves the nominal 1000/1600 SDR share.
        let ceiling = headroom.isFinite ? min(spec.maxGain, max(1, headroom * 0.625)) : 1
        if ceiling >= limit {
            limit = ceiling
            dip = nil
        } else {
            if dip == nil { dip = now }
            if now - (dip ?? now) >= 2 {
                limit = ceiling
                dip = nil
            }
        }
        return 1 + fraction * (min(limit, fullGain) - 1)
    }
}
