import Combine
import Foundation

struct MeditationTime: Codable, Hashable, Identifiable {
    let hour: Int
    let minute: Int

    var id: String { "\(hour)-\(minute)" }
    var clockText: String { String(format: "%02d:%02d", hour, minute) }
    var displayText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "a h:mm"
        return formatter.string(from: Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? .now)
    }
}

struct MoodEntry: Codable, Identifiable {
    let id: UUID
    let createdAt: Date
    let emoji: String
    let name: String
    let note: String?
}

struct MeditationCompletion: Codable, Identifiable {
    let id: UUID
    let completedAt: Date
    let seconds: Int

    var durationText: String {
        let minutes = seconds / 60
        let remainder = seconds % 60
        if minutes == 0 { return "\(remainder) 秒" }
        return remainder == 0 ? "\(minutes) 分钟" : "\(minutes) 分钟 \(remainder) 秒"
    }
}

@MainActor
final class WellbeingStore: ObservableObject {
    @Published private(set) var meditationTimes: [MeditationTime]
    @Published private(set) var meditationStartDate: Date?
    @Published private(set) var meditationEndDate: Date?
    @Published private(set) var meditationMinutes: Int
    @Published private(set) var meditationSessionID = UUID()
    @Published private(set) var meditationCompletions: [MeditationCompletion]
    @Published private(set) var moodEntries: [MoodEntry]
    @Published private(set) var canStartMeditation = true
    @Published private var currentTime = Date()

    var onMeditationScheduleChanged: (([MeditationTime]) -> Void)?
    var onMeditationReminderDue: (() -> Void)?
    var onStateChange: (() -> Void)?

