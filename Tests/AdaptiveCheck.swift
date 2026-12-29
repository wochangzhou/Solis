import Foundation

@main struct Check {
    static func main() {
        var a = Adaptive()
        func check(_ h: Double, _ t: Double, _ g: Double, _ expected: Double) {
            let got = a.target(g, spec: .sdr600, headroom: h, now: t)
            precondition(abs(got - expected) < 1e-8)
        }
        let full = 5.0 / 3
        check(1.2, 0, 1, 1)
        check(1600.0 / 600, 1, 1, full)
        check(1600.0 / 600, 2, 0.5, 4.0 / 3)
        check(2, 3, 1, full)
        check(2, 5, 1, 1.25)
        check(4, 6, 1, full)
        check(1, 7, 0, 1)
        check(1, 9, 1, 1)
        for (spec, base, expected) in [(PanelSpec.sdr600, 600.0, 765.2), (.sdr500, 500.0, 649.8666666667), (.sdr600, 100.0, 500.0 / 3)] {
            var profile = Adaptive()
            for fraction in [0.0, 0.5, 1.0] {
                let gain = profile.target(fraction, spec: spec, headroom: 1600 / base,
                    now: fraction, fullGain: calibratedGain(base: base))
                let target = profile.targetNits(fraction, base: base, brightnessLimit: 1000 / base)
                precondition(abs(target - base * (1 + fraction * (spec.maxGain - 1))) < 1e-8)
                precondition(profile.targetNits(fraction, base: base, brightnessLimit: 1) == base)
                precondition(abs(base * gain - (base + fraction * (expected - base))) < 1e-8)
            }
        }
        print("Adaptive and E+ OK")
    }
}
