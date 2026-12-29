func calibratedGain(base: Double, spec: PanelSpec) -> Double {
    let target = min(1000, spec == .sdr500 ? base * 2 : base * 5 / 3)
    return max(1, min(target, 0.692 * target + 73.2) / base)
}

struct Adaptive {
    private var limit = 1.0
    private var dip: Double?

    // Display only. Reuse the stabilized ceiling from the current sample.
    func targetNits(_ fraction: Double, base: Double, brightnessLimit: Double) -> Double {
        min(1000, base * min(brightnessLimit, 1 + fraction * (limit - 1)))
    }

    mutating func target(
        _ fraction: Double, spec: PanelSpec, headroom: Double, now: Double, cap: Double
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
        return 1 + fraction * (min(limit, cap) - 1)
    }
}
