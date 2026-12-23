import SwiftUI
import Charts

enum StatisticsPeriod: String, CaseIterable, Identifiable {
    case today = "今天", week = "近 7 天", month = "近 30 天", custom = "自定义"
    var id: Self { self }
}
enum StatisticsMetric { case focus, meditation, mood }

struct StatisticsDates: Equatable {
    var start = Calendar.current.date(byAdding: .day, value: -6, to: .now) ?? .now
    var end = Date()
}

struct StatisticsDateFilter {
    private(set) var period: StatisticsPeriod = .today
    private(set) var applied = StatisticsDates()
    var editor = StatisticsCalendarDraft(dates: StatisticsDates())

    mutating func openEditor(now: Date = .now, calendar: Calendar = .current) {
        editor = StatisticsCalendarDraft(dates: applied, now: now, calendar: calendar)
    }

    mutating func cancelEditing() { openEditor() }

    mutating func applyDraft() {
        applied = editor.dates
        period = .custom
    }

    mutating func selectPreset(_ period: StatisticsPeriod) {
        guard period != .custom else { return }
        self.period = period
    }

    func range(now: Date = .now, calendar: Calendar = .current) -> DateInterval {
        let today = calendar.startOfDay(for: now)
        let start: Date
        let lastDay: Date
        switch period {
        case .today: start = today; lastDay = today
        case .week: start = calendar.date(byAdding: .day, value: -6, to: today)!; lastDay = today
        case .month: start = calendar.date(byAdding: .day, value: -29, to: today)!; lastDay = today
        case .custom:
            start = calendar.startOfDay(for: min(applied.start, applied.end))
            lastDay = calendar.startOfDay(for: max(applied.start, applied.end))
        }
        return DateInterval(start: start, end: calendar.date(byAdding: .day, value: 1, to: lastDay)!)
    }
}

enum StatisticsCalendarPreset: String, CaseIterable, Identifiable {
    case thisWeek = "本周", lastWeek = "上周", thisMonth = "本月", lastMonth = "上月"
    var id: Self { self }

    func days(today: Date, calendar: Calendar) -> StatisticsDates {
        let unit: Calendar.Component = self == .thisWeek || self == .lastWeek ? .weekOfYear : .month
        let offset = self == .lastWeek || self == .lastMonth ? -1 : 0
        let reference = calendar.date(byAdding: unit, value: offset, to: today)!
        let interval = calendar.dateInterval(of: unit, for: reference)!
        let lastDay = calendar.date(byAdding: .day, value: -1, to: interval.end)!
        return StatisticsDates(start: interval.start, end: min(lastDay, today))
    }
}

struct StatisticsCalendarDraft {
    let today: Date
    let calendar: Calendar
    private(set) var dates: StatisticsDates
    private(set) var month: Date
    private(set) var anchor: Date?
    private(set) var preset: StatisticsCalendarPreset?

    init(dates: StatisticsDates, now: Date = .now, calendar: Calendar = .current) {
        var calendar = calendar
        calendar.firstWeekday = 2
        self.calendar = calendar
        let today = calendar.startOfDay(for: now)
        self.today = today
        let start = min(calendar.startOfDay(for: dates.start), today)
        let end = min(calendar.startOfDay(for: dates.end), today)
        self.dates = StatisticsDates(start: min(start, end), end: max(start, end))
        month = calendar.dateInterval(of: .month, for: max(start, end))!.start
    }

    var canAdvance: Bool { month < calendar.dateInterval(of: .month, for: today)!.start }

    mutating func moveMonth(_ offset: Int) {
        guard offset < 0 || canAdvance else { return }
        month = calendar.date(byAdding: .month, value: offset, to: month)!
    }

    mutating func selectDay(_ date: Date) {
        let day = calendar.startOfDay(for: date)
        guard day <= today else { return }
        preset = nil
        if let anchor {
            dates = StatisticsDates(start: min(anchor, day), end: max(anchor, day))
            self.anchor = nil
        } else {
            dates = StatisticsDates(start: day, end: day)
            anchor = day
        }
    }

    mutating func selectPreset(_ preset: StatisticsCalendarPreset) {
        dates = preset.days(today: today, calendar: calendar)
        month = calendar.dateInterval(of: .month, for: dates.end)!.start
        anchor = nil
        self.preset = preset
    }

