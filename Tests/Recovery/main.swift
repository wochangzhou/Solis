import Foundation

let ramp = (0..<1024).map { Float($0) / 1023 }
let original = LUT(r: ramp, g: ramp, b: ramp)
var current = original
var writes = 0
var failures = 0
var delayed = 0
let table = TableSession(
    original: original,
    read: {
        if failures > 0 {
            failures -= 1
            return nil
        }
        return current
    },
    write: { lut in
        writes += 1
        current = lut.sampled(1024)
        failures = delayed
        return true
    })
if CommandLine.arguments.contains("--pipe") {
    signal(SIGPIPE, SIG_IGN)
    let status = serve(table, spec: CommandLine.arguments.contains("--500") ? .sdr500 : .sdr600) { true }
    precondition(status == 0 && writes == (CommandLine.arguments.contains("--reject") ? 0 : 2) && current.matches(original))
    exit(0)
}
delayed = 2
precondition(table.set(1.4, headroom: 3))
precondition(table.restore() && current.matches(original))
let second = TableSession(original: original, read: table.read, write: table.write)
delayed = 3
precondition(!second.set(1.5, headroom: 3))
delayed = 0
precondition(second.restore() && !second.conflict && current.matches(original))
let third = TableSession(original: original, read: table.read, write: table.write)
precondition(third.set(1.45, headroom: 3))
current.g[200] += 0.02
let count = writes
precondition(third.restore() && third.conflict && count == writes)
print("Resampled LUT, delayed readback, pending recovery and external ownership OK")
