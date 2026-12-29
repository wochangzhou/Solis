import Foundation

// Fit to the A-mode matches. Above 400 nits this is an extrapolation.
func calibratedWhite(_ target: Double) -> Double {
    min(target, 0.692 * target + 73.2)
}

func calibratedGain(base: Double) -> Double {
    let target = min(1000, base * 5 / 3)
    return max(1, calibratedWhite(target) / base)
}

// Keep the SDR gain below the knee, then map highlights linearly to (1, 1).
struct Shoulder: Equatable {
    let k, knee, slope: Double

    init?(headroom: Double, gain: Double, gamma: Double) {
        guard headroom.isFinite, headroom >= 1, gain > 1 else { return nil }
        k = pow(gain, 1 / gamma)
        let x = 1 / headroom
        let white = x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
        knee = min(white, 0.99 / k)
        slope = (1 - k * knee) / (1 - knee)
    }

    func factor(_ x: Double) -> Double {
        x <= knee ? k : (1 - slope * (1 - x)) / x
    }
}
