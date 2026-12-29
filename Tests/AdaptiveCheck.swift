import Foundation

@main struct Check {
    static func main() {
        var a = Adaptive()
        func check(_ h: Double, _ t: Double, _ g: Double, _ expected: Double) {
            let got = a.target(g, spec: .sdr600, headroom: h, now: t, cap: full)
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
        for (spec, base, fullWhite) in [
            (PanelSpec.sdr600, 600.0, 765.2), (.sdr500, 500.0, 649.8666666667),
            (.sdr600, 400.0, 534.5333333333), (.sdr500, 400.0, 534.5333333333)
        ] {
            var profile = Adaptive()
            for fraction in [0.0, 0.25, 0.5, 0.75, 1.0] {
                let gain = profile.target(fraction, spec: spec, headroom: 1600 / base, now: fraction, cap: calibratedGain(base: base))
                let shown = profile.targetNits(fraction, base: base, brightnessLimit: 1000 / base)
                precondition(abs(shown - min(1000, base * (1 + fraction * (spec.maxGain - 1)))) < 1e-8)
                precondition(profile.targetNits(fraction, base: base, brightnessLimit: 1) == base)
                let expected = base + fraction * (fullWhite - base)
                precondition(abs(base * gain - expected) < 1e-8)
            }
        }
        print("Adaptive gain and panel limits OK")
    }
}
