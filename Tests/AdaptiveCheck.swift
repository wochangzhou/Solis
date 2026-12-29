import Foundation

@main struct Check {
    static func main() {
        var a = Adaptive()
        func check(_ h: Double, _ t: Double, _ g: Double, _ expected: Double) {
            let got = a.target(g, headroom: h, now: t)
            precondition(abs(got - expected) < 1e-8)
        }
        let full = 5.0 / 3
        check(1.2, 0, full, 1)
        check(1600.0 / 600, 1, full, full)
        check(1600.0 / 600, 2, 4.0 / 3, 4.0 / 3)
        check(2, 3, full, full)
        check(2, 5, full, 1.25)
        check(4, 6, full, full)
        check(1, 7, 1, 1)
        check(1, 9, full, 1)
        print("Adaptive OK")
    }
}
