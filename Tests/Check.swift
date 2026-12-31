import Cocoa

func testPolicy() {
    var p = Policy()
    precondition(
        p.fraction(5000, 0) == 0 && p.fraction(9000, 1) == 0 && p.fraction(9000, 1.9) == 0
            && p.fraction(100, 1.95) == 0)
    precondition(p.fraction(6500, 5) == 0 && abs(p.fraction(6500, 6) - 0.5) < 0.001)
    precondition(abs(p.fraction(8000, 10) - 1) < 0.001 && p.fraction(5000, 12) == 0)
    var band = Policy()
    precondition(band.fraction(5100, 0) == 0)
    precondition(band.fraction(4900, 0.9) == 0 && !band.active)
    precondition(band.fraction(5100, 1) == 0 && band.fraction(5100, 2) > 0)
    for (i, lux) in [5000.0, 4900, 4501, 5000, 4900].enumerated() {
        precondition(band.fraction(lux, 3 + Double(i) * 2, hasSession: true) == 0 && band.active)
    }
    precondition(band.fraction(5050, 12, hasSession: true) > 0)
    precondition(band.fraction(4500, 13, hasSession: true) == 0 && !band.active)
    precondition(band.fraction(5100, 13.1) == 0)
    precondition(band.fraction(5100, 14.2) > 0)
    precondition(band.fraction(.nan, 15, hasSession: true) == 0 && !band.active)
    precondition(Policy.ramp(1, 2, 0.6) == pow(2.0, 0.12 / 4))
    precondition(Policy.ramp(2, 1, 0.6) == 2 / pow(2.0, 0.12 / 4))
    precondition(Policy.ramp(1, 2, 0.5, continuing: true) == pow(2.0, 0.5 / 4))
    precondition(PanelSpec.match(sdr: 500, edr: 1600) == .sdr500)
    precondition(PanelSpec.match(sdr: 600, edr: 1600) == .sdr600)
    precondition(PanelSpec.match(sdr: 550, edr: 1600) == nil)
    precondition(PanelSpec.match(sdr: 500, edr: 2000) == nil)
    precondition(PanelSpec.match(sdr: .nan, edr: 1600) == nil)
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
