import Cocoa

typealias ID = CGDirectDisplayID
func panel() -> (NSScreen, ID)? {
    for s in NSScreen.screens {
        if let n = s.deviceDescription[.init("NSScreenNumber")] as? NSNumber,
            CGDisplayIsBuiltin(n.uint32Value) != 0, CGDisplayIsInMirrorSet(n.uint32Value) == 0,
            s.maximumPotentialExtendedDynamicRangeColorComponentValue > 1
        {
            return (s, n.uint32Value)
        }
    }
    return nil
}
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
final class Engine {
    var base: LUT?
    private var last: LUT?
    private var pending: LUT?  // Submitted but not yet verified by readback.
    var id: ID = 0
    var window: NSWindow?
    var applied: Shoulder?
    var gain = 1.0
    private(set) var tuning = Tuning()
    var conflict = false
    func begin() -> Bool {
        guard base == nil, let (screen, i) = panel(), let lut = LUT.read(i), lut.peak > 0.1, lut.peak <= 1.003
        else { return false }
        let config = Tuning.current
        guard let trigger = Trigger.makeTrigger(on: screen, builtIn: true, value: config.trigger) else {
            return false
        }
        pending = nil
        applied = nil
        id = i
        base = lut
        conflict = false
        tuning = config
        window = trigger
        return true
    }
    func set(_ requested: Double) -> Bool {
        guard let (screen, i) = panel(), i == id, let lut = base, let current = LUT.read(i) else {
            return false
        }
        guard current.diff(last ?? lut).max()! < 0.0001 else {
            conflict = true
            return false
        }
        let h = screen.maximumExtendedDynamicRangeColorComponentValue
        guard h.isFinite, h >= 1 else { return false }
        let cap = tuning.safety * h
        let g = max(1, min(cap, requested, 5.0 / 3))
        let curve = Shoulder(headroom: h, gain: g, gamma: tuning.gamma)
        if abs(g - gain) < 0.0001 && applied == curve { return true }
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
        guard table.write(i) else { return false }
        pending = table
        guard let back = LUT.read(i), back.diff(output).max()! < 0.003 else { return false }
        last = back
        pending = nil
        applied = curve
        gain = g
        return true
    }
    @discardableResult func stop() -> Bool {
        window?.orderOut(nil)
        window = nil
        guard let original = base else { return true }
        if let written = pending ?? last {
            guard let actual = LUT.read(id) else { return false }
            if actual.diff(original).max()! > 0 {
                let expected = pending?.sampled(actual.r.count) ?? written
                guard actual.diff(expected).max()! < 0.0001 else {
                    conflict = true
                    pending = nil
                    last = nil
                    base = nil
                    gain = 1
                    return false
                }
                guard original.write(id), let restored = LUT.read(id), restored.diff(original).max()! < 0.0001
                else { return false }
            }
        }
        pending = nil
        base = nil
        last = nil
        gain = 1
        return !conflict
    }
}
