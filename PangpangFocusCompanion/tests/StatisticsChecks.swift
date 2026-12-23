import Foundation

@main
enum StatisticsChecks {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 13))!
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        let range = DateInterval(start: start, end: end)
        let ten = calendar.date(byAdding: .hour, value: 10, to: start)!
        let eleven = calendar.date(byAdding: .hour, value: 11, to: start)!
        let hourly = statisticsSamples(values: [(ten, 25), (eleven, 25), (end, 100), (start.addingTimeInterval(-1), 100)], range: range, hourly: true, calendar: calendar)
        assert(hourly.count == 24 && hourly.reduce(0) { $0 + $1.value } == 50)
        assert(hourly[10].value == 25 && hourly[11].value == 25)
        let weekStart = calendar.date(byAdding: .day, value: -6, to: start)!
        let daily = statisticsSamples(values: [(ten, 25), (eleven, 25)], range: DateInterval(start: weekStart, end: end), hourly: false, calendar: calendar)
        assert(daily.count == 7 && daily.last!.value == 50 && daily.first!.value == 0)
        let yearStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let yearEnd = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!
        let monthly = statisticsSamples(values: [(ten, 25)], range: DateInterval(start: yearStart, end: yearEnd), hourly: false, calendar: calendar)
        assert(monthly.count == 12 && monthly[9].value == 25)
        assert(statisticsSamples(values: [], range: range, hourly: true, calendar: calendar).allSatisfy { $0.value == 0 })
        var filter = StatisticsDateFilter()
        filter.selectPreset(.week)
        let presetRange = filter.range(now: ten, calendar: calendar)
        filter.openEditor(now: ten, calendar: calendar)
        filter.editor.selectDay(ten)
        filter.editor.selectDay(eleven)
        assert(filter.period == .week && filter.range(now: ten, calendar: calendar) == presetRange)
        filter.cancelEditing()
        assert(filter.range(now: ten, calendar: calendar) == presetRange)
        filter.openEditor(now: ten, calendar: calendar)
        filter.editor.selectDay(eleven)
        filter.editor.selectDay(ten)
        filter.applyDraft()
        assert(filter.period == .custom && filter.range(now: ten, calendar: calendar) == range)
        filter.openEditor(now: ten, calendar: calendar)
        filter.editor.selectDay(weekStart)
        assert(filter.range(now: ten, calendar: calendar) == range)
        filter.cancelEditing()
        assert(filter.period == .custom && filter.range(now: ten, calendar: calendar) == range)

        func date(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
        }
        let today = date(12, 23)
        filter.openEditor(now: today, calendar: calendar)
        filter.editor.selectDay(date(12, 23))
        assert(filter.editor.anchor == today && filter.editor.dates.start == today && filter.editor.dates.end == today)
        filter.editor.selectDay(date(12, 24))
        assert(filter.editor.anchor == today && filter.editor.dates.end == today)
        filter.editor.selectDay(date(12, 17))
        assert(filter.editor.anchor == nil && filter.editor.rangeTitle == "12/17 – 12/23 · 共 7 天")
        assert(filter.range(now: today, calendar: calendar) == range)

        let presets: [(StatisticsCalendarPreset, Date, Date)] = [
            (.thisWeek, date(12, 21), today),
            (.lastWeek, date(12, 14), date(12, 20)),
            (.thisMonth, date(12, 1), today),
            (.lastMonth, date(11, 1), date(11, 30))
        ]
        for (preset, from, through) in presets {
            filter.editor.selectPreset(preset)
            assert(filter.editor.preset == preset && filter.editor.anchor == nil)
            assert(filter.editor.dates == StatisticsDates(start: from, end: through))
            assert(calendar.isDate(filter.editor.month, equalTo: through, toGranularity: .month))
            assert(filter.range(now: today, calendar: calendar) == range)
        }
        filter.editor.moveMonth(1)
        assert(filter.editor.month == date(12, 1) && !filter.editor.canAdvance)
        assert(filter.editor.monthGrid.count == 32 && filter.editor.monthGrid[0] == nil)
        assert(filter.editor.monthGrid[1] == date(12, 1) && filter.editor.monthGrid.last! == date(12, 31))
        filter.editor.moveMonth(1)
        assert(filter.editor.month == date(12, 1))
        filter.cancelEditing()
        filter.openEditor(now: today, calendar: calendar)
        assert(filter.editor.dates == StatisticsDates(start: start, end: start))
        filter.editor.selectPreset(.thisWeek)
        filter.applyDraft()
        assert(filter.range(now: today, calendar: calendar) == DateInterval(start: date(12, 21), end: date(12, 24)))
        filter.openEditor(now: today, calendar: calendar)
        filter.editor.selectDay(date(12, 2))
        filter.editor.moveMonth(-1)
        filter.editor.selectDay(date(11, 30))
        assert(filter.editor.dates == StatisticsDates(start: date(11, 30), end: date(12, 2)))

        var midnightDST = Calendar(identifier: .gregorian)
        midnightDST.timeZone = TimeZone(identifier: "America/Asuncion")!
        let octoberSecond = midnightDST.date(from: DateComponents(year: 2023, month: 10, day: 2))!
        var dstDraft = StatisticsCalendarDraft(dates: StatisticsDates(start: octoberSecond, end: octoberSecond),
                                               now: octoberSecond, calendar: midnightDST)
        let octoberDays = dstDraft.monthGrid.compactMap { $0 }
        assert(midnightDST.component(.hour, from: octoberDays[0]) == 1, "October 1 skipped midnight")
        assert(octoberDays[1] == octoberSecond, "October 2 must use its own midnight")
        assert(octoberDays.allSatisfy { midnightDST.startOfDay(for: $0) == $0 })
        dstDraft.selectDay(octoberDays[1])
        assert(dstDraft.dates.start == dstDraft.today && dstDraft.dates.end == dstDraft.today)
        print("PASS: month grid uses local day boundaries after a midnight daylight-saving transition")
        print("PASS: draft and cancel isolation, Apply includes end day, reverse and cross-month selection, four calendar presets, Monday grid, future-date limit")
        print("PASS: hourly/daily/monthly totals, missing days zero, midnight exclusion, empty range")
    }
}
