import Cocoa
enum Trigger {
    static func makeTrigger(on screen: NSScreen, builtIn: Bool, value: Double) -> NSWindow? {
        guard let view=EDRView(value:value) else {return nil}
        // Built-in: top-left, hidden by the rounded display corner. External (Pro Display XDR):
        // top-right, because its corners are square and the top-left pixel sits on the Apple menu.
        let x = builtIn ? screen.frame.minX : screen.frame.maxX - 1
        let frame = NSRect(x: x, y: screen.frame.maxY - 1, width: 1, height: 1)
        let w = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        w.collectionBehavior = [.stationary, .canJoinAllSpaces, .ignoresCycle, .fullScreenAuxiliary]
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.ignoresMouseEvents = true
        w.hidesOnDeactivate = false
        w.isReleasedWhenClosed = false
        w.animationBehavior = .none
        w.sharingType = .none
        w.contentView = view
        w.orderFrontRegardless()
        return w
    }
}
