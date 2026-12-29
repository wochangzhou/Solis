import Foundation

struct Adaptive {
    private var limit = 1.0
    private var dip: Double?
    mutating func target(
        _ goal: Double, headroom: Double, now: Double, tuning: Tuning = Tuning(), fullGain: Double = 5.0 / 3
    ) -> Double {
        let raw = Curve.maxGain(
            strategy: "adaptive", profile: Curve.profile(name: "", builtIn: true),
            builtIn: true, headroom: headroom.isFinite ? headroom * (tuning.share / Curve.headroomShare) : 1,
            externalMax: 1)
        let ceiling = min(raw, 5.0 / 3)
        if ceiling >= limit {
            limit = ceiling
            dip = nil
        } else {
            if dip == nil { dip = now }
            if now - (dip ?? now) >= tuning.grace {
                limit = ceiling
                dip = nil
            }
        }
        let position = min(1, max(0, (goal - 1) * 1.5))
        return 1 + position * (min(limit, fullGain) - 1)
    }
}
