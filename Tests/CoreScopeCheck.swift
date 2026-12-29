import Foundation

@main struct Check {
    static func main() throws {
        var base = [String: String]()
        for file in XDR.files {
            base[file] = try String(contentsOfFile: "Upstream/" + file + ".swift", encoding: .utf8)
        }
        precondition(XDR.parse(base, baseline: base) == Tuning())
        let legacy = try JSONDecoder().decode(
            Tuning.self, from: Data(#"{"trigger":2,"gamma":2.2,"safety":0.95,"grace":2}"#.utf8))
        precondition(legacy == Tuning() && legacy.share == 0.6)
        var test = base
        test["Curve"] = base["Curve"]!.replacingOccurrences(of: "= 0.6", with: "= 0.55").replacingOccurrences(
            of: "= 0.95", with: "= 0.92"
        ).replacingOccurrences(of: "= 2.2", with: "= 2.25")
        test["Booster"] = base["Booster"]!.replacingOccurrences(
            of: "dipGrace: TimeInterval = 2", with: "dipGrace: TimeInterval = 1"
        ).replacingOccurrences(of: "EDRView(value: 2.0)", with: "EDRView(value: 1.9)")
        let t = XDR.parse(test, baseline: base)!
        precondition(t == Tuning(trigger: 1.9, gamma: 2.25, safety: 0.92, grace: 1, upstreamShare: 0.55))
        var a = Adaptive()
        precondition(abs(a.target(5 / 3, headroom: 2, now: 0, tuning: t) - 1.1) < 0.001)
        test["EDRView"]! += "\nfunc changed() {}"
        precondition(XDR.parse(test, baseline: base) == nil)
        test["EDRView"] = base["EDRView"]
        test["Curve"] = base["Curve"]!.replacingOccurrences(of: "= 0.6", with: "= 0.99")
        precondition(XDR.parse(test, baseline: base) == nil)
        test.removeValue(forKey: "Curve")
        precondition(XDR.parse(test, baseline: base) == nil)
        print("XDR OK")
    }
}
