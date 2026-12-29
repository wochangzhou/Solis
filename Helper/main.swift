import CoreGraphics
import Foundation

// Only this child writes the table. EOF also covers abrupt parent termination.
signal(SIGPIPE, SIG_IGN)
guard let arg = CommandLine.arguments.dropFirst().first, let id = ID(arg),
    CGDisplayIsBuiltin(id) != 0, CGDisplayIsInMirrorSet(id) == 0,
    let base = LUT.read(id), base.peak > 0.1, base.peak <= 1.003
else { exit(1) }
let table = TableSession(original: base, read: { LUT.read(id) }, write: { $0.write(id) })
exit(serve(table) { CGDisplayIsBuiltin(id) != 0 && CGDisplayIsInMirrorSet(id) == 0 })
