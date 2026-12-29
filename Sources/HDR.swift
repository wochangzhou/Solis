import Foundation

// Keep the SDR gain below the knee, then map highlights linearly to (1, 1).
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
        x <= knee ? k : (1 - slope * (1 - x)) / x
    }
}
