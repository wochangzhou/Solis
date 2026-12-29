import Cocoa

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

// All blocking pipe operations run off the main actor.
actor TableClient {
    private let input = Pipe()
    private let output = Pipe()
    private let process = Process()

    func start(_ id: ID, spec: PanelSpec) -> Bool {
        process.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/SolisLUT")
        process.arguments = [String(id), String(spec.rawValue)]
        process.standardInput = input
        process.standardOutput = output
        do { try process.run() } catch { return false }
        return response() == 1
    }

    private func response() -> UInt8? {
        try? output.fileHandleForReading.read(upToCount: 1)?.first
    }

    func send(_ line: String) -> UInt8? {
        do { try input.fileHandleForWriting.write(contentsOf: Data((line + "\n").utf8)) } catch { return nil }
        return response()
    }
}

@MainActor final class Engine {
    private var client: TableClient?
    var hasSession: Bool { client != nil }
    private(set) var spec: PanelSpec?
    var id: ID = 0
    var window: NSWindow?
    var gain = 1.0
    var conflict = false

    func begin(_ spec: PanelSpec) async -> Bool {
        guard client == nil, let (_, i) = panel() else { return false }
        let worker = TableClient()
        guard await worker.start(i, spec: spec) else { return false }
        client = worker
        self.spec = spec
        id = i
        conflict = false
        guard !Task.isCancelled, let (screen, current) = panel(), current == i,
            let trigger = Trigger.makeTrigger(on: screen, builtIn: true, value: 2.0)
        else {
            _ = await stop()
            return false
        }
        window = trigger
        return true
    }
    func set(_ requested: Double) async -> Bool {
        guard let client, let spec, let (screen, i) = panel(), i == id else { return false }
        let h = screen.maximumExtendedDynamicRangeColorComponentValue
        guard h.isFinite, h >= 1 else { return false }
        let g = max(1, min(spec.writeLimit(h), requested))
        let status = await client.send("\(g) \(h)")
        conflict = status == 2
        guard status == 1 else { return false }
        gain = g
        return true
    }
    @discardableResult func stop() async -> Bool {
        window?.orderOut(nil)
        window = nil
        guard let client else { return true }
        let status = await client.send("stop")
        if status == 0 { return false }
        // A lost helper cannot certify ownership. Do not start a second writer.
        conflict = status != 1
        self.client = nil
        spec = nil
        gain = 1
        return !conflict
    }
}
