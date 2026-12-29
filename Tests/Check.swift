import Cocoa

func testPolicy() {
    var p = Policy()
    precondition(
        p.target(5000, 0) == 1 && p.target(9000, 1) == 1 && p.target(9000, 1.9) == 1
            && p.target(100, 1.95) == 1)
    precondition(p.target(6500, 5) == 1 && abs(p.target(6500, 6) - 4.0 / 3) < 0.001)
    precondition(abs(p.target(8000, 10) - 5.0 / 3) < 0.001 && p.target(5000, 12) == 1)
    print("policy OK")
}

func testWake() {
    var session: [String: Any] = ["kCGSSessionOnConsoleKey": true, "kCGSessionLoginDoneKey": true]
    precondition(!Wake.ready(nil, awake: true))
    precondition(!Wake.ready(session, awake: false))
    precondition(Wake.ready(session, awake: true))
    session["CGSSessionScreenIsLocked"] = true
    precondition(!Wake.ready(session, awake: true))
    session["CGSSessionScreenIsLocked"] = false
    precondition(Wake.ready(session, awake: true))
    session["kCGSSessionOnConsoleKey"] = false
    precondition(!Wake.ready(session, awake: true))
    print("wake guards OK")
}
