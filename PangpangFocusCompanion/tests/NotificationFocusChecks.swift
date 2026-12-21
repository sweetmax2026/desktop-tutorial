import AppKit
import Foundation

@main @MainActor enum NotificationFocusChecks {
    static func main() async throws {
        let suite = "pangpang.test.notification-focus.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        defer { d.removePersistentDomain(forName: suite) }
        let key = "pangpang.notification-focus."
        var launches: [URL] = []
        func reset(configured: Bool = false, enabled: Bool = false, lease: Bool = false) {
            d.removePersistentDomain(forName: suite); launches = []
            d.set(configured, forKey: key + "configured")
            d.set(enabled, forKey: key + "enabled")
            d.set(lease, forKey: key + "lease")
        }
        func make() -> NotificationFocusAutomation {
            NotificationFocusAutomation(defaults: d, timeoutSeconds: 120,
                                        launch: { launches.append($0); return true })
        }
        func callback(_ launch: URL, _ result: String, outcome: String = "success") -> URL {
            let p = URLComponents(url: launch, resolvingAgainstBaseURL: false)!
            let value = p.queryItems!.first { $0.name == "x-" + outcome }!.value!
            var c = URLComponents(string: value)!
            c.queryItems!.append(URLQueryItem(name: "result", value: result))
            return c.url!
        }
        func name(_ index: Int) -> String {
            URLComponents(url: launches[index], resolvingAgainstBaseURL: false)!.queryItems!.first { $0.name == "name" }!.value!
        }

        reset()
        let off = make(); off.setFocusActive(true); off.setEnabled(true)
        precondition(launches.isEmpty && !off.isEnabled, "Opt-in and setup are required")
        off.setFocusActive(false); off.checkInstallation()
        precondition(off.isBusy && !off.needsCleanup && name(0) == NotificationFocusAutomation.helperName)
        off.handle(callback(launches[0], "PANG_READY"))
        precondition(off.helperInstalled && !off.isBusy && !off.needsCleanup)
        launches = []
        off.testConfiguration()
        precondition(off.isBusy && off.needsCleanup && name(0) == NotificationFocusAutomation.helperName)
        precondition(off.handle(callback(launches[0], "PANG_STARTED")))
        precondition(launches.count == 2 && name(1) == NotificationFocusAutomation.helperName)
        precondition(URLComponents(url: launches[1], resolvingAgainstBaseURL: false)!.queryItems!.contains(URLQueryItem(name: "text", value: "end")))
        off.handle(callback(launches[1], "PANG_STOPPED"))
        precondition(off.isConfigured && !off.isEnabled && !off.needsCleanup)
        off.setEnabled(true); off.setFocusActive(true)
        precondition(launches.count == 3)
        let started = launches[2]
        off.setFocusActive(true); off.setFocusActive(true)
        precondition(launches.count == 3, "Repeated ticks must not launch duplicates")
        off.setFocusActive(false) // Focus ends before the start callback arrives.
        off.handle(callback(started, "PANG_STARTED"))
        precondition(launches.count == 4 && name(3) == NotificationFocusAutomation.helperName)
        precondition(!off.handle(callback(started, "PANG_STARTED")), "Ignore replayed/stale callbacks")
        off.handle(callback(launches[3], "PANG_SKIPPED"))
        precondition(!off.needsCleanup && !off.isBusy, "Manual mode changes are preserved")
        print("PASS: opt-in, setup round trip, no duplicate start, race-safe end and stale callback rejection")

        reset(configured: true, enabled: true)
        let skip = make(); skip.setFocusActive(true)
        skip.handle(callback(launches[0], "PANG_SKIPPED"))
        skip.setFocusActive(true); skip.setFocusActive(false)
        precondition(launches.count == 1 && !skip.needsCleanup, "An existing OS mode never causes an end command")
        skip.setFocusActive(true)
        skip.handle(callback(launches[1], "PANG_STARTED"))
        skip.setEnabled(false)
        precondition(name(2) == NotificationFocusAutomation.endName)
        skip.handle(callback(launches[2], "PANG_STOPPED"))
        precondition(!skip.needsCleanup && !skip.isEnabled)
        print("PASS: pre-existing Focus skip, next round retry and disabling cleans up only a recorded lease")

        reset(configured: true, enabled: true, lease: true)
        let resumed = make(); resumed.setFocusActive(true)
        precondition(launches.isEmpty, "Resume ongoing focus without a duplicate start")
        var quit = false
        resumed.prepareToQuit { quit = true }
        precondition(!quit && launches.count == 1)
        resumed.handle(callback(launches[0], "PANG_STOPPED"))
        precondition(quit && !resumed.needsCleanup)
        reset(configured: true, enabled: true, lease: true)
        let expired = make(); expired.setFocusActive(false)
        precondition(launches.count == 1 && name(0) == NotificationFocusAutomation.endName)
        expired.handle(callback(launches[0], "PANG_STOPPED"))
        precondition(!expired.needsCleanup)
        print("PASS: persisted lease survives restart; expired focus and graceful quit restore via the guarded end shortcut")

        reset(configured: true, enabled: true)
        let invalid = make(); invalid.setFocusActive(true)
        var forged = URLComponents(url: callback(launches[0], "PANG_STARTED"), resolvingAgainstBaseURL: false)!
        forged.queryItems!.removeAll { $0.name == "request" }
        forged.queryItems!.append(URLQueryItem(name: "request", value: UUID().uuidString))
        precondition(!invalid.handle(forged.url!) && invalid.isBusy)
        invalid.handle(callback(launches[0], "unexpected output"))
        precondition(!invalid.isEnabled && !invalid.isConfigured && invalid.needsCleanup && !invalid.isBusy)
        for _ in 0..<5 { invalid.setFocusActive(false) }
        precondition(launches.count == 1, "Errors must not create retry loops")
        invalid.recoverNotifications()
        invalid.handle(callback(launches[1], "PANG_STOPPED"))
        precondition(!invalid.needsCleanup)
        print("PASS: forged/invalid responses fail closed, preserve recovery lease and never loop")

        reset(configured: true, enabled: true)
        let denied = NotificationFocusAutomation(defaults: d, launch: { _ in false })
        denied.setFocusActive(true)
        precondition(!denied.isEnabled && denied.needsCleanup)
        reset(configured: true, enabled: true)
        let isolated = NotificationFocusAutomation(defaults: d, allowsExecution: false,
                                                   launch: { _ in preconditionFailure("Test host must never open Shortcuts") })
        isolated.setFocusActive(true)
        precondition(!isolated.isBusy)
        reset(configured: true, enabled: true)
        let slow = NotificationFocusAutomation(defaults: d, timeoutSeconds: 0.02, launch: { _ in true })
        slow.setFocusActive(true)
        var timedQuit = false
        slow.prepareToQuit { timedQuit = true }
        try await Task.sleep(nanoseconds: 150_000_000)
        precondition(!slow.isBusy && !slow.isEnabled && slow.needsCleanup && timedQuit)
        print("PASS: unavailable URL handler, isolated host and bounded timeout/quit recovery")

        reset(lease: true)
        let previousFailure = make()
        previousFailure.setFocusActive(false)
        precondition(launches.isEmpty, "An unconfigured, failed setup must not reopen a missing helper on launch")
        previousFailure.confirmManualRecovery()
        precondition(!previousFailure.needsCleanup && !previousFailure.isEnabled && !previousFailure.isConfigured)
        previousFailure.checkInstallation()
        previousFailure.handle(callback(launches[0], "PANG_READY"))
        precondition(previousFailure.helperInstalled)
        print("PASS: explicit manual recovery unblocks failed setup without changing the OS or enabling automation")
    }
}