    private let timesKey = "pangpang.meditation.times"
    private let moodsKey = "pangpang.mood.entries"
    private let legacyCompletionsKey = "pangpang.meditation.completions"
    private let meditationCompletionsKey = "pangpang.meditation.sessions.v1"
    private let meditationMinutesKey = "pangpang.meditation.minutes"
    static let meditationMinuteRange = 1...30
    private static let defaultMeditationMinutes = 1
    private let lastMeditationReminderKey = "pangpang.meditation.lastReminderMinute"
    private var timer: Timer?
    private let defaults: UserDefaults
    private let now: () -> Date
    private weak var focusStore: PomodoroStore?
    private var focusObservation: AnyCancellable?

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init, schedulesTimer: Bool = true) {
        self.defaults = defaults; self.now = now
        let defaultTimes = [MeditationTime(hour: 11, minute: 0), MeditationTime(hour: 16, minute: 30), MeditationTime(hour: 20, minute: 0)]
        meditationTimes = defaults.data(forKey: timesKey).flatMap { try? JSONDecoder().decode([MeditationTime].self, from: $0) } ?? defaultTimes
        moodEntries = defaults.data(forKey: moodsKey).flatMap { try? JSONDecoder().decode([MoodEntry].self, from: $0) } ?? []
        let savedMinutes = defaults.object(forKey: meditationMinutesKey) as? Int ?? Self.defaultMeditationMinutes
        meditationMinutes = Self.clampMinutes(savedMinutes)
        if let data = defaults.data(forKey: meditationCompletionsKey),
           let completions = try? JSONDecoder().decode([MeditationCompletion].self, from: data) {
            meditationCompletions = completions
        } else {
            let dates = defaults.data(forKey: legacyCompletionsKey).flatMap { try? JSONDecoder().decode([Date].self, from: $0) } ?? []
            meditationCompletions = dates.map { MeditationCompletion(id: UUID(), completedAt: $0, seconds: 60) }
        }
        if schedulesTimer { startTimer() }
    }

    deinit { timer?.invalidate() }

    var isMeditating: Bool { meditationEndDate != nil }
    var meditationConfiguredText: String { Self.timerText(seconds: meditationMinutes * 60) }
    var meditationRemainingText: String? {
        meditationEndDate.map { Self.timerText(seconds: Int(max(0, $0.timeIntervalSince(currentTime)).rounded(.up))) }
    }

    func setMeditationMinutes(_ minutes: Int) {
        meditationMinutes = Self.clampMinutes(minutes)
        defaults.set(meditationMinutes, forKey: meditationMinutesKey)
    }

    private static func clampMinutes(_ minutes: Int) -> Int {
        min(meditationMinuteRange.upperBound, max(meditationMinuteRange.lowerBound, minutes))
    }

    private static func timerText(seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    /// All callers (pages, reminders and notification actions) share this gate.
    func bindFocus(_ focus: PomodoroStore) {
        focusStore = focus
        focusObservation = focus.$phase.sink { [weak self, weak focus] phase in
            guard let self else { return }
            let blocked = phase == .focus || (phase == .paused && focus?.isRestSession == false)
            self.canStartMeditation = !blocked
            if blocked && self.isMeditating {
                // Keep an already-earned completion; interrupt an unfinished session.
                self.refreshMeditation()
                if self.isMeditating {
                    self.meditationStartDate = nil
                    self.meditationEndDate = nil
                    self.onStateChange?()
                }
            }
        }
    }

    @discardableResult
    func startMeditation() -> Bool {
        guard canStartMeditation, focusStore?.isFocusSession != true else { return false }
        let now = now()
        currentTime = now
        completeMeditationIfDue(at: now)
        meditationStartDate = now
        meditationEndDate = now.addingTimeInterval(TimeInterval(meditationMinutes * 60))
        meditationSessionID = UUID()
        onStateChange?()
        return true
    }

    @discardableResult
    func addMeditationTime(hour: Int, minute: Int) -> Bool {
        let item = MeditationTime(hour: hour, minute: minute)
        guard (0..<24).contains(hour), (0..<60).contains(minute), !meditationTimes.contains(item) else { return false }
        meditationTimes.append(item)
        meditationTimes.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
        persistTimes()
        return true
    }

    func removeMeditationTime(_ item: MeditationTime) {
        meditationTimes.removeAll { $0 == item }
        persistTimes()
    }

    func refreshMeditationReminders() { onMeditationScheduleChanged?(meditationTimes) }

    static let moodNoteLimit = 100

    @discardableResult
    func recordMood(emoji: String, name: String, note: String) -> Bool {
        guard note.count <= Self.moodNoteLimit else { return false }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let entry = MoodEntry(id: UUID(), createdAt: now(), emoji: emoji, name: name,
                              note: trimmedNote.isEmpty ? nil : trimmedNote)
        let updated = [entry] + moodEntries
        guard let data = try? JSONEncoder().encode(updated) else { return false }
        defaults.set(data, forKey: moodsKey)
        moodEntries = updated
        return true
    }

    func moodCountToday() -> Int {
        moodEntries.filter { Calendar.current.isDateInToday($0.createdAt) }.count
    }

    var moodDailyCounts: [DailyCount] { dailyCounts(for: moodEntries.map(\.createdAt)) }
    var meditationCompletionDates: [Date] { meditationCompletions.map(\.completedAt) }
    var meditationCountToday: Int { meditationCompletionDates.filter { Calendar.current.isDateInToday($0) }.count }
    var meditationDailyCounts: [DailyCount] { dailyCounts(for: meditationCompletionDates) }

    private func persistTimes() {
        guard let data = try? JSONEncoder().encode(meditationTimes) else { return }
        defaults.set(data, forKey: timesKey)
        refreshMeditationReminders()
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshMeditation() }
        }
    }

    func refreshMeditation() {
        currentTime = now()
        checkScheduledMeditationReminder(at: currentTime)
        completeMeditationIfDue(at: currentTime)
    }

    private func completeMeditationIfDue(at date: Date) {
        guard let start = meditationStartDate, let end = meditationEndDate, end <= date else { return }
        meditationStartDate = nil
        meditationEndDate = nil
        let completion = MeditationCompletion(id: meditationSessionID, completedAt: end,
                                              seconds: Int(end.timeIntervalSince(start).rounded()))
        meditationCompletions.append(completion)
        if let data = try? JSONEncoder().encode(meditationCompletions) {
            defaults.set(data, forKey: meditationCompletionsKey)
        }
        onStateChange?()
    }

    private func checkScheduledMeditationReminder(at date: Date) {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard let hour = components.hour,
              let minute = components.minute,
              meditationTimes.contains(where: { $0.hour == hour && $0.minute == minute }) else { return }

        let minuteKey = "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)-\(hour)-\(minute)"
        guard defaults.string(forKey: lastMeditationReminderKey) != minuteKey else { return }
        defaults.set(minuteKey, forKey: lastMeditationReminderKey)
        onMeditationReminderDue?()
    }

    func deleteMoodHistory() {
        moodEntries = []
        defaults.set(try? JSONEncoder().encode(moodEntries), forKey: moodsKey)
    }

    @discardableResult
    func deleteMeditationHistory() -> Bool {
        guard !isMeditating else { return false }
        meditationCompletions = []
        defaults.removeObject(forKey: legacyCompletionsKey)
        defaults.removeObject(forKey: meditationCompletionsKey)
        onStateChange?()
        return true
    }
}
