import Foundation

// Commands are gain/headroom pairs or "stop". Replies: retry (0), OK (1), external owner (2).
func serve(_ table: TableSession, spec: PanelSpec, available: () -> Bool) -> Int32 {
    func reply(_ result: UInt8) {
        var value = result
        _ = Darwin.write(STDOUT_FILENO, &value, 1)
    }

    reply(1)
    while let line = readLine() {
        if line == "stop" {
            if table.restore() {
                reply(table.conflict ? 2 : 1)
                return 0
            }
            reply(0)
            continue
        }
        let parts = line.split(separator: " ")
        guard parts.count == 2, let gain = Double(parts[0]), let h = Double(parts[1]),
            h.isFinite, h >= 1, gain >= 1, gain <= spec.writeLimit(h),
            available()
        else { break }
        let ok = autoreleasepool { table.set(gain, headroom: h) }
        reply(ok ? 1 : (table.conflict ? 2 : 0))
    }
    for _ in 0..<5 {
        if table.restore() { return 0 }
        Thread.sleep(forTimeInterval: 0.2)
    }
    return 1
}
