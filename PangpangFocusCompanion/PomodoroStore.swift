import Combine
import Foundation

enum AppBrand {
    static let name = "Pang 大师"
    static let wordmark = "Pāng 大师"
    static let subtitle = "猫咪陪伴番茄钟"
}

enum PomodoroPhase: String, Codable { case idle, focus, shortBreak, longBreak, readyForFocus, paused, completed }
enum BubbleAction { case dismiss, startNextFocus, startMeditation, viewFocusResult }
enum BubbleKind { case guardHidden, guardFailure, meditationBlocked, meditationReminder, restCompleted, focusCompleted }

struct BubbleMessage {
    let text: String
    let actionTitle: String
    let action: BubbleAction
    var detail: String = ""
    var symbol: String = "checkmark.shield"
    var kind: BubbleKind?
    var expiresAt: Date?

    func isAvailable(canStartMeditation: Bool, at time: Date) -> Bool {
        guard action == .startMeditation else { return true }
        return canStartMeditation && (expiresAt.map { time < $0 } ?? true)
    }

    var secondaryTitle: String? {
        switch action {
        case .dismiss: return nil
        case .startNextFocus: return "稍后开始"
        case .startMeditation: return "暂时不用"
        case .viewFocusResult: return "稍后查看"
        }
    }
}

final class BubbleQueue: ObservableObject {
    struct Entry: Identifiable {
        let id: UUID
        let message: BubbleMessage
    }

    @Published private var entries: [Entry] = []
    var current: Entry? { entries.first }
    var pendingCount: Int { max(0, entries.count - 1) }

    func append(_ message: BubbleMessage) {
        if let kind = message.kind, let index = entries.firstIndex(where: { $0.message.kind == kind }) {
            entries[index] = Entry(id: entries[index].id, message: message)
            return
        }
        // Keep the visible card and make room by dropping the oldest waiting card.
        if entries.count == 3 { entries.remove(at: 1) }
        entries.append(Entry(id: UUID(), message: message))
    }

    func discardUnavailable(canStartMeditation: Bool, at time: Date) {
        entries.removeAll { !$0.message.isAvailable(canStartMeditation: canStartMeditation, at: time) }
    }

    @discardableResult
    func removeCurrent(id: UUID) -> Bool {
        guard current?.id == id else { return false }
        entries.removeFirst()
        return true
    }
}

struct FocusRecord: Codable, Identifiable {
    let id: UUID
    let startedAt: Date
    let endedAt: Date
    let seconds: TimeInterval
    let category: String
    let task: String
    let completed: Bool
    let estimated: Bool
    var note: String
}

struct FocusSettings: Codable, Equatable {
    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 10
    var longBreakInterval = 4
    var autoStartBreak = false
    var autoStartFocus = false

    init(focusMinutes: Int = 25, shortBreakMinutes: Int = 5, longBreakMinutes: Int = 10,
         longBreakInterval: Int = 4, autoStartBreak: Bool = false, autoStartFocus: Bool = false) {
        self.focusMinutes = focusMinutes; self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes; self.longBreakInterval = longBreakInterval
        self.autoStartBreak = autoStartBreak; self.autoStartFocus = autoStartFocus
    }

    private enum CodingKeys: String, CodingKey {
        case focusMinutes, shortBreakMinutes, longBreakMinutes, longBreakInterval, autoStartBreak, autoStartFocus
    }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(focusMinutes: try values.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25,
            shortBreakMinutes: try values.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5,
            longBreakMinutes: try values.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 10,
            longBreakInterval: try values.decodeIfPresent(Int.self, forKey: .longBreakInterval) ?? 4,
            autoStartBreak: try values.decodeIfPresent(Bool.self, forKey: .autoStartBreak) ?? false,
            autoStartFocus: try values.decodeIfPresent(Bool.self, forKey: .autoStartFocus) ?? false)
    }
    var validated: FocusSettings {
        FocusSettings(focusMinutes: min(180, max(1, focusMinutes)),
            shortBreakMinutes: min(60, max(1, shortBreakMinutes)),
            longBreakMinutes: min(120, max(1, longBreakMinutes)),
            longBreakInterval: min(12, max(1, longBreakInterval)),
            autoStartBreak: autoStartBreak, autoStartFocus: autoStartFocus)
    }
}

