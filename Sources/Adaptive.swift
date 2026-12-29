import Foundation

struct Adaptive {
    private var limit = 1.0
    private var dip: Double?
    mutating func target(
        _ goal: Double, headroom: Double, now: Double
    ) -> Double {
        // Solis reserves the nominal 1000/1600 SDR share.
        let ceiling = headroom.isFinite ? min(5.0 / 3, max(1, headroom * 0.625)) : 1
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
        let position = min(1, max(0, (goal - 1) * 1.5))
        return 1 + position * (limit - 1)
    }
}
