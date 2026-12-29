import Foundation

// Keep the SDR gain below the knee, then match its slope with a rational shoulder ending at (1, 1).
struct Shoulder: Equatable {
    let k, knee, slope: Double

    init?(headroom: Double, gain: Double) {
        guard headroom.isFinite, headroom >= 1, gain > 1 else { return nil }
        let exponent = 1.0 / 2.2
        k = pow(gain, exponent)
        let white = pow(1 / headroom, exponent)
        knee = min(white, 0.99 / k)
        slope = (1 - k * knee) / (1 - knee)
    }

    func factor(_ x: Double) -> Double {
        if x <= knee { return k }
        let t = (x - knee) / (1 - knee)
        let a = slope / k
        return (1 - slope * a * (1 - x) / (a + (1 - a) * t)) / x
    }
}
