import Foundation

enum Wake {
    static func ready(_ session: [String: Any]?, awake: Bool) -> Bool {
        guard awake, let session,
            session["kCGSSessionOnConsoleKey"] as? Bool == true,
            session["kCGSessionLoginDoneKey"] as? Bool == true
        else { return false }
        // WindowServer normally omits this key when the session is unlocked.
        return session["CGSSessionScreenIsLocked"] == nil
            || session["CGSSessionScreenIsLocked"] as? Bool == false
    }
}
