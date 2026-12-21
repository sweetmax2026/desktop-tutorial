import Foundation

@main @MainActor enum FocusMeditationChecks {
    static func main() throws {
        let suite = "pangpang.test.focus-meditation.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var clock = Date()
        func pair() -> (PomodoroStore, WellbeingStore) {
            defaults.removePersistentDomain(forName: suite)
            let focus = PomodoroStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            let wellbeing = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            wellbeing.bindFocus(focus)
            return (focus, wellbeing)
        }
        do {
            let (focus, wellbeing) = pair()
            focus.startFocus()
            let deadline = focus.endDate, session = focus.activeSessionID
            let meditationID = wellbeing.meditationSessionID
            for _ in 0..<3 { precondition(!wellbeing.startMeditation()) }
            precondition(!wellbeing.canStartMeditation && !wellbeing.isMeditating)
            precondition(wellbeing.meditationSessionID == meditationID)
            precondition(focus.endDate == deadline && focus.activeSessionID == session && focus.records.isEmpty)
            let restored = PomodoroStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            let restoredWellbeing = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            restoredWellbeing.bindFocus(restored)
            precondition(!restoredWellbeing.startMeditation() && restored.endDate == deadline)
        }
        do {
            let (focus, wellbeing) = pair()
            precondition(wellbeing.startMeditation())
            clock += 20
            focus.startFocus()
            precondition(!wellbeing.isMeditating && wellbeing.meditationCompletionDates.isEmpty)
            clock += 60; wellbeing.refreshMeditation()
            precondition(wellbeing.meditationCompletionDates.isEmpty, "Interrupted minute must not complete later")
        }
        do {
            let (focus, wellbeing) = pair()
            focus.updateSettings(FocusSettings(focusMinutes: 1, shortBreakMinutes: 1, autoStartBreak: true, autoStartFocus: true))
            focus.startFocus(); clock += 60; focus.refreshForCurrentTime()
            precondition(focus.isRestSession && wellbeing.canStartMeditation)
            clock += 20; precondition(wellbeing.startMeditation())
            clock += 40; focus.refreshForCurrentTime()
            precondition(focus.phase == .focus && !wellbeing.isMeditating && !wellbeing.startMeditation())
            precondition(wellbeing.meditationCompletionDates.isEmpty)
        }
        do {
            let (focus, wellbeing) = pair()
            focus.updateSettings(FocusSettings(focusMinutes: 1))
            focus.startFocus(); clock += 60; focus.refreshForCurrentTime()
            precondition(focus.phase == .completed && wellbeing.startMeditation())
            clock += 60; wellbeing.refreshMeditation()
            precondition(wellbeing.meditationCompletionDates.count == 1)
        }
        do {
            let (focus, wellbeing) = pair()
            precondition(wellbeing.startMeditation())
            clock += 61; focus.startFocus()
            precondition(!wellbeing.isMeditating && wellbeing.meditationCompletionDates.count == 1,
                         "A fully elapsed meditation keeps its earned completion")
            wellbeing.refreshMeditation(); precondition(wellbeing.meditationCompletionDates.count == 1)
        }
        for previousPhase in ["focus", "shortBreak"] {
            defaults.removePersistentDomain(forName: suite)
            let legacy: [String: Any] = ["phase": "paused", "phaseBeforePause": previousPhase,
                "pausedRemaining": 30.0, "completedFocuses": 0, "activeDuration": 60.0]
            defaults.set(try JSONSerialization.data(withJSONObject: legacy), forKey: "pangpang.pomodoro.snapshot")
            let focus = PomodoroStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            let wellbeing = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            wellbeing.bindFocus(focus)
            precondition(wellbeing.startMeditation() == (previousPhase == "shortBreak"))
        }
        do {
            let (_, wellbeing) = pair()
            let exact = String(repeating: "👩🏻‍💻", count: 100)
            precondition(wellbeing.recordMood(emoji: "🙂", name: "平静", note: exact))
            precondition(!wellbeing.recordMood(emoji: "🙂", name: "平静", note: exact + "。"))
            precondition(wellbeing.moodEntries.count == 1 && wellbeing.moodEntries.first?.note == exact)
            let reloaded = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            precondition(reloaded.moodEntries.count == 1 && reloaded.moodEntries.first?.note == exact)
            var reschedules = 0
            wellbeing.onMeditationScheduleChanged = { _ in reschedules += 1 }
            precondition(!wellbeing.addMeditationTime(hour: 11, minute: 0))
            precondition(wellbeing.addMeditationTime(hour: 11, minute: 1))
            precondition(!wellbeing.addMeditationTime(hour: 11, minute: 1))
            precondition(wellbeing.meditationTimes.count == 4 && reschedules == 1)
            print("PASS: 100 graphemes persist, 101 are rejected in full, duplicate reminder is rejected without rescheduling")
        }
        do {
            let (_, wellbeing) = pair()
            precondition(wellbeing.meditationMinutes == 1 && wellbeing.meditationConfiguredText == "01:00")
            wellbeing.setMeditationMinutes(0)
            precondition(wellbeing.meditationMinutes == 1)
            wellbeing.setMeditationMinutes(31)
            precondition(wellbeing.meditationConfiguredText == "30:00")
            wellbeing.setMeditationMinutes(3)
            precondition(wellbeing.meditationConfiguredText == "03:00" && wellbeing.startMeditation())
            let deadline = clock.addingTimeInterval(180)
            wellbeing.setMeditationMinutes(5)
            precondition(wellbeing.meditationConfiguredText == "05:00" && wellbeing.meditationEndDate == deadline)
            clock = deadline.addingTimeInterval(90)
            wellbeing.refreshMeditation()
            wellbeing.refreshMeditation()
            let reloaded = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            precondition(reloaded.meditationMinutes == 5 && reloaded.meditationCompletions.count == 1)
            precondition(reloaded.meditationCompletions.first?.seconds == 180 && reloaded.meditationCompletionDates == [deadline])
        }
        do {
            defaults.removePersistentDomain(forName: suite)
            let original = clock.addingTimeInterval(-120)
            defaults.set(try JSONEncoder().encode([original]), forKey: "pangpang.meditation.completions")
            let migrated = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            precondition(migrated.meditationCompletionDates == [original] && migrated.meditationCompletions.first?.seconds == 60)
            migrated.setMeditationMinutes(10)
            precondition(migrated.startMeditation())
            clock += 600
            migrated.refreshMeditation()
            let reloaded = WellbeingStore(defaults: defaults, now: { clock }, schedulesTimer: false)
            precondition(reloaded.meditationCompletions.map(\.seconds) == [60, 600])
            precondition(reloaded.deleteMeditationHistory())
            precondition(WellbeingStore(defaults: defaults, schedulesTimer: false).meditationCompletions.isEmpty)
        }
        print("PASS: breathing minutes clamp and persist, active time is frozen, completed seconds exclude overshoot, and legacy dates keep their 60 seconds")
        print("PASS: focus/restored/legacy focus blocks meditation without changing deadline or records")
        print("PASS: manual and automatic focus interrupt unfinished meditation; rest/completion allow a new minute")
        print("PASS: an already elapsed meditation is credited once, never lost or double-counted")
    }
}
