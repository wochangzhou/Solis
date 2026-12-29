import Foundation

struct Tuning: Codable, Equatable {
    var trigger = 2.0
    var gamma = 2.2
    var safety = 0.95
    var grace = 2.0
    // Older cached settings omit this field and use the bundled XDR Boost value.
    var upstreamShare: Double?
    var share: Double { upstreamShare ?? Curve.headroomShare }
    var valid: Bool {
        (1.8...2.0).contains(trigger) && (2.1...2.3).contains(gamma) && (0.85...0.95).contains(safety)
            && (0...3).contains(grace) && (0.5...0.65).contains(share)
    }
    static var current: Tuning {
        guard let data = UserDefaults.standard.data(forKey: "xdrTuning1"),
            let t = try? JSONDecoder().decode(Self.self, from: data), t.valid
        else { return Self() }
        return t
    }
}

enum XDR {
    static let path = "extensions/xdr-boost/swift/Sources/XDRBoostHelper"
    static let files = ["Curve", "EDRView", "Booster"]
    static func parse(_ sources: [String: String], baseline: [String: String]) -> Tuning? {
        func code(_ s: String) -> [String] {
            s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("//") }
        }
        let rules: [(String, String, WritableKeyPath<Tuning, Double>?)] = [
            ("static let encodingGamma = ", "", \.gamma),
            ("static let headroomShare = ", "", nil),
            ("static let headroomSafety = ", "", \.safety),
            ("private static let dipGrace: TimeInterval = ", "", \.grace),
            ("if let v = EDRView(value: ", ") { w.contentView = v }", \.trigger),
        ]
        var t = Tuning()
        for name in files {
            guard let src = sources[name], let base = baseline[name] else { return nil }
            let lines = code(src)
            let old = code(base)
            guard lines.count == old.count else { return nil }
            for (a, b) in zip(old, lines) where a != b {
                guard let (prefix, suffix, key) = rules.first(where: { a.hasPrefix($0.0) }),
                    b.hasPrefix(prefix), b.hasSuffix(suffix)
                else { return nil }
                let token = b.dropFirst(prefix.count).dropLast(suffix.count)
                guard token.count <= 12, token.allSatisfy({ "0123456789.".contains($0) }),
                    let v = Double(token)
                else { return nil }
                if let key { t[keyPath: key] = v } else { t.upstreamShare = v }
            }
        }
        return t.valid ? t : nil
    }
}
