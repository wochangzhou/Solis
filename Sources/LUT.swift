import CoreGraphics
import Foundation

typealias ID = CGDirectDisplayID
struct LUT {
    var r, g, b: [Float]
    static func read(_ id: ID) -> LUT? {
        let n = CGDisplayGammaTableCapacity(id)
        guard n > 1, n <= 65536 else { return nil }
        var r = [Float](repeating: 0, count: Int(n))
        var g = r
        var b = r
        var count: UInt32 = 0
        guard CGGetDisplayTransferByTable(id, n, &r, &g, &b, &count) == .success, count > 1, count <= n else {
            return nil
        }
        let k = Int(count)
        let result = LUT(r: Array(r.prefix(k)), g: Array(g.prefix(k)), b: Array(b.prefix(k)))
        return result.channels.allSatisfy { $0.allSatisfy { $0.isFinite } } ? result : nil
    }
    var channels: [[Float]] { [r, g, b] }
    var peak: Float { channels.compactMap { $0.max() }.max() ?? 0 }
    func diff(_ other: LUT) -> [Float] {
        zip(channels, other.channels).map { a, b in
            a.count == b.count ? zip(a, b).reduce(Float.zero) { max($0, abs($1.0 - $1.1)) } : .infinity
        }
    }
    func sampled(_ count: Int) -> LUT {
        if count == r.count { return self }
        func row(_ values: [Float]) -> [Float] {
            (0..<count).map { i in
                let x = Float(i) * Float(values.count - 1) / Float(count - 1)
                let j = min(Int(x), values.count - 2)
                return values[j] + (values[j + 1] - values[j]) * (x - Float(j))
            }
        }
        return LUT(r: row(r), g: row(g), b: row(b))
    }
    func write(_ id: ID) -> Bool {
        var a = r
        var c = g
        var d = b
        return CGSetDisplayTransferByTable(id, UInt32(a.count), &a, &c, &d) == .success
    }
}

extension LUT {
    // CoreGraphics may return the submitted table at hardware resolution.
    func matches(_ expected: LUT) -> Bool {
        diff(expected.sampled(r.count)).max()! < 0.0001
    }
}

final class TableSession {
    let original: LUT
    let read: () -> LUT?
    let write: (LUT) -> Bool
    private var last: LUT?
    private var pending: LUT?
    private var applied: Shoulder?
    private(set) var conflict = false

    init(original: LUT, read: @escaping () -> LUT?, write: @escaping (LUT) -> Bool) {
        self.original = original
        self.read = read
        self.write = write
    }

    // A single missing or stale frame does not establish a change of ownership.
    // Only classify a persistent mismatch when the last read actually succeeded.
    private func verified(_ candidates: [LUT], checkOwner: Bool = false) -> LUT? {
        for attempt in 0..<3 {
            if attempt > 0 { Thread.sleep(forTimeInterval: 0.03) }
            guard let current = read() else { continue }
            if candidates.contains(where: { current.matches($0) }) { return current }
            if checkOwner && attempt == 2 { conflict = true }
        }
        return nil
    }

    func set(_ g: Double, headroom h: Double) -> Bool {
        guard pending == nil, !conflict,
              verified([last ?? original], checkOwner: true) != nil else { return false }
        let lut = original
        let curve = Shoulder(headroom: h, gain: g)
        if applied == curve { return true }
        let output: LUT
        if let curve {
            let factors = lut.r.indices.map { Float(curve.factor(Double($0) / Double(lut.r.count - 1))) }
            func scale(_ row: [Float]) -> [Float] { zip(row, factors).map { $0 * $1 } }
            output = LUT(r: scale(lut.r), g: scale(lut.g), b: scale(lut.b))
            for row in output.channels {
                guard zip(row, row.dropFirst()).allSatisfy({ $0 <= $1 + 0.000001 }) else { return false }
            }
        } else {
            output = lut
        }
        // Only boosted writes need the 256-point workaround on 26C91.
        let table = g > 1 && output.r.count > 256 ? output.sampled(256) : output
        guard write(table) else { return false }
        pending = table
        guard let back = verified([table]) else { return false }
        last = back
        pending = nil
        applied = curve
        return true
    }

    func restore() -> Bool {
        guard !conflict, pending != nil || last != nil else { return true }
        let candidates = [original, pending, last].compactMap { $0 }
        guard let actual = verified(candidates, checkOwner: true) else { return conflict }
        if actual.matches(original) { return true }
        return write(original) && verified([original]) != nil
    }
}
