import XCTest
final class Sweep: XCTestCase {
    let log = "/tmp/boop-tap-probe.log"
    func count(_ n: String) -> Int { ((try? String(contentsOfFile: log, encoding: .utf8)) ?? "").split(separator: "\n").filter { $0 == n }.count }
    func launch(_ args: [String]) -> XCUIApplication {
        try? "".write(toFile: log, atomically: false, encoding: .utf8)
        let app = XCUIApplication(bundleIdentifier: "io.mrkuhne.boop")
        app.launchArguments = ["-preview", "shell"] + args
        app.launch(); sleep(7); return app
    }
    func pt(_ app: XCUIApplication, _ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }
    func sweep(_ app: XCUIApplication, _ label: String, _ probe: String, step: CGFloat = 7) {
        let b = app.buttons[label].firstMatch
        guard b.waitForExistence(timeout: 5) else { print("SWEEP \(label) MISSING"); return }
        let f = b.frame; print("SWEEP \(label) frame=\(f)")
        for dy in stride(from: -21 as CGFloat, through: 21, by: step) {
            var row = ""
            for dx in stride(from: -21 as CGFloat, through: 21, by: step) {
                let c = count(probe)
                pt(app, f.midX + dx, f.midY + dy).tap()
                usleep(250_000)
                row += count(probe) > c ? "#" : "."
            }
            print("SWEEP \(row)")
        }
        // repeated centre + small finger drift
        for drift in [0, 4, 8, 12, 16] as [CGFloat] {
            for (n, vx, vy) in [("v", 0, 1), ("h", 1, 0)] as [(String, CGFloat, CGFloat)] {
                var hit = 0
                for _ in 0..<8 {
                    let c = count(probe)
                    pt(app, f.midX, f.midY).press(forDuration: 0.06, thenDragTo: pt(app, f.midX + drift * vx, f.midY + drift * vy))
                    usleep(250_000)
                    if count(probe) > c { hit += 1 }
                }
                print("SWEEP drift \(n)\(Int(drift)) \(hit)/8")
            }
        }
    }
    func xtestArea() {
        let app = launch(["-previewHome", "edzes"])
        sweep(app, "Vissza", "back"); sweep(app, "Beállítások", "action-Beállítások")
    }
    func xtestPlayer() {
        let app = launch(["-previewHome", "edzes", "-previewEdzesPlayer", "YES"])
        sweep(app, "Kis méretre — az edzés tovább fut", "min")
        sweep(app, "Mit csinálunk ezzel a gyakorlattal?", "menu")
    }

    /// n quick taps on the button, one char each
    func burst(_ app: XCUIApplication, _ at: XCUICoordinate, _ probe: String, _ name: String, n: Int = 12) {
        var row = ""
        for _ in 0..<n { let c = count(probe); at.tap(); usleep(200_000); row += count(probe) > c ? "#" : "." }
        print("STATE \(name) \(row)")
    }
    func xtestStates() {
        let app = launch(["-previewHome", "edzes"])
        let back = pt(app, 38, 80), act = pt(app, 354, 80)
        burst(app, back, "back", "rest/back"); burst(app, act, "action-Beállítások", "rest/action")
        // pull the top down (the bounce lock holds it), then tap at once
        for i in 0..<4 {
            pt(app, 220, 300).press(forDuration: 0.02, thenDragTo: pt(app, 220, 700), withVelocity: .fast, thenHoldForDuration: 0)
            burst(app, back, "back", "pulldown\(i)/back"); burst(app, act, "action-Beállítások", "pulldown\(i)/action", n: 5)
        }
        for i in 0..<3 {
            app.swipeUp(velocity: .fast); app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
            burst(app, back, "back", "flick-to-top\(i)/back")
            burst(app, act, "action-Beállítások", "flick-to-top\(i)/action", n: 5)
        }
        XCUIDevice.shared.press(.home); sleep(2); app.activate(); sleep(1)
        burst(app, back, "back", "foreground/back"); burst(app, act, "action-Beállítások", "foreground/action")
        pt(app, 404, 80).tap()  // probe action only
        app.buttons["Rögzítés"].firstMatch.tap(); sleep(1)
        pt(app, 220, 215).press(forDuration: 0.05, thenDragTo: pt(app, 220, 930)); usleep(300_000)
        burst(app, back, "back", "after-sheet/back"); burst(app, act, "action-Beállítások", "after-sheet/action")
    }