struct FocusTaskPreset: Codable, Identifiable {
    let id: UUID
    var name: String
    var category: String
    var focusMinutes: Int
}

@MainActor
final class PomodoroStore: ObservableObject {
    @Published private(set) var phase: PomodoroPhase = .idle
    @Published private(set) var completedFocuses = 0
    @Published private(set) var focusCompletionDates: [Date] = []
    @Published private(set) var endDate: Date?
    @Published private(set) var pausedRemaining: TimeInterval?
    @Published private var currentTime = Date()
    @Published private(set) var records: [FocusRecord] = []
    @Published private(set) var taskPresets: [FocusTaskPreset] = []
    @Published private(set) var activeSessionID: UUID?
    @Published private(set) var completionRecordID: UUID?
    @Published private(set) var lastAbandonedRecordID: UUID?
    private var pendingLongBreak = false
    @Published var draftTask = ""
    @Published var draftCategory = "专注"
    @Published private(set) var activeTask = ""
    @Published private(set) var activeCategory = "专注"
    @Published private(set) var settings = FocusSettings()
    private var activeDuration: TimeInterval = 1500
    private var focusesSinceLongBreak = 0
    @Published var showsMiniCard: Bool {
        didSet {
            guard showsMiniCard != oldValue else { return }
            defaults.set(showsMiniCard, forKey: "pangpang.focus.miniCard")
            onMiniCardSettingChange?()
        }
    }
    @Published var showsFloatingEntry: Bool {
        didSet {
            defaults.set(showsFloatingEntry, forKey: "pangpang.floatingEntry.enabled")
            onFloatingEntryChange?()
        }
    }
    var onFloatingEntryChange: (() -> Void)?
    private var startedAt: Date?
    private let defaults: UserDefaults
    private let now: () -> Date
    var onMiniCardSettingChange: (() -> Void)?
    var onFocusFinished: ((FocusRecord) -> Void)?

    var onBubble: ((BubbleMessage) -> Void)? {
        didSet { emitCompletionReminderIfNeeded() }
    }
    var onNotification: ((String, String) -> Void)?
    var onStateChange: (() -> Void)?

