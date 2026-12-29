enum PanelSpec: Int, CaseIterable {
    case sdr500 = 500, sdr600 = 600

    static func match(sdr: Double, edr: Double) -> Self? {
        guard abs(edr - 1600) < 1 else { return nil }
        return allCases.first { abs(sdr - Double($0.rawValue)) < 1 }
    }

    var maxGain: Double { 1000 / Double(rawValue) }

    func writeLimit(_ headroom: Double) -> Double {
        min(maxGain, max(1, headroom * 0.95))
    }
}
