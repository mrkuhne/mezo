# Tap probe (mezo-r36n9.230): diagnosis only, not part of the app

1. `git apply ios/tools/tap-probe/app-probe.patch`. This makes the area / sub-page heads and the workout player's
   head log each fired action to `/tmp/boop-tap-probe.log` (simulator only). `-probeOnly YES` logs without acting.
   **Never commit it applied.**
2. Build Boop and install it on a session-owned simulator.
3. Run `xcodebuild test -project Probe.xcodeproj -scheme UITests -destination id=<sim>` and read the
   `SWEEP` / `STATE` lines. `xtest…` methods are switched off; rename one to `test…` to run it.

Traps:
- XCUITest waits for idle before each tap. `Sweep.noWait` patches that out.
- Check the button's frame before counting a miss. The "fast flick" misses were an off-screen button.
- The log path does not exist on a phone, so a phone build needs its own on-screen or in-container log.
