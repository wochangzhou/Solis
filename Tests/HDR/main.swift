import Foundation

for spec in PanelSpec.allCases {
    for n in 1...spec.rawValue {
        let b = Double(n)
        var a = Adaptive()
        var last = 1.0
        for step in 0...30 {
            let g = a.target(Double(step) / 30, spec: spec, headroom: 1600 / b, now: Double(step), cap: calibratedGain(base: b, spec: spec))
            precondition(g >= last && g <= spec.maxGain + 1e-12)
            last = g
        }
        precondition(abs(last - min(spec.maxGain, calibratedGain(base: b, spec: spec))) < 1e-9)
    }
}
for h in [1.01, 1.3, 1.6, 1.8, 2, 2.4, 8.0 / 3, 4, 8.102, 16, 512] {
    for g in [1.001, 1.125, 1.4, 5.0 / 3, 2] {
        let c = Shoulder(headroom: h, gain: g)!
        precondition(abs(pow(c.k, 2.2) - g) < 1e-10)
        precondition(abs(pow(c.k * c.knee, 2.2) - min(g / h, pow(0.99, 2.2))) < 1e-10)
        precondition(c.factor(1) == 1 && c.factor(c.knee) == c.k)
        var last = -1.0
        for i in 0...1023 {
            let x = Double(i) / 1023
            let y = x * c.factor(x)
            let t = max(0, (x - c.knee) / (1 - c.knee))
            let a = c.slope / c.k
            let white = c.k * c.knee
            let expected = x <= c.knee ? c.k * x : white + (1 - white) * t / (a + (1 - a) * t)
            precondition(y > last && abs(y - expected) < 1e-10)
            last = y
        }
    }
}
print("1100 ramps and 55 smooth highlight curves OK")
