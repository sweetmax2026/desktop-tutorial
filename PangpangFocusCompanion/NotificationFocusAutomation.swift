import AppKit
import Combine
import SwiftUI

// The user's shortcuts own the OS Focus checks. Use Apple's public callback URL
// protocol instead of private Focus preferences, UI scripting, or a shell process.
@MainActor
final class NotificationFocusAutomation: ObservableObject {
    static let startName = "Pang 开始静音"
    static let endName = "Pang 结束静音"
    static let helperName = "Pang 通知助手"
    @Published private(set) var isEnabled: Bool
    @Published private(set) var isConfigured: Bool
    @Published private(set) var needsCleanup: Bool
    @Published private(set) var isBusy = false
    @Published private(set) var status = "首次使用，花一点时间设置通知静音。"
    @Published private(set) var helperInstalled = false
    @Published private(set) var isFocusActive = false
    let allowsExecution: Bool
    private let defaults: UserDefaults
    private let scheme: String
    private let launch: (URL) -> Bool
    private let timeoutSeconds: TimeInterval
    private var active: Bool { isFocusActive }
    private var attempted = false
    private var quitting = false
    private var failedThisRun = false
    private var quitCompletion: (() -> Void)?
    private var timeout: Task<Void, Never>?
    private enum Operation: String { case check, start, end, testStart, testEnd }
    private struct Pending { let id: UUID; let operation: Operation }
    private var pending: Pending?
    private let prefix = "pangpang.notification-focus."