    /// throwaway: no waiting for the app to go idle around events
    static let noWait: Void = {
        guard let c = NSClassFromString("XCUIApplicationProcess") else { print("STATE no class"); return }
        var n: UInt32 = 0
        if let l = class_copyMethodList(c, &n) {
            for i in 0..<Int(n) {
                let name = NSStringFromSelector(method_getName(l[i]))
                if name.lowercased().contains("waitforquiescence") {
                    print("STATE patched \(name)")
                    if name.filter({ $0 == ":" }).count == 2 {
                        let b: @convention(block) (AnyObject, Bool, Bool) -> Void = { _, _, _ in }
                        method_setImplementation(l[i], imp_implementationWithBlock(b))
                    } else if name.hasSuffix("Idle:") {
                        let b: @convention(block) (AnyObject, Bool) -> Void = { _, _ in }
                        method_setImplementation(l[i], imp_implementationWithBlock(b))
                    }
                }
            }
        }
    }()
    func hold(_ app: XCUIApplication, _ c: XCUICoordinate, _ probe: String, _ name: String) {
        for d in [0.03, 0.1, 0.2, 0.35, 0.6, 1.0] {
            var hit = 0
            for _ in 0..<6 { let k = count(probe); c.press(forDuration: d); usleep(150_000); if count(probe) > k { hit += 1 } }
            print("STATE hold \(name) \(d)s \(hit)/6")
        }
    }
    func xtestFastArea() {
        let app = launch(["-previewHome", "edzes", "-probeOnly", "YES"]); _ = Sweep.noWait
        let back = pt(app, 38, 80), act = pt(app, 354, 80)
        let t = Date(); burst(app, back, "back", "fast rest"); print("STATE 12 taps took \(Date().timeIntervalSince(t))")
        hold(app, back, "back", "back"); hold(app, act, "action-Beállítások", "action")
        for i in 0..<5 {
            pt(app, 220, 300).press(forDuration: 0.02, thenDragTo: pt(app, 220, 800), withVelocity: .fast, thenHoldForDuration: 0)
            burst(app, back, "back", "fast pulldown\(i)")
        }
        for i in 0..<5 {
            app.swipeUp(velocity: .fast); usleep(300_000); app.swipeDown(velocity: .fast)
            burst(app, back, "back", "fast flick\(i)", n: 15)
        }
    }
    func xtestFastPlayer() {
        let app = launch(["-previewHome", "edzes", "-previewEdzesPlayer", "YES", "-probeOnly", "YES"]); _ = Sweep.noWait
        burst(app, pt(app, 405, 91), "menu", "player menu", n: 30)
        hold(app, pt(app, 405, 91), "menu", "menu"); hold(app, pt(app, 35, 91), "min", "min")
    }
    func xtestRealMenu() {
        let app = launch(["-previewHome", "edzes", "-previewEdzesPlayer", "YES"]); _ = Sweep.noWait
        for i in 0..<8 {
            // open, close by swiping down, reopen straight away: log whether the action ran and whether a sheet came
            let c = count("menu"); var tries = 0, open = false
            while tries < 12, !open { pt(app, 405, 91).tap(); tries += 1; usleep(700_000)
                open = app.otherElements["PopoverDismissRegion"].exists || app.buttons["Sheet Grabber"].exists }
            print("STATE menu round \(i) tries=\(tries) fired=\(count("menu") - c) open=\(open)")
            app.swipeDown(velocity: .fast); usleep(250_000)
        }
        print("STATE buttons " + app.buttons.allElementsBoundByIndex.prefix(12).map(\.label).joined(separator: "|"))
    }
    func xtestRealRooms() {
        let app = launch([]); _ = Sweep.noWait
        for i in 0..<8 {
            let orb = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Edzés'")).firstMatch
            guard orb.waitForExistence(timeout: 4) else { print("STATE no orb: " + app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: "|")); return }
            let c = count("back"); orb.tap(); usleep(useconds_t(150_000 * (i + 1)))
            var tries = 0
            while tries < 15, count("back") == c { pt(app, 38, 80).tap(); tries += 1; usleep(150_000) }
            print("STATE room round \(i) tries=\(tries)"); sleep(2)
        }
    }

    func testFlickCheck() {
        let app = launch(["-previewHome", "edzes", "-probeOnly", "YES"]); _ = Sweep.noWait
        let b = app.buttons["Vissza"].firstMatch
        for i in 0..<3 {
            app.swipeUp(velocity: .fast); usleep(300_000); app.swipeDown(velocity: .fast)
            burst(app, pt(app, 38, 80), "back", "flick \(i) y=\(b.frame.midY)", n: 10)
            print("STATE flick \(i) settled y=\(b.frame.midY)")
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/boop-flick\(i).png"))
            app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast)
            burst(app, pt(app, 38, 80), "back", "flick \(i) at top y=\(b.frame.midY)", n: 10)
            print("STATE flick \(i) at top settled y=\(b.frame.midY)")
        }
    }
}