    private var timer: Timer?
    private var phaseBeforePause: PomodoroPhase?
    private let defaultsKey = "pangpang.pomodoro.snapshot"
    private var focusDuration: TimeInterval { TimeInterval(settings.focusMinutes * 60) }
    private var shortBreakDuration: TimeInterval { TimeInterval(settings.shortBreakMinutes * 60) }
    private var longBreakDuration: TimeInterval { TimeInterval(settings.longBreakMinutes * 60) }
    private let settingsKey = "pangpang.focus.settings.v1"
    private let taskPresetsKey = "pangpang.focus.task-presets.v1"
    private let unifiedTasksKey = "pangpang.focus.unified-tasks.v1"
    private let selectedTaskKey = "pangpang.focus.selected-task.v1"
    private let cycleOptionsKey = "pangpang.focus.automatic-cycle-options.v1"
    private var taskPresetsReady = false

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init, schedulesTimer: Bool = true) {
        self.defaults = defaults
        self.now = now
        showsMiniCard = defaults.object(forKey: "pangpang.focus.miniCard") as? Bool ?? true
        showsFloatingEntry = defaults.bool(forKey: "pangpang.floatingEntry.enabled")
        currentTime = now()
        if let data = defaults.data(forKey: settingsKey), let saved = try? JSONDecoder().decode(FocusSettings.self, from: data) {
            settings = saved.validated
        }
        restore()
        restoreTaskPresets()
        restoreUnifiedTaskSelection()
        if schedulesTimer { startTimer() }
    }
    deinit { timer?.invalidate() }

    var isPaused: Bool { phase == .paused }
    var isFocusSession: Bool { phase == .focus || isPausedFocus }
    var isPausedFocus: Bool { phase == .paused && !isRestSession }
    var isRestSession: Bool {
        phase == .shortBreak || phase == .longBreak ||
        (phase == .paused && (phaseBeforePause == .shortBreak || phaseBeforePause == .longBreak))
    }
    // General timer controls only resume paused sessions. The pet menu has its own explicit pause action.
    var canPause: Bool { false }
    var hasActiveSession: Bool { phase == .focus || isRestSession || isPaused }
    var canEnd: Bool { hasActiveSession }
    var completionRecord: FocusRecord? { records.first { $0.id == completionRecordID } }
    var lastAbandonedRecord: FocusRecord? { records.first { $0.id == lastAbandonedRecordID } }
    var primaryActionTitle: String { phase == .readyForFocus ? "开始下一轮专注" : "开始 \(settings.focusMinutes) 分钟专注" }
    var configuredFocusText: String { String(format: "%02d:00", settings.focusMinutes) }
    // Keep the original session's digit size even across 100:00 → 99:59 or
    // edits to the next session's settings.
    var focusTimerUsesCompactDigits: Bool { (phase == .focus ? activeDuration : focusDuration) >= 6000 }
    /// A saved task is a reusable preparation, never a completed focus record.
    func saveTaskConfiguration(name: String, category: String, focusMinutes: Int) {
        guard phase == .idle || phase == .readyForFocus else { return }
        draftTask = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        draftCategory = category.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "专注" : category
        var value = settings
        value.focusMinutes = focusMinutes
        updateSettings(value)
        rememberTask(name: draftTask, category: draftCategory, minutes: settings.focusMinutes)
        defaults.set(draftTask, forKey: selectedTaskKey)
    }

    /// Commit the editor's selection and deletions together. Cancel never calls this.
    func saveUnifiedTask(name: String, focusMinutes: Int, presets: [FocusTaskPreset]) {
        guard phase == .idle || phase == .readyForFocus else { return }
        var names = Set<String>()
        taskPresets = presets.filter { !$0.name.isEmpty && names.insert($0.name).inserted }
        persistTaskPresets()
        saveTaskConfiguration(name: name, category: name, focusMinutes: focusMinutes)
    }

    private func restoreUnifiedTaskSelection() {
        if !defaults.bool(forKey: unifiedTasksKey) {
            for name in ["专注", "工作", "阅读", "学习", "其他"] where !taskPresets.contains(where: { $0.name == name }) {
                taskPresets.append(FocusTaskPreset(id: UUID(), name: name, category: name,
                                                  focusMinutes: settings.focusMinutes))
            }
            persistTaskPresets()
            defaults.set(true, forKey: unifiedTasksKey)
        }
        let saved = defaults.string(forKey: selectedTaskKey)
        let candidate = saved ?? (activeTask.isEmpty ? taskPresets.first?.name ?? "" : activeTask)
        draftTask = taskPresets.contains(where: { $0.name == candidate }) ? candidate : taskPresets.first?.name ?? ""
        draftCategory = draftTask.isEmpty ? "专注" : draftTask
        defaults.set(draftTask, forKey: selectedTaskKey)
    }

    func removeTaskPreset(id: UUID) {
        let removed = taskPresets.first(where: { $0.id == id })?.name
        taskPresets.removeAll { $0.id == id }
        persistTaskPresets()
        if removed == draftTask {
            draftTask = taskPresets.first?.name ?? ""
            draftCategory = draftTask.isEmpty ? "专注" : draftTask
            defaults.set(draftTask, forKey: selectedTaskKey)
        }
    }

    private func rememberTask(name: String, category: String, minutes: Int) {
        guard taskPresetsReady else { return }
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        guard !name.isEmpty else { return }
        let existingID = taskPresets.first { $0.name == name }?.id ?? UUID()
        taskPresets.removeAll { $0.name == name }
        taskPresets.insert(FocusTaskPreset(id: existingID, name: name, category: category,
                                          focusMinutes: min(180, max(1, minutes))), at: 0)
        persistTaskPresets()
    }

    private func persistTaskPresets() {
        guard let data = try? JSONEncoder().encode(taskPresets) else { return }
        defaults.set(data, forKey: taskPresetsKey)
    }

    private func restoreTaskPresets() {
        defer { taskPresetsReady = true }
        if let data = defaults.data(forKey: taskPresetsKey) {
            // An explicitly empty list must stay empty after every restart.
            taskPresets = (try? JSONDecoder().decode([FocusTaskPreset].self, from: data)) ?? []
            return
        }
        // Seed existing task names once. An abandoned round does not establish
        // its configured duration, so only exact completed rounds supply it.
        var names = Set<String>()
        for record in records.sorted(by: { $0.endedAt > $1.endedAt }) {
            let name = String(record.task.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            guard !name.isEmpty, names.insert(name).inserted else { continue }
            let minutes = record.completed && !record.estimated
                ? Int((record.seconds / 60).rounded()) : settings.focusMinutes
            taskPresets.append(FocusTaskPreset(id: UUID(), name: name, category: record.category,
                                               focusMinutes: min(180, max(1, minutes))))
        }
        persistTaskPresets()
    }

    var hasAutomaticTransitions: Bool { settings.autoStartBreak || settings.autoStartFocus }

    var automaticCycleHelp: String {
        guard hasAutomaticTransitions else { return "自动循环已关闭。\n点击恢复上次循环设置，不影响当前计时。" }
        let detail: String
        if settings.autoStartBreak && settings.autoStartFocus {
            detail = "专注后自动休息，休息后开始下一轮。"
        } else if settings.autoStartBreak {
            detail = "专注后自动休息，休息结束后等待手动开始。"
        } else {
            detail = "休息后开始下一轮，专注结束后等待手动开始休息。"
        }
        return "自动循环已开启。\n" + detail + "\n点击关闭，不影响当前计时。"
    }

    func toggleAutomaticCycle() {
        if hasAutomaticTransitions { stopAutomaticCycle(); return }
        let saved = defaults.data(forKey: cycleOptionsKey)
            .flatMap { try? JSONDecoder().decode(AutomaticCycleOptions.self, from: $0) }
        var value = settings
        if let saved, saved.autoStartBreak || saved.autoStartFocus {
            value.autoStartBreak = saved.autoStartBreak
            value.autoStartFocus = saved.autoStartFocus
        } else {
            // First activation enables the full cycle; subsequent activations restore the last combination.
            value.autoStartBreak = true; value.autoStartFocus = true
        }
        updateSettings(value)
    }

    private struct AutomaticCycleOptions: Codable {
        let autoStartBreak: Bool
        let autoStartFocus: Bool
    }

    private func rememberAutomaticCycle() {
        guard hasAutomaticTransitions else { return }
        let options = AutomaticCycleOptions(autoStartBreak: settings.autoStartBreak, autoStartFocus: settings.autoStartFocus)
        if let data = try? JSONEncoder().encode(options) { defaults.set(data, forKey: cycleOptionsKey) }
    }

    /// Disable future transitions without ending or shortening the active phase.
    func stopAutomaticCycle() {
        guard hasAutomaticTransitions else { return }
        var value = settings
        value.autoStartBreak = false
        value.autoStartFocus = false
        updateSettings(value)
    }

    func updateSettings(_ value: FocusSettings) {
        rememberAutomaticCycle()
        settings = value.validated
        rememberAutomaticCycle()
        if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: settingsKey) }
        // The active phase keeps its deadline and original duration, including when paused.
        onStateChange?()
    }
    var statusText: String {
        switch phase {
        case .idle: return "\(AppBrand.name) · 未开始"
        case .focus: return "\(AppBrand.name) · 专注中"
        case .shortBreak: return "\(AppBrand.name) · 休息中"
        case .longBreak: return "\(AppBrand.name) · 长休息中"
        case .readyForFocus: return "\(AppBrand.name) · 等待下一轮"
        case .paused: return "\(AppBrand.name) · 已暂停"
        case .completed: return "\(AppBrand.name) · 本轮完成"
        }
    }
    var phaseTitle: String {
        switch phase {
        case .idle: return "还没开始"
        case .focus: return "专注中"
        case .shortBreak: return "\(Int(activeDuration / 60)) 分钟休息中"
        case .longBreak: return "\(Int(activeDuration / 60)) 分钟长休息中"
        case .readyForFocus: return "准备下一轮"
        case .paused: return "已暂停"
        case .completed: return "这一轮，完成了"
        }
    }

    var focusCountToday: Int { focusCompletionDates.filter { Calendar.current.isDateInToday($0) }.count }
    var focusDailyCounts: [DailyCount] { dailyCounts(for: focusCompletionDates) }
    var todayRecords: [FocusRecord] { records.filter { Calendar.current.isDateInToday($0.endedAt) } }
    var todayMinutes: Int { Int(todayRecords.reduce(0) { $0 + $1.seconds } / 60) }
    var latestCompleted: FocusRecord? { records.last(where: { $0.completed }) }
    var progress: Double {
        let duration = activeDuration
        let remaining = pausedRemaining ?? endDate.map { max(0, $0.timeIntervalSince(currentTime)) } ?? duration
        return min(1, max(0, 1 - remaining / duration))
    }

    func updateNote(id: UUID, note: String) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].note = String(note.prefix(100))
        persist()
    }

    func remainingText(now: Date? = nil) -> String? {
        let now = now ?? currentTime
        let remaining = phase == .paused ? pausedRemaining : endDate.map { max(0, $0.timeIntervalSince(now)) }
        guard let remaining else { return nil }
        // Preserve the existing second display for fractional legacy snapshots.
        let seconds = Int(remaining)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    func startFocus() {
        guard phase == .idle || phase == .readyForFocus else { return }
        beginFocusSession()
        announceStateChanged()
    }

    private func beginFocusSession() {
        completionRecordID = nil; lastAbandonedRecordID = nil
        currentTime = now()
        startedAt = currentTime
        activeSessionID = UUID()
        activeTask = String(draftTask.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        activeCategory = draftCategory
        rememberTask(name: activeTask, category: activeCategory, minutes: settings.focusMinutes)
        if taskPresetsReady { defaults.set(activeTask, forKey: selectedTaskKey) }
        activeDuration = focusDuration
        phase = .focus; pausedRemaining = nil; endDate = now().addingTimeInterval(focusDuration)
    }

    func pauseFocusFromPet() {
        guard phase == .focus, let endDate else { return }
        let current = now()
        guard endDate > current else { refreshForCurrentTime(); return }
        currentTime = current
        pausedRemaining = endDate.timeIntervalSince(current)
        phaseBeforePause = .focus
        self.endDate = nil
        phase = .paused
        announceStateChanged()
    }

    func togglePause() {
        // Restore the same countdown for both legacy snapshots and pauses from the pet menu.
        guard phase == .paused else { return }
        if phase == .paused {
            guard let pausedRemaining else { return }
            let resumedPhase = phaseBeforePause ?? .focus
            currentTime = now()
            endDate = currentTime.addingTimeInterval(pausedRemaining)
            self.pausedRemaining = nil
            phaseBeforePause = nil
            phase = resumedPhase
        }
        announceStateChanged()
    }

    func startBreak() {
        guard phase == .completed else { return }
        beginBreakSession()
        announceStateChanged()
    }

    private func beginBreakSession() {
        currentTime = now()
        phase = pendingLongBreak ? .longBreak : .shortBreak
        activeDuration = pendingLongBreak ? longBreakDuration : shortBreakDuration
        endDate = currentTime.addingTimeInterval(activeDuration)
    }

    /// Reset is never a shortcut around the deliberate focus abandonment gesture.
    func resetToReady() {
        guard !isFocusSession else { return }
        endCurrentSession()
    }

    func endCurrentSession() {
        guard !isPausedFocus else { return }
        finishCurrentSession()
    }

    func abandonPausedFocus(confirmedSessionID: UUID?) {
        guard isPausedFocus, activeSessionID == confirmedSessionID else { return }
        finishCurrentSession()
    }

    private func finishCurrentSession() {
        if phase == .focus, let endDate, endDate <= now() {
            refreshForCurrentTime()
            return
        }
        if isFocusSession {
            let remaining = pausedRemaining ?? endDate.map { max(0, $0.timeIntervalSince(now())) } ?? activeDuration
            if let startedAt, let activeSessionID, activeDuration - remaining >= 1 {
                records.append(FocusRecord(id: activeSessionID, startedAt: startedAt, endedAt: now(),
                    seconds: min(activeDuration, max(0, activeDuration - remaining)), category: activeCategory,
                    task: activeTask, completed: false, estimated: false, note: ""))
                lastAbandonedRecordID = activeSessionID
            }
        }
        activeSessionID = nil; startedAt = nil
        phase = .idle; endDate = nil; pausedRemaining = nil; phaseBeforePause = nil
        completionRecordID = nil
        announceStateChanged()
    }

    func refreshForCurrentTime() {
        currentTime = now()
        guard let endDate, endDate <= currentTime else { return }
        switch phase {
        case .focus:
            let record = FocusRecord(id: activeSessionID ?? UUID(), startedAt: startedAt ?? endDate.addingTimeInterval(-activeDuration),
                endedAt: endDate, seconds: activeDuration, category: activeCategory, task: activeTask,
                completed: true, estimated: startedAt == nil, note: "")
            records.append(record)
            activeSessionID = nil; startedAt = nil
            completedFocuses += 1
            focusCompletionDates.append(endDate)
            // Count by the session's completion day, never a cross-day persisted
            // counter. A session spanning midnight belongs to its completion day.
            let dailyCount = completedFocusCount(on: endDate)
            focusesSinceLongBreak = dailyCount % settings.longBreakInterval
            pendingLongBreak = dailyCount.isMultiple(of: settings.longBreakInterval)
            completionRecordID = record.id
            phase = .completed
            self.endDate = nil
            onFocusFinished?(record)
            if settings.autoStartBreak { beginBreakSession() }
            onNotification?(AppBrand.name, settings.autoStartBreak
                ? "这一轮完成了，猫爪已收好。已自动开始休息。"
                : "这一轮完成了，猫爪已收好。准备好了再休息。")
        case .shortBreak, .longBreak:
            phase = .readyForFocus; self.endDate = nil
            if settings.autoStartFocus {
                // Continue the persisted task, including after relaunch. Never backfill
                // unattended rounds: the new deadline starts at the current time.
                draftTask = activeTask; draftCategory = activeCategory
                beginFocusSession()
            }
            onBubble?(BubbleMessage(text: settings.autoStartFocus ? "下一轮，开始了" : "休息结束啦",
                actionTitle: settings.autoStartFocus ? "知道了" : "开始下一轮",
                action: settings.autoStartFocus ? .dismiss : .startNextFocus,
                detail: settings.autoStartFocus ? "休息结束，已自动开始 \(settings.focusMinutes) 分钟专注。" : "准备好了，再开始下一轮。",
                symbol: "play.circle", kind: .restCompleted))
            onNotification?(AppBrand.name, settings.autoStartFocus
                ? "休息结束，已自动开始下一轮专注。" : "休息结束。准备好开始下一轮了吗？")
        default: return
        }
        pausedRemaining = nil
        announceStateChanged()
        emitCompletionReminderIfNeeded()
    }

    private func emitCompletionReminderIfNeeded() {
        let automaticRest = isRestSession && settings.autoStartBreak
        guard phase == .completed || automaticRest, let record = completionRecord, let onBubble else { return }
        let key = "pangpang.focus.lastCompletionReminder"
        guard defaults.string(forKey: key) != record.id.uuidString else { return }
        defaults.set(record.id.uuidString, forKey: key)
        onBubble(BubbleMessage(text: "这一轮，完成了", actionTitle: automaticRest ? "知道了" : "查看收获",
            action: automaticRest ? .dismiss : .viewFocusResult,
            detail: "已专注 \(Int(record.seconds / 60)) 分钟，猫爪已收好。" +
                (automaticRest ? "已自动开始休息。" : "准备好了再休息。"), symbol: "pawprint.fill", kind: .focusCompleted))
    }

    private func completedFocusCount(on date: Date) -> Int {
        records.filter { $0.completed && Calendar.current.isDate($0.endedAt, inSameDayAs: date) }.count
    }

    @discardableResult
    func deleteFocusHistory() -> Bool {
        guard !hasActiveSession else { return false }
        records = []; focusCompletionDates = []; completedFocuses = 0
        completionRecordID = nil; lastAbandonedRecordID = nil
        pendingLongBreak = false; focusesSinceLongBreak = 0
        activeTask = ""; activeCategory = "专注"; activeDuration = focusDuration
        activeSessionID = nil; startedAt = nil
        if phase == .completed { phase = .idle }
        defaults.removeObject(forKey: "pangpang.focus.lastCompletionReminder")
        announceStateChanged()
        return true
    }

    @discardableResult
    func deleteSavedTasks() -> Bool {
        guard !hasActiveSession else { return false }
        taskPresets = []; draftTask = ""; draftCategory = "专注"
        persistTaskPresets()
        defaults.set("", forKey: selectedTaskKey)
        defaults.set(true, forKey: unifiedTasksKey)
        return true
    }

    func persist() {
        let snapshot = Snapshot(phase: phase, completedFocuses: completedFocuses, focusCompletionDates: focusCompletionDates, endDate: endDate, pausedRemaining: pausedRemaining, phaseBeforePause: phaseBeforePause, records: records, startedAt: startedAt, activeSessionID: activeSessionID, activeTask: activeTask, activeCategory: activeCategory, activeDuration: activeDuration, focusesSinceLongBreak: focusesSinceLongBreak, completionRecordID: completionRecordID, pendingLongBreak: pendingLongBreak)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: defaultsKey)
    }

    private func restore() {
        guard let data = defaults.data(forKey: defaultsKey), let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        phase = snapshot.phase; completedFocuses = snapshot.completedFocuses; focusCompletionDates = snapshot.focusCompletionDates ?? []; endDate = snapshot.endDate
        pausedRemaining = snapshot.pausedRemaining; phaseBeforePause = snapshot.phaseBeforePause
        records = snapshot.records ?? focusCompletionDates.map {
            FocusRecord(id: UUID(), startedAt: $0.addingTimeInterval(-1500), endedAt: $0,
                seconds: 1500, category: "专注", task: "", completed: true, estimated: true, note: "")
        }
        startedAt = snapshot.startedAt
        activeSessionID = snapshot.activeSessionID
        completionRecordID = snapshot.completionRecordID
        pendingLongBreak = snapshot.pendingLongBreak ?? false
        activeTask = snapshot.activeTask ?? ""
        activeCategory = snapshot.activeCategory ?? "专注"
        let restoredPhase = phase == .paused ? (phaseBeforePause ?? .focus) : phase
        activeDuration = snapshot.activeDuration ?? (restoredPhase == .longBreak ? 600 : restoredPhase == .shortBreak ? 300 : 1500)
        focusesSinceLongBreak = completedFocusCount(on: now()) % settings.longBreakInterval
        // Repair an old, not-yet-started rest choice without changing an active
        // break's duration/deadline, historical records, or an active focus.
        if phase == .completed, let record = completionRecord {
            pendingLongBreak = completedFocusCount(on: record.endedAt).isMultiple(of: settings.longBreakInterval)
        }
        refreshForCurrentTime()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshForCurrentTime()
            }
        }
    }
    private func announceStateChanged() { persist(); onStateChange?() }

    private struct Snapshot: Codable {
        let phase: PomodoroPhase
        let completedFocuses: Int
        let focusCompletionDates: [Date]?
        let endDate: Date?
        let pausedRemaining: TimeInterval?
        let phaseBeforePause: PomodoroPhase?
        let records: [FocusRecord]?
        let startedAt: Date?
        let activeSessionID: UUID?
        let activeTask: String?
        let activeCategory: String?
        let activeDuration: TimeInterval?
        let focusesSinceLongBreak: Int?
        let completionRecordID: UUID?
        let pendingLongBreak: Bool?
    }
}
