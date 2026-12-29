import Foundation

for (t, y) in [(200.0, 200.0), (250, 246.2), (300, 280.8), (400, 350), (600, 488.4), (1000, 765.2)] {
    precondition(abs(calibratedWhite(t) - y) < 1e-8)
}
for n in 1...600 {
    let b = Double(n)
    let maximum = calibratedGain(base: b)
    precondition(maximum == max(1, calibratedWhite(min(1000, b * 5 / 3)) / b))
    var a = Adaptive()
    var last = 1.0
    for step in 0...30 {
        let g = a.target(1 + Double(step) / 45, headroom: 1600 / b, now: Double(step), fullGain: maximum)
        precondition(g >= last && g <= 5.0 / 3 + 1e-12)
        last = g
    }
    precondition(abs(last - maximum) < 1e-9)
}
for h in [1.01, 1.3, 1.6, 1.8, 2, 2.4, 8.0 / 3, 4, 8.102, 16, 512] {
    for g in [1.001, 1.125, 1.4, 5.0 / 3] {
        for gamma in [2.1, 2.2, 2.3] {
            let c = Shoulder(headroom: h, gain: g, gamma: gamma)!
            precondition(c.factor(1) == 1 && c.factor(c.knee) == c.k)
            var last = -1.0
            for i in 0...1023 {
                let x = Double(i) / 1023
                let y = x * c.factor(x)
                let t = max(0, (x - c.knee) / (1 - c.knee))
                precondition(y > last && abs(y - (c.k * x - (c.k - 1) * t)) < 1e-10)
                last = y
            }
        }
    }
}
print("Calibration, 600 ramps and 132 A curves OK")