    init(defaults: UserDefaults = .standard, allowsExecution: Bool = true,
         scheme: String = "pang-focus", timeoutSeconds: TimeInterval = 30,
         launch: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }) {
        let prefix = "pangpang.notification-focus."
        self.defaults = defaults; self.allowsExecution = allowsExecution
        self.scheme = scheme; self.launch = launch; self.timeoutSeconds = timeoutSeconds
        isEnabled = defaults.bool(forKey: prefix + "enabled")
        isConfigured = defaults.bool(forKey: prefix + "configured")
        needsCleanup = defaults.bool(forKey: prefix + "lease")
        if !isConfigured { isEnabled = false }
        helperInstalled = isConfigured && defaults.integer(forKey: prefix + "helperVersion") == 2
        if isConfigured { status = isEnabled ? "已开启，等待专注。" : "配置已就绪，联动未开启。" }
        if needsCleanup {
            status = "上次静音联动尚未确认结束，可尝试恢复通知。"
            if !isConfigured {
                failedThisRun = true
                status = "上次测试未完成。请先确认控制中心里的「Pang 专注」已关闭，再继续。"
            }
        }
    }

    func setFocusActive(_ value: Bool) {
        if active != value { attempted = false }
        isFocusActive = value
        reconcile()
    }

    func setEnabled(_ value: Bool) {
        guard !value || (isConfigured && allowsExecution) else {
            status = "请先完成配置并测试连接。"; return
        }
        isEnabled = value; defaults.set(value, forKey: prefix + "enabled")
        // An explicit off/on is a new attempt; repeated focus checkpoints aren't.
        if value { attempted = false }
        reconcile()
    }

    func testConfiguration() {
        guard !active, !isBusy, !needsCleanup, !quitting else {
            status = "请先结束当前专注或恢复上次静音，再测试配置。"; return
        }
        guard helperInstalled else { status = "请先添加通知助手。"; return }
        isConfigured = false; defaults.set(false, forKey: prefix + "configured")
        defaults.set(2, forKey: prefix + "helperVersion")
        failedThisRun = false; begin(.testStart)
    }

    func checkInstallation() {
        guard !active, !isBusy, !needsCleanup, !quitting else {
            status = "请先结束本轮专注，或恢复通知，再检查通知助手。"; return
        }
        helperInstalled = false; failedThisRun = false; begin(.check)
    }

    func recoverNotifications() {
        guard needsCleanup, !isBusy else { return }
        isEnabled = false; defaults.set(false, forKey: prefix + "enabled")
        failedThisRun = false; begin(.end)
    }

    // Only called after the user explicitly confirms the dedicated OS Focus is
    // off. This is essential when an old/missing helper cannot send a receipt.
    func confirmManualRecovery() {
        guard !isBusy else { return }
        setLease(false); isEnabled = false; isConfigured = false
        defaults.set(false, forKey: prefix + "enabled")
        defaults.set(false, forKey: prefix + "configured")
        failedThisRun = false; status = "已确认手动恢复，可以继续设置。"
    }

    func prepareToQuit(_ completion: @escaping () -> Void) {
        quitting = true; quitCompletion = completion
        reconcile()
    }

    private func reconcile() {
        guard !isBusy else { return }
        if failedThisRun { if quitting { finishQuit() }; return }
        if needsCleanup && (!active || !isEnabled || quitting) { begin(.end); return }
        if quitting { finishQuit(); return }
        if isEnabled && active && !needsCleanup && !attempted {
            attempted = true; begin(.start)
        }
    }

    private func begin(_ operation: Operation) {
        guard allowsExecution else {
            status = "独立验收版不执行系统静音联动。"; finishQuit(); return
        }
        let request = Pending(id: UUID(), operation: operation)
        var url = URLComponents()
        url.scheme = "shortcuts"; url.host = "x-callback-url"; url.path = "/run-shortcut"
        let isStart = operation == .start || operation == .testStart
        let unified = operation == .check || operation == .testStart || operation == .testEnd ||
            defaults.integer(forKey: prefix + "helperVersion") == 2
        url.queryItems = [URLQueryItem(name: "name", value: unified ? Self.helperName : (isStart ? Self.startName : Self.endName))]
        if unified {
            url.queryItems? += [URLQueryItem(name: "input", value: "text"),
                                URLQueryItem(name: "text", value: operation == .check ? "check" : (isStart ? "start" : "end"))]
        }
        for outcome in ["success", "cancel", "error"] {
            var callback = URLComponents()
            callback.scheme = scheme; callback.host = "notification-focus"
            callback.queryItems = [URLQueryItem(name: "request", value: request.id.uuidString),
                                   URLQueryItem(name: "outcome", value: outcome)]
            url.queryItems?.append(URLQueryItem(name: "x-" + outcome, value: callback.url?.absoluteString))
        }
        pending = request; isBusy = true
        // Persist before opening Shortcuts: a crash or cancellation can happen
        // after the OS mode changed but before its callback reaches this app.
        if isStart { setLease(true) }
        status = operation == .check ? "正在检查通知助手，请在系统提示中允许本次运行。" :
            (isStart ? "正在开启通知静音…" : "正在恢复通知…")
        guard let value = url.url, launch(value) else { fail(); return }
        // A fake runner can complete synchronously in tests.
        guard pending?.id == request.id else { return }
        timeout = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(max(0.01, self?.timeoutSeconds ?? 30) * 1_000_000_000))
            guard !Task.isCancelled, let self, self.pending?.id == request.id else { return }
            self.fail()
        }
    }

    @discardableResult
    func handle(_ url: URL) -> Bool {
        guard url.scheme == scheme, url.host == "notification-focus",
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let request = pending else { return false }
        let items = parts.queryItems ?? []
        func field(_ name: String) -> String? {
            let values = items.filter { $0.name == name }
            return values.count == 1 ? values[0].value : nil
        }
        guard field("request") == request.id.uuidString else { return false }
        guard field("outcome") == "success", let output = field("result") else { fail(); return true }
        let result = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if request.operation == .check {
            guard result == "PANG_READY" else { fail(); return true }
            timeout?.cancel(); timeout = nil; pending = nil; isBusy = false
            helperInstalled = true; status = "通知助手已添加，可以测试效果。"
            reconcile(); return true
        }
        let isStart = request.operation == .start || request.operation == .testStart
        guard (isStart && ["PANG_STARTED", "PANG_SKIPPED"].contains(result)) ||
                (!isStart && ["PANG_STOPPED", "PANG_SKIPPED"].contains(result)) else {
            fail(); return true
        }
        timeout?.cancel(); timeout = nil; pending = nil; isBusy = false
        if isStart {
            if result == "PANG_SKIPPED" {
                setLease(false)
                status = "已有系统专注模式，本次保留原模式，未开启静音。"
                if request.operation == .testStart { status += " 请在没有系统专注模式时重测配置。" }
            } else {
                status = "已开启通知静音。"
                if request.operation == .testStart { begin(.testEnd); return true }
            }
        } else {
            setLease(false)
            status = result == "PANG_STOPPED" ? "已结束本轮通知静音。" : "系统模式已改变，保留你的选择。"
            if request.operation == .testEnd {
                isConfigured = result == "PANG_STOPPED"
                defaults.set(isConfigured, forKey: prefix + "configured")
                status = isConfigured ? "设置完成，下次专注会自动静音通知。" :
                    "系统专注模式在测试中发生了变化，请重新测试。"
            }
        }
        reconcile()
        return true
    }

    private func setLease(_ value: Bool) {
        needsCleanup = value; defaults.set(value, forKey: prefix + "lease")
    }
    private func fail() {
        timeout?.cancel(); timeout = nil; pending = nil; isBusy = false
        isEnabled = false; isConfigured = false
        failedThisRun = true
        defaults.set(false, forKey: prefix + "enabled")
        defaults.set(false, forKey: prefix + "configured")
        status = needsCleanup ? "测试没有完成。请先恢复通知，再检查是否已选择「Pang 专注」。" :
            "没有连上通知助手。请确认已添加，并在系统提示中允许运行。"
        // Keep the lease for explicit recovery/next launch. Never retry endlessly.
        finishQuit()
    }
    private func finishQuit() {
        let completion = quitCompletion; quitCompletion = nil; completion?()
    }
}

private struct NotificationFocusKey: EnvironmentKey {
    static let defaultValue: NotificationFocusAutomation? = nil
}
extension EnvironmentValues {
    var notificationFocus: NotificationFocusAutomation? {
        get { self[NotificationFocusKey.self] }
        set { self[NotificationFocusKey.self] = newValue }
    }
}