    var monthGrid: [Date?] {
        let firstColumn = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let days = calendar.range(of: .day, in: .month, for: month)!.count
        return Array(repeating: nil, count: firstColumn) + (0..<days).map {
            calendar.date(byAdding: .day, value: $0, to: month).map { calendar.startOfDay(for: $0) }
        }
    }

    var monthTitle: String {
        "\(calendar.component(.year, from: month))年\(calendar.component(.month, from: month))月"
    }

    var rangeTitle: String {
        func dayLabel(_ date: Date) -> String {
            let day = calendar.dateComponents([.year, .month, .day], from: date)
            let year = calendar.isDate(dates.start, equalTo: dates.end, toGranularity: .year) ? "" : "\(day.year!)/"
            return "\(year)\(day.month!)/\(day.day!)"
        }

        let count = calendar.dateComponents([.day], from: dates.start, to: dates.end).day! + 1
        return "\(dayLabel(dates.start)) – \(dayLabel(dates.end)) · 共 \(count) 天"
    }
}

struct StatisticsCalendarEditor: View {
    @Binding var draft: StatisticsCalendarDraft
    let onCancel: () -> Void
    let onApply: () -> Void

    private let pine = StationeryTheme.Scene.focus.accent
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    var body: some View {
        VStack(spacing: 13) {
            HStack(spacing: 7) {
                ForEach(StatisticsCalendarPreset.allCases) { preset in
                    Button { draft.selectPreset(preset) } label: {
                        Text(preset.rawValue).font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity).frame(height: 27)
                    }.buttonStyle(StationeryButtonStyle(fill: draft.preset == preset ? pine : StationeryTheme.card,
                                                       ink: draft.preset == preset ? .white : StationeryTheme.ink,
                                                       radius: 12))
                        .accessibilityAddTraits(draft.preset == preset ? .isSelected : [])
                }
            }
            HStack {
                monthButton(offset: -1, title: "上个月")
                Spacer()
                Text(draft.monthTitle).font(.system(size: 16, weight: .semibold))
                Spacer()
                monthButton(offset: 1, title: "下个月").disabled(!draft.canAdvance)
                    .opacity(draft.canAdvance ? 1 : 0.35)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 3) {
                ForEach(weekdays, id: \.self) { weekday in
                    Text(weekday).font(.system(size: 11, weight: .medium))
                        .foregroundStyle(StationeryTheme.secondary).frame(height: 21)
                        .accessibilityLabel("星期\(weekday)")
                }
                let grid = draft.monthGrid
                ForEach(grid.indices, id: \.self) { index in
                    if let date = grid[index] { dayButton(date) }
                    else { Color.clear.frame(height: 32).accessibilityHidden(true) }
                }
            }
            Divider()
            Text(draft.rangeTitle).font(.system(size: 12, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("statistics.draftRange")
            HStack {
                Spacer()
                Button("取消", action: onCancel).buttonStyle(SettingsActionStyle()).keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("statistics.cancelDates")
                Button("应用", action: onApply).buttonStyle(SettingsActionStyle(primary: true))
                    .accessibilityIdentifier("statistics.applyDates")
            }
        }.padding(16).frame(width: 334)
            .background { StationeryPaper(scene: .idle).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.mediumRadius)) }
            .modifier(StationeryFrame(fill: .clear))
            .padding(4)
    }

    private func monthButton(offset: Int, title: String) -> some View {
        Button { draft.moveMonth(offset) } label: {
            Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 11, weight: .semibold)).frame(width: 27, height: 26)
        }.buttonStyle(StationeryButtonStyle()).accessibilityLabel(title)
    }

    private func dayButton(_ date: Date) -> some View {
        let day = draft.calendar.component(.day, from: date)
        let endpoint = date == draft.dates.start || date == draft.dates.end
        let selected = (draft.dates.start...draft.dates.end).contains(date)
        let future = date > draft.today
        return Button { draft.selectDay(date) } label: {
            Text("\(day)").font(.system(size: 13, weight: endpoint ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(endpoint ? .white : future ? StationeryTheme.secondary.opacity(0.42) : StationeryTheme.ink)
                .frame(maxWidth: .infinity).frame(height: 32)
                .background {
                    if endpoint { RoundedRectangle(cornerRadius: 7).fill(pine) }
                    else if selected { Rectangle().fill(pine.opacity(0.14)) }
                }
                .overlay(alignment: .bottom) {
                    if date == draft.today {
                        Circle().fill(StationeryTheme.stamp).frame(width: 4, height: 4).padding(.bottom, 2)
                    }
                }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(future)
            .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct StatisticsView: View {
    @ObservedObject var pomodoro: PomodoroStore
    @ObservedObject var wellbeing: WellbeingStore
    let onBack: () -> Void
    let onClose: () -> Void
    var returnTitle = "返回专注"
    var initialMetric: StatisticsMetric = .focus
    var initialPeriod: StatisticsPeriod = .today
    @State private var metric: StatisticsMetric = .focus
    @State private var dateFilter = StatisticsDateFilter()
    @State private var showsDates = false
    @State private var expandedRecord: UUID?

    private let pine = StationeryTheme.Scene.focus.accent
    private var period: StatisticsPeriod { dateFilter.period }

    var body: some View {
        GeometryReader { geometry in
            let sidebarWidth = min(240, max(194, geometry.size.width * 0.243))
            HStack(spacing: 0) {
                sidebar.frame(width: sidebarWidth)
                VStack(alignment: .leading, spacing: 0) {
                    header
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            summary.padding(.top, 22)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(chartTitle).font(.system(size: 17, weight: .semibold))
                                Text(metric == .focus ? "分钟" : "次数")
                                    .font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                                distributionChart.frame(height: max(125, min(215, geometry.size.height * 0.21)))
                                Text(chartCaption).font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }.padding(14).modifier(StationeryFrame(radius: StationeryTheme.mediumRadius))
                                .padding(.top, 17)
                            recordsSection.padding(.top, 22).padding(.bottom, 24)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.id("\(metric)-\(period.rawValue)-\(dateFilter.applied.start.timeIntervalSince1970)-\(dateFilter.applied.end.timeIntervalSince1970)")
                        .accessibilityIdentifier("statistics.content")
                }.padding(.horizontal, 28).padding(.top, 43)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .overlay(alignment: .top) {
                Text(AppBrand.wordmark).font(.system(size: 11, weight: .medium))
                    .foregroundStyle(StationeryTheme.secondary).padding(.top, 8)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }.background { StationeryPaper(scene: .idle) }.foregroundStyle(StationeryTheme.ink).ignoresSafeArea()
            .environment(\.colorScheme, .light)
            .onAppear {
                metric = initialMetric
                if initialPeriod == .custom { dateFilter.applyDraft() }
                else { dateFilter.selectPreset(initialPeriod) }
            }
            .onChange(of: showsDates) { visible in if !visible { dateFilter.cancelEditing() } }
            .onChange(of: period) { _ in expandedRecord = nil }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onBack) {
                Label(returnTitle, systemImage: "chevron.left").font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading).padding(.horizontal, 10)
            }.buttonStyle(StationeryButtonStyle()).accessibilityIdentifier("statistics.back")
            Text("数据统计").font(.system(size: 20, weight: .semibold)).padding(.top, 13).padding(.bottom, 4)
            sidebarItem(.focus, title: "专注", detail: "\(focusMinutes) 分钟 · \(completedRounds) 轮", icon: "pawprint.fill", color: pine)
            sidebarItem(.meditation, title: "冥想", detail: "\(meditationDates.count) 次", icon: "leaf", color: pine)
            sidebarItem(.mood, title: "情绪", detail: "\(moods.count) 次", icon: "heart", color: StationeryTheme.stamp)
            Spacer(minLength: 0)
        }.padding(.horizontal, 15).padding(.top, 43)
            .frame(maxHeight: .infinity, alignment: .topLeading)
            .background { StationeryPaper(scene: .focus) }
            .overlay(alignment: .trailing) { Rectangle().fill(StationeryTheme.annotation.opacity(0.4)).frame(width: 1) }
    }

    private func sidebarItem(_ value: StatisticsMetric, title: String, detail: String, icon: String, color: Color) -> some View {
        Button { metric = value; expandedRecord = nil } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 16, weight: .medium)).foregroundStyle(color)
                    .frame(width: 22).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(detail).font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                }
                Spacer(minLength: 0)
            }.padding(.horizontal, 10).frame(height: 52)
        }.buttonStyle(StationeryButtonStyle(fill: metric == value ? StationeryTheme.Scene.focus.paper : StationeryTheme.card,
                                           ink: metric == value ? color : StationeryTheme.ink,
                                           radius: StationeryTheme.mediumRadius))
            .accessibilityLabel("\(title)，\(detail)")
            .accessibilityAddTraits(metric == value ? .isSelected : [])
            .accessibilityIdentifier(value == .focus ? "statistics.focus" : value == .meditation ? "statistics.meditation" : "statistics.mood")
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(metric == .focus ? "专注回顾" : metric == .meditation ? "冥想回顾" : "情绪回顾")
                .font(.system(size: 21, weight: .bold)).fixedSize()
            Spacer(minLength: 4)
            HStack(spacing: 6) {
                ForEach(StatisticsPeriod.allCases) { value in
                    if value == .custom {
                        periodButton(value)
                            .popover(isPresented: $showsDates, arrowEdge: .bottom) {
                                StatisticsCalendarEditor(draft: $dateFilter.editor, onCancel: { showsDates = false }) {
                                    dateFilter.applyDraft()
                                    expandedRecord = nil
                                    showsDates = false
                                }
                            }
                    } else {
                        periodButton(value)
                    }
                }
            }.frame(width: 286)
                .accessibilityElement(children: .contain).accessibilityLabel("时间范围")
        }.frame(height: 31)
    }

    private func periodButton(_ value: StatisticsPeriod) -> some View {
        Button {
            if value == .custom { beginDateEditing() }
            else { showsDates = false; dateFilter.selectPreset(value) }
        } label: {
            HStack(spacing: 4) {
                if value == .custom { Image(systemName: "calendar").accessibilityHidden(true) }
                Text(value.rawValue).fixedSize()
            }.font(.system(size: 12, weight: .medium))
                .frame(maxWidth: .infinity).frame(height: 28)
        }.buttonStyle(StationeryButtonStyle(fill: period == value ? pine : StationeryTheme.card,
                                           ink: period == value ? .white : StationeryTheme.ink))
            .accessibilityAddTraits(period == value ? .isSelected : [])
            .accessibilityIdentifier("statistics.period.\(value.id)")
    }

    private var focusMinutes: String { focusSeconds > 0 && focusSeconds < 60 ? "<1" : "\(Int(focusSeconds / 60))" }
    private var completedRounds: Int { focusRecords.filter(\.completed).count }
    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(rangeTitle).font(.system(size: 14, weight: .medium)).padding(.bottom, 8)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(metric == .focus ? focusMinutes : "\(metric == .meditation ? meditationDates.count : moods.count)")
                    .font(.system(size: 51, weight: .bold, design: .monospaced))
                    .foregroundStyle(chartColor)
                    .accessibilityIdentifier("statistics.total")
                Text(metric == .focus ? "分钟" : "次").font(.system(size: 16, weight: .medium))
            }.frame(height: 56, alignment: .bottomLeading)
            Text(metric == .focus ? "\(completedRounds) 轮完成" : metric == .meditation ? "给自己的每一分钟，都有记录。" : "记下每一种感受，慢慢了解自己。")
                .font(.system(size: 13)).foregroundStyle(StationeryTheme.secondary).padding(.top, 2)
        }
    }

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(recordsTitle).font(.system(size: 17, weight: .semibold))
                Spacer()
                Text(recordsCount).font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
            }
            if metric == .focus && !focusRecords.isEmpty {
                HStack(spacing: 12) {
                    Text("日期").frame(width: 70, alignment: .leading)
                    Text("时间").frame(width: 104, alignment: .leading)
                    Text("内容").frame(maxWidth: .infinity, alignment: .leading)
                    Text("时长").frame(width: 64, alignment: .leading)
                    Color.clear.frame(width: 10, height: 1)
                }.font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary).padding(.horizontal, 3)
            }
            LazyVStack(alignment: .leading, spacing: 7) { recordRows }
        }.padding(13).modifier(StationeryFrame(radius: StationeryTheme.mediumRadius))
    }

    private var distributionChart: some View {
        Chart(samples) { sample in
            BarMark(x: .value("时间", sample.date, unit: chartUnit), y: .value(metric == .focus ? "分钟" : "次数", sample.value), width: .ratio(0.55))
                .foregroundStyle(chartColor.opacity(Calendar.current.isDateInToday(sample.date) ? 1 : 0.48)).cornerRadius(3)
                .annotation(position: .top) {
                    if sample.value > 0 && samples.count <= 31 {
                        Text(sample.value.formatted(.number.precision(.fractionLength(0...1))))
                            .font(.system(size: 10)).foregroundStyle(StationeryTheme.secondary)
                    }
                }
        }
        .chartYScale(domain: 0...chartMaximum)
        .chartXAxis {
            AxisMarks(values: period == .week ? samples.map(\.date) + [range.end] : axisDates) { value in
                AxisValueLabel(centered: period == .week) {
                    if let date = value.as(Date.self), date < range.end { Text(axisLabel(date)).font(.system(size: 10)) }
                }
            }
        }
        .chartYAxis {
            if metric == .focus {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(StationeryTheme.secondary.opacity(0.14))
                    AxisValueLabel().foregroundStyle(StationeryTheme.secondary)
                }
            } else {
                AxisMarks(position: .leading, values: Array(stride(from: 0.0, through: chartMaximum, by: max(1, ceil(chartMaximum / 2))))) {
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(StationeryTheme.secondary.opacity(0.14))
                    AxisValueLabel().foregroundStyle(StationeryTheme.secondary)
                }
            }
        }
        .overlay {
            if samples.allSatisfy({ $0.value == 0 }) {
                Text("这段时间还没有\(metric == .focus ? "专注" : metric == .meditation ? "冥想" : "情绪")记录。")
                    .font(.system(size: 13)).foregroundStyle(StationeryTheme.secondary)
                    .padding(12).background(StationeryTheme.Scene.idle.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
            }
        }
        .accessibilityLabel("\(chartTitle)，\(rangeTitle)")
    }

    @ViewBuilder private var recordRows: some View {
        switch metric {
        case .focus:
            if focusRecords.isEmpty { emptyRecords }
            ForEach(focusRecords.sorted { $0.endedAt > $1.endedAt }) { record in
                Button { expandedRecord = expandedRecord == record.id ? nil : record.id } label: {
                    HStack(spacing: 12) {
                        Text(dateLabel(record.endedAt)).frame(width: 70, alignment: .leading)
                        Text("\(time(record.startedAt))–\(time(record.endedAt))")
                            .monospacedDigit().frame(width: 104, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.task.isEmpty ? record.category : record.task).lineLimit(1)
                            if !record.completed {
                                Text("提前结束").font(.system(size: 10)).foregroundStyle(StationeryTheme.secondary)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Text(duration(record.seconds)).font(.system(size: 12)).frame(width: 64, alignment: .leading)
                        Image(systemName: expandedRecord == record.id ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10)).foregroundStyle(StationeryTheme.secondary).frame(width: 10)
                    }.font(.system(size: 12)).padding(.vertical, 8).padding(.horizontal, 3).contentShape(Rectangle())
                }.buttonStyle(StationeryButtonStyle(fill: expandedRecord == record.id ? StationeryTheme.Scene.focus.paper : StationeryTheme.card))
                    .accessibilityLabel("\(dateLabel(record.endedAt))，\(time(record.startedAt)) 至 \(time(record.endedAt))，\(record.task.isEmpty ? record.category : record.task)，\(duration(record.seconds))\(record.completed ? "" : "，提前结束")，点击查看成果笔记")
                    .accessibilityIdentifier("statistics.record.\(record.id.uuidString)")
                if expandedRecord == record.id {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("开始：\(dateLabel(record.startedAt)) \(time(record.startedAt))　结束：\(dateLabel(record.endedAt)) \(time(record.endedAt))")
                        Text("类别：\(record.category)")
                        Text(record.note.isEmpty ? "还没有成果笔记。" : record.note)
                        if record.estimated { Text("旧记录的时长为估算值。") }
                    }.font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary).padding(.bottom, 12)
                }

            }
        case .meditation:
            if meditationDates.isEmpty { emptyRecords }
            ForEach(meditationRecords.sorted { $0.completedAt > $1.completedAt }) { completion in
                HStack {
                    Label("呼吸放松 · \(completion.durationText)", systemImage: "leaf").font(.system(size: 13))
                    Spacer()
                    Text(recordTime(completion.completedAt)).font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                }.padding(10).background(StationeryTheme.Scene.focus.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
            }
        case .mood:
            if moods.isEmpty { emptyRecords }
            ForEach(moods.sorted { $0.createdAt > $1.createdAt }) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("\(entry.emoji) \(entry.name)").font(.system(size: 14, weight: .medium))
                        Spacer()
                        Text(recordTime(entry.createdAt)).font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                    }
                    if let note = entry.note, !note.isEmpty { Text(note).font(.system(size: 13)).foregroundStyle(StationeryTheme.secondary) }
                }.padding(10).background(StationeryTheme.Scene.done.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
            }
        }
    }
    private var emptyRecords: some View {
        Label("暂无记录，完成后会显示在这里。", systemImage: "book.closed")
            .font(.system(size: 13)).foregroundStyle(StationeryTheme.secondary)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .padding(.horizontal, 10).background(StationeryTheme.Scene.idle.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
    }

    private func beginDateEditing() {
        guard !showsDates else { return }
        dateFilter.openEditor()
        showsDates = true
    }

    private var range: DateInterval { dateFilter.range() }
    private func contains(_ date: Date) -> Bool { date >= range.start && date < range.end }
    private var focusRecords: [FocusRecord] { pomodoro.records.filter { contains($0.endedAt) } }
    private var focusSeconds: Double { focusRecords.reduce(0) { $0 + max(0, $1.seconds) } }
    private var meditationRecords: [MeditationCompletion] { wellbeing.meditationCompletions.filter { contains($0.completedAt) } }
    private var meditationDates: [Date] { meditationRecords.map(\.completedAt) }
    private var moods: [MoodEntry] { wellbeing.moodEntries.filter { contains($0.createdAt) } }
    private var samples: [StatisticsSample] {
        let values: [(Date, Double)]
        switch metric {
        case .focus: values = focusRecords.map { ($0.endedAt, max(0, $0.seconds) / 60) }
        case .meditation: values = meditationDates.map { ($0, 1) }
        case .mood: values = moods.map { ($0.createdAt, 1) }
        }
        return statisticsSamples(values: values, range: range, hourly: period == .today)
    }
    private var chartTitle: String { metric == .focus ? (period == .today ? "专注分布" : "专注趋势") : metric == .meditation ? "冥想趋势" : "情绪记录趋势" }
    private var chartUnit: Calendar.Component { period == .today ? .hour : range.duration > 62 * 86400 ? .month : .day }
    private var chartMaximum: Double {
        let maximum = (samples.map(\.value).max() ?? 0) * 1.2
        let step: Double = maximum <= 5 ? 1 : maximum <= 30 ? 5 : 25
        return max(1, metric == .focus ? ceil(maximum / step) * step : ceil(maximum))
    }
    private var chartColor: Color { metric == .mood ? StationeryTheme.stamp : pine }
    private var axisDates: [Date] {
        let stride = max(1, samples.count / (period == .today ? 6 : 5))
        return samples.enumerated().compactMap { $0.offset.isMultiple(of: stride) ? $0.element.date : nil }
    }
    private var chartCaption: String { metric == .focus ? "按结束时间归类，含提前结束的有效专注时长。" : "按记录时间统计，空白日期为 0。" }
    private var recordsTitle: String { metric == .focus ? "专注记录" : metric == .meditation ? "冥想记录" : "情绪记录" }
    private var recordsCount: String { "共 \(metric == .focus ? focusRecords.count : metric == .meditation ? meditationDates.count : moods.count) 条" }
    private var rangeTitle: String { period == .today ? "\(dateLabel(range.start))  今天" : "\(dateLabel(range.start)) 至 \(dateLabel(range.end.addingTimeInterval(-1)))" }
    private func dateLabel(_ date: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "zh_CN"); f.dateFormat = "M月d日"; return f.string(from: date) }
    private func time(_ date: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: date) }
    private func recordTime(_ date: Date) -> String { period == .today ? time(date) : "\(dateLabel(date)) \(time(date))" }
    private func axisLabel(_ date: Date) -> String { let f = DateFormatter(); f.dateFormat = period == .today ? "H" : range.duration > 62 * 86400 ? "yy/M" : "M/d"; return f.string(from: date) }
    private func duration(_ seconds: Double) -> String { seconds > 0 && seconds < 60 ? "不足 1 分钟" : "\(Int(seconds / 60)) 分钟" }
}
