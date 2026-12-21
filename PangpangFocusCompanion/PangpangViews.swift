import AppKit
import SwiftUI

enum PangpangPalette {
    static let petBackground = Color(red: 0.66, green: 0.83, blue: 0.94)
    static let petEdge = Color(red: 0.48, green: 0.69, blue: 0.83)
    static let blush = Color(red: 1.0, green: 0.78, blue: 0.83)
    static let ink = Color(red: 0.20, green: 0.24, blue: 0.31)
}

struct PangpangPanelBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 26, style: .circular)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.98, green: 0.99, blue: 1.0),
                        Color(red: 0.91, green: 0.96, blue: 0.99),
                        Color(red: 1.0, green: 0.94, blue: 0.96)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }
}

private struct PangpangCardBackground: View {
    let tint: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 17, style: .continuous)
            .fill(LinearGradient(colors: [.white.opacity(0.80), tint.opacity(0.15)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(.white.opacity(0.75), lineWidth: 1))
    }
}

enum PetActivity {
    case focus
    case rest
    case paused
    case guarding
}

private struct PetStripView: View {
    let activity: PetActivity?

    var body: some View {
        HStack(spacing: 3) {
            ZStack(alignment: .bottomTrailing) {
                StationeryCat(name: "avatar").frame(width: 56, height: 56).padding(5)
                    .background(.white, in: RoundedRectangle(cornerRadius: StationeryTheme.largeRadius))
                    .modifier(StationeryFrame(radius: StationeryTheme.largeRadius))
                Circle().fill(activity == nil ? StationeryTheme.annotation : StationeryTheme.Scene.focus.accent)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 2)).padding(2)
            }.frame(width: 86, height: 86)
            if let activity {
                Text(activity.label).font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(StationeryTheme.Scene.focus.accent).padding(.horizontal, 7).frame(height: 24)
                    .modifier(StationeryFrame(fill: StationeryTheme.Scene.focus.paper, radius: StationeryTheme.smallRadius))
            }
        }.frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
    }
}

private extension PetActivity {
    var label: String {
        switch self {
        case .focus: return "专注"
        case .rest: return "休息"
        case .paused: return "已暂停"
        case .guarding: return "专注守护"
        }
    }
}

struct PetQuickPanel: View {
    static let panelSize = NSSize(width: 258, height: 310)
    @ObservedObject var store: PomodoroStore
    @ObservedObject var wellbeing: WellbeingStore
    let onFocus: () -> Void
    let onMood: () -> Void
    let onMeditation: () -> Void
    let onOpen: () -> Void
    let onHide: () -> Void
    let onClose: () -> Void

    private var focusTitle: String {
        switch store.phase {
        case .focus: return "暂停专注"
        case .paused: return store.isRestSession ? "继续休息" : "继续专注"
        case .completed: return "查看收获"
        case .shortBreak, .longBreak: return "查看休息计时"
        case .idle, .readyForFocus: return "开始专注"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                StationeryCat(name: "avatar").frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text(AppBrand.wordmark).font(.system(size: 14, weight: .semibold))
                    Text(store.phaseTitle).font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).frame(width: 25, height: 25)
                }.buttonStyle(StationeryButtonStyle()).keyboardShortcut(.cancelAction)
                    .accessibilityLabel("关闭快捷盘")
            }.padding(.bottom, 4)
            row(focusTitle, icon: store.phase == .focus ? "pause" : "timer", id: "pet.focus", action: onFocus)
            row("快速记录心情", icon: "heart", id: "pet.mood", action: onMood)
            row("呼吸放松", icon: "wind", id: "pet.meditation", action: onMeditation)
                .disabled(!wellbeing.canStartMeditation).help(wellbeing.canStartMeditation ? "呼吸放松" : "结束专注后可以开始冥想")
            row("打开主窗", icon: "macwindow", id: "pet.open", action: onOpen)
            row("隐藏桌宠", icon: "eye.slash", id: "pet.hide", action: onHide)
        }.foregroundStyle(StationeryTheme.ink).padding(12)
            .background { StationeryPaper(scene: .idle).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.largeRadius)) }
            .modifier(StationeryFrame(radius: StationeryTheme.largeRadius)).padding(6)
    }

    private func row(_ title: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 10).frame(maxWidth: .infinity, alignment: .leading).frame(height: 33)
        }.buttonStyle(StationeryButtonStyle()).accessibilityIdentifier(id)
    }
}

final class PetContentView: NSView {
    init(frame frameRect: NSRect, activity: PetActivity?, onTap: @escaping () -> Void, onMenu: @escaping () -> Void, onDragChanged: @escaping () -> Void, onDragEnded: @escaping () -> Void) {
        super.init(frame: frameRect)
        let button = PetButton(frame: NSRect(x: 0, y: 0, width: 86, height: 86))
        button.autoresizingMask = [.height]
        button.onTap = onTap
        button.onMenu = onMenu
        button.setAccessibilityValue(activity?.label ?? "未开始")
        button.onDragChanged = onDragChanged
        button.onDragEnded = onDragEnded
        addSubview(button)

        // Draw the paper avatar above the interaction layer, while passing all
        // pointer events through to the pet button underneath.
        let visual = PassthroughHostingView(rootView: PetStripView(activity: activity))
        visual.frame = bounds
        visual.autoresizingMask = [.width, .height]
        addSubview(visual)
    }

    required init?(coder: NSCoder) { nil }
}

private final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class PetButton: NSButton {
    var onTap: (() -> Void)?
    var onMenu: (() -> Void)?
    var onDragChanged: (() -> Void)?
    var onDragEnded: (() -> Void)?
    private var mouseDownLocation: NSPoint?
    private var windowOriginAtMouseDown: NSPoint?
    private var isDragging = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        title = ""
        isBordered = false
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setAccessibilityLabel(AppBrand.name)
        target = self
        action = #selector(pressed)
    }

    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func pressed() { onTap?() }
    override func accessibilityPerformPress() -> Bool {
        onTap?()
        return true
    }

    override func rightMouseDown(with event: NSEvent) { onMenu?() }

    override func accessibilityPerformShowMenu() -> Bool {
        guard let onMenu else { return false }
        onMenu()
        return true
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) { onMenu?(); return }
        mouseDownLocation = NSEvent.mouseLocation
        windowOriginAtMouseDown = window?.frame.origin
        isDragging = false
        highlight(true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let startMouse = mouseDownLocation, let startOrigin = windowOriginAtMouseDown, let window else { return }
        let mouse = NSEvent.mouseLocation
        let delta = NSSize(width: mouse.x - startMouse.x, height: mouse.y - startMouse.y)
        guard abs(delta.width) > 4 || abs(delta.height) > 4 else { return }
        isDragging = true
        highlight(false)
        window.setFrameOrigin(NSPoint(x: startOrigin.x + delta.width, y: startOrigin.y + delta.height))
        onDragChanged?()
    }

    override func mouseUp(with event: NSEvent) {
        guard mouseDownLocation != nil else { return }
        highlight(false)
        defer { mouseDownLocation = nil; windowOriginAtMouseDown = nil; isDragging = false }
        if isDragging { onDragEnded?() } else { onTap?() }
    }
}

enum ToolboxTool { case home, pomodoro, meditation, mood, appBlocker }

struct ToolboxView: View {
    @ObservedObject var pomodoro: PomodoroStore
    @ObservedObject var wellbeing: WellbeingStore
    @ObservedObject var appBlocker: AppBlockerStore
    @State private var selectedTool: ToolboxTool
    @State private var draftMeditationTime = Date()
    @State private var duplicateMeditationTime: MeditationTime?
    @State private var savedMoodName: String?
    @State private var selectedMood: MoodOption?
    @State private var moodNote = ""
    let onToolChanged: (ToolboxTool) -> Void
    let onShowStatistics: () -> Void
    let onClose: () -> Void

    init(pomodoro: PomodoroStore, wellbeing: WellbeingStore, appBlocker: AppBlockerStore, initialTool: ToolboxTool, onToolChanged: @escaping (ToolboxTool) -> Void, onShowStatistics: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.pomodoro = pomodoro
        self.wellbeing = wellbeing
        self.appBlocker = appBlocker
        _selectedTool = State(initialValue: initialTool)
        self.onToolChanged = onToolChanged
        self.onShowStatistics = onShowStatistics
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            StationeryPaper(scene: .idle).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.largeRadius))
                .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
                .padding(.horizontal, 10)
                .padding(.top, 10)
                .padding(.bottom, 18)
            VStack(alignment: .leading, spacing: selectedTool == .home ? 11 : 15) {
                HStack(spacing: 9) {
                    if selectedTool != .home {
                        Button { select(.home) } label: { Image(systemName: "chevron.left") }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(PangpangPalette.petEdge)
                            .frame(width: 26, height: 26)
                            .background(.white.opacity(0.68), in: Circle())
                    }
                    Text(title).font(.system(size: 17, weight: .bold, design: .rounded))
                    Spacer()
                    Button(action: onClose) { Image(systemName: "xmark") }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(.white.opacity(0.46), in: Circle())
                }
                Group {
                    switch selectedTool {
                    case .home: home
                    case .pomodoro: pomodoroDetail
                    case .meditation: meditationDetail
                    case .mood: moodDetail
                    case .appBlocker: appBlockerDetail
                    }
                }
            }
            .padding(.horizontal, 33)
            .padding(.top, selectedTool == .home ? 27 : 33)
            .padding(.bottom, selectedTool == .home ? 29 : 41)
        }
        .frame(width: 390, height: 510, alignment: .topLeading)
    }

    private var title: String {
        switch selectedTool {
        case .home: return AppBrand.wordmark
        case .pomodoro: return "番茄钟"
        case .meditation: return "呼吸放松"
        case .mood: return "1 分钟情绪记录"
        case .appBlocker: return "App 管控"
        }
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    TodayHarvestView(store: pomodoro)
                    statusCard
                    HStack(spacing: 9) {
                        quickAction(icon: "play.fill", title: "专注", tint: .red) { select(.pomodoro) }
                        quickAction(icon: "wind", title: "冥想", tint: .blue) { wellbeing.startMeditation(); select(.meditation) }
                        quickAction(icon: "face.smiling", title: "记录", tint: .orange) { select(.mood) }
                    }
                    VStack(spacing: 0) {
                        toolRow(icon: "timer", title: "番茄钟", detail: "今天 \(pomodoro.focusCountToday) 轮", tint: .red) { select(.pomodoro) }
                        Divider().padding(.leading, 43)
                        toolRow(icon: "wind", title: "呼吸放松", detail: "今天 \(wellbeing.meditationCountToday) 次", tint: .blue) { select(.meditation) }
                        Divider().padding(.leading, 43)
                        toolRow(icon: "face.smiling", title: "情绪记录", detail: wellbeing.moodCountToday() == 0 ? "今天还没有记录" : "今天 \(wellbeing.moodCountToday()) 条", tint: .orange) { select(.mood) }
                        Divider().padding(.leading, 43)
                        toolRow(icon: appBlocker.isEnabled ? "lock.fill" : "lock.open", title: "App 管控", detail: appBlocker.statusText, tint: .purple) { select(.appBlocker) }
                    }
                    .background(PangpangCardBackground(tint: PangpangPalette.petBackground))
                }
            }
            Button(action: onShowStatistics) {
                Label("数据详情", systemImage: "chart.xyaxis.line")
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            Text("数据仅保存在这台 Mac 上。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }

    private var statusCard: some View {
        HStack(spacing: 12) {
            Image(systemName: pomodoro.canPause ? "timer" : "sparkles")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(pomodoro.canPause ? .red : .secondary)
                .frame(width: 36, height: 36)
                .background((pomodoro.canPause ? Color.red : Color.secondary).opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(ongoingTitle)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                if let remaining = pomodoro.remainingText() {
                    StationeryTimer(text: "剩余 \(remaining)", size: 11).foregroundStyle(.secondary)
                } else {
                    Text("\(AppBrand.name) 不会催你，只会记得。")
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            if pomodoro.canPause {
                Button {
                    pomodoro.togglePause()
                } label: {
                    Image(systemName: pomodoro.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 34, height: 34)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(PangpangPalette.petEdge)
                .background(.white.opacity(0.68), in: Circle())
                .overlay(Circle().strokeBorder(PangpangPalette.petEdge.opacity(0.24), lineWidth: 1))
                .accessibilityLabel(pomodoro.isPaused ? "继续计时" : "暂停计时")
                .help(pomodoro.isPaused ? "继续计时" : "暂停计时")
            }
        }
        .padding(11)
        .background(PangpangCardBackground(tint: pomodoro.canPause ? .red : PangpangPalette.petBackground))
    }

    private var ongoingTitle: String {
        switch pomodoro.phase {
        case .focus: return "专注中"
        case .shortBreak: return "休息中"
        case .longBreak: return "长休息中"
        case .paused: return "已暂停"
        default: return "现在，照顾一下自己。"
        }
    }

    private func quickAction(icon: String, title: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
                Text(title).font(.system(size: 11, weight: .medium)).foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 8)
            .background(PangpangCardBackground(tint: tint))
        }
        .buttonStyle(.plain)
    }

    private var pomodoroDetail: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(pomodoro.phaseTitle).font(.system(size: 28, weight: .bold, design: .rounded))
            if let remaining = pomodoro.remainingText() {
                StationeryTimer(text: remaining, size: 42).foregroundStyle(.primary)
            } else {
                Text("\(pomodoro.settings.focusMinutes) 分钟专注 · \(pomodoro.settings.shortBreakMinutes) 分钟休息 · 第 \(pomodoro.settings.longBreakInterval) 轮后 \(pomodoro.settings.longBreakMinutes) 分钟").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            HStack(spacing: 9) {
                Button(pomodoro.primaryActionTitle) { if pomodoro.phase == .idle || pomodoro.phase == .readyForFocus { pomodoro.startFocus() } }
                    .buttonStyle(.borderedProminent).tint(Color(red: 0.76, green: 0.31, blue: 0.27))
                    .disabled(pomodoro.phase != .idle && pomodoro.phase != .readyForFocus)
                if pomodoro.canPause { Button(pomodoro.isPaused ? "继续" : "暂停") { pomodoro.togglePause() }.buttonStyle(.bordered) }
                if pomodoro.isPausedFocus {
                    Button("放弃本轮…") { pomodoro.requestPausedFocusAbandonment(in: NSApp.keyWindow) }.buttonStyle(.bordered)
                } else if pomodoro.phase == .focus {
                    HoldToAbandon(action: pomodoro.endCurrentSession).frame(width: 132, height: 35)
                } else if pomodoro.isRestSession {
                    Button("结束休息") { pomodoro.resetToReady() }.buttonStyle(.bordered)
                }
            }
            Divider()
            statsLink(todayText: "今天已完成 \(pomodoro.focusCountToday) 轮")
            Spacer()
        }
    }

    private var meditationDetail: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(wellbeing.isMeditating ? "慢慢呼吸。" : "给自己一分钟。")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                if let remaining = wellbeing.meditationRemainingText {
                    StationeryTimer(text: "剩余 \(remaining)", size: 12).foregroundStyle(.secondary)
                } else {
                    Text("随时可以开始").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                }
                StationeryBreathingRing(start: wellbeing.meditationStartDate, end: wellbeing.meditationEndDate, diameter: 126)
                Button(wellbeing.isMeditating ? "重新开始" : "开始 呼吸放松") { wellbeing.startMeditation() }
                    .buttonStyle(.borderedProminent).tint(.blue)
                    .help(wellbeing.isMeditating ? "按已选时长重新计时" : "开始 呼吸放松")
                Divider()
                statsLink(todayText: "今天完成 \(wellbeing.meditationCountToday) 次")
                Divider()
                Text("每日提醒").font(.system(size: 13, weight: .semibold))
                ForEach(wellbeing.meditationTimes) { time in
                    HStack {
                        Text(time.displayText).font(.system(size: 13))
                        Spacer()
                        Button(role: .destructive) { wellbeing.removeMeditationTime(time) } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain)
                    }
                }
                HStack {
                    DatePicker("添加时间", selection: $draftMeditationTime, displayedComponents: .hourAndMinute).labelsHidden()
                    Button("添加") {
                        let components = Calendar.current.dateComponents([.hour, .minute], from: draftMeditationTime)
                        guard let hour = components.hour, let minute = components.minute else { return }
                        duplicateMeditationTime = wellbeing.addMeditationTime(hour: hour, minute: minute)
                            ? nil : MeditationTime(hour: hour, minute: minute)
                    }.buttonStyle(.bordered)
                }.onChange(of: draftMeditationTime) { _ in duplicateMeditationTime = nil }
                if let duplicateMeditationTime, wellbeing.meditationTimes.contains(duplicateMeditationTime) {
                    Text("\(duplicateMeditationTime.clockText) 已在提醒列表中").foregroundStyle(StationeryTheme.stamp)
                }
            }
        }
    }

    private var moodDetail: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 13) {
                Text(savedMoodName.map { "已记下：\($0)" } ?? "此刻感觉怎么样？")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                ForEach(MoodOption.all) { option in
                    Button {
                        selectedMood = option
                    } label: {
                        VStack(spacing: 4) {
                            Text(option.emoji).font(.system(size: 24))
                            Text(option.name).font(.system(size: 10))
                        }
                        .frame(width: 54, height: 60)
                        .background(selectedMood?.id == option.id ? Color.orange.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 10))
                    }.buttonStyle(.bordered)
                }
                    }
                }
                ZStack(alignment: .topLeading) {
                    if moodNote.isEmpty {
                        Text("想补充一点什么吗？（选填）")
                            .font(.system(size: 12)).foregroundStyle(.tertiary).padding(.horizontal, 5).padding(.vertical, 8)
                    }
                    TextEditor(text: $moodNote)
                        .font(.system(size: 13))
                        .scrollContentBackground(.hidden)

                }
                .frame(height: 72)
                .padding(6)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                HStack {
                    let excess = moodNote.count - WellbeingStore.moodNoteLimit
                    Text(excess > 0 ? "超出 \(excess) 字，请精简后再保存" : "\(moodNote.count) / \(WellbeingStore.moodNoteLimit)")
                        .font(.system(size: 11)).foregroundStyle(excess > 0 ? StationeryTheme.stamp : StationeryTheme.secondary)
                    Spacer()
                    Button("保存记录") {
                        let mood = selectedMood ?? MoodOption(emoji: "📝", name: "随手记")
                        guard wellbeing.recordMood(emoji: mood.emoji, name: mood.name, note: moodNote) else { return }
                        savedMoodName = mood.name
                        moodNote = ""
                        self.selectedMood = nil
                    }
                    .buttonStyle(.borderedProminent).tint(.orange)
                    .disabled(excess > 0 || (selectedMood == nil && moodNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                }
                Divider()
                statsLink(todayText: "今天已记录 \(wellbeing.moodCountToday()) 次 · 仅本地保存")
                if let last = wellbeing.moodEntries.first {
                    Text("最近一次：\(last.emoji) \(last.name)\(last.note.map { " · \($0)" } ?? "")")
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
    }

    private var appBlockerDetail: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 12) {
                Image(systemName: appBlocker.isEnabled ? "lock.fill" : "lock.open")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.purple)
                    .frame(width: 40, height: 40)
                    .background(Color.purple.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(appBlocker.isBlockingNow ? "\(AppBrand.name) 正在守护" : appBlocker.isEnabled ? "已开启，等待专注" : "需要时再打开")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("打开黑名单 App 时，会立刻隐藏并带你回来。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("App 管控", isOn: Binding(
                    get: { appBlocker.isEnabled },
                    set: { appBlocker.setEnabled($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(.purple)
            }
            .padding(13)
            .background(PangpangCardBackground(tint: .purple))

            HStack {
                Text("黑名单")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Spacer()
                Button {
                    appBlocker.chooseApplications()
                } label: {
                    Label("添加 App", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if appBlocker.blockedApplications.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 25, weight: .medium))
                        .foregroundStyle(Color.purple.opacity(0.55))
                    Text("还没有黑名单")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                    Text("把容易让你分心的 App 放进来。")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
                .background(PangpangCardBackground(tint: .purple))
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(appBlocker.blockedApplications) { application in
                            HStack(spacing: 11) {
                                Image(nsImage: appBlocker.icon(for: application))
                                    .resizable().scaledToFit().frame(width: 30, height: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(application.name)
                                        .font(.system(size: 13, weight: .semibold))
                                    Text(application.bundleIdentifier)
                                        .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    appBlocker.remove(application)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .font(.system(size: 15))
                                }
                                .buttonStyle(.plain)
                                .help("移出黑名单")
                            }
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            if application.id != appBlocker.blockedApplications.last?.id {
                                Divider().padding(.leading, 53)
                            }
                        }
                    }
                }
                .frame(maxHeight: 220)
                .background(PangpangCardBackground(tint: .purple))
            }

            Text("开关可独立设置，仅在专注计时中生效；休息和暂停期间自动放行。不会强制退出或删除数据。")
                .font(.system(size: 10.5)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var meditationSummary: String {
        if wellbeing.isMeditating { return wellbeing.meditationRemainingText ?? "进行中" }
        return wellbeing.meditationTimes.map(\.displayText).joined(separator: " · ")
    }

    private func statsLink(todayText: String) -> some View {
        HStack {
            Text(todayText).font(.system(size: 12)).foregroundStyle(.secondary)
            Spacer()
            Button("数据详情", action: onShowStatistics)
                .buttonStyle(.borderless)
                .font(.system(size: 11, weight: .medium))
        }
    }

    private func toolRow(icon: String, title: String, detail: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(tint).frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(ResponsiveRowButtonStyle())
    }

    private func select(_ tool: ToolboxTool) {
        selectedTool = tool
        onToolChanged(tool)
    }
}

struct StationeryBreathingRing: View {
    let start: Date?
    let end: Date?
    var diameter: CGFloat = 242
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let pine = StationeryTheme.Scene.focus.accent

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / (reduceMotion ? 1 : 30), paused: end == nil)) { timeline in
            let elapsed = start.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 0
            let duration = max(1, end?.timeIntervalSince(start ?? timeline.date) ?? 1)
            let progress = end == nil ? 0 : min(elapsed / duration, 1)
            let phase = elapsed.truncatingRemainder(dividingBy: 8)
            let animatesBreath = end != nil && !reduceMotion
            let wave = (1 - cos(phase * .pi / 4)) / 2
            let rippleScale = animatesBreath ? 0.72 + (1.22 - 0.72) * wave : 1
            let rippleOpacity = animatesBreath ? 0.14 + (0.38 - 0.14) * wave : 0.24
            let avatarScale = animatesBreath ? 0.88 + (1.10 - 0.88) * wave : 1
            let cue = end == nil ? "跟着 Pang，慢慢呼吸" : (phase < 4 ? "慢慢吸气" : "缓缓呼气")
            VStack(spacing: 10) {
                ZStack {
                    ticks
                    Circle().strokeBorder(pine.opacity(0.14), lineWidth: 1).padding(diameter * 0.047)
                    Circle().trim(from: 0, to: progress)
                        .stroke(pine, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(diameter * 0.052)
                    ripple(ratio: 0.74, fill: StationeryTheme.Scene.focus.dots, scale: rippleScale, opacity: rippleOpacity)
                    ripple(ratio: 0.63, fill: StationeryTheme.card, scale: rippleScale, opacity: rippleOpacity)
                    ripple(ratio: 0.54, fill: StationeryTheme.color(0xAEC5B7), scale: rippleScale, opacity: rippleOpacity)
                    StationeryCat(name: "avatar")
                        .frame(width: diameter * 0.37, height: diameter * 0.37)
                        .padding(diameter * 0.034)
                        .background(StationeryTheme.card, in: Circle())
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(pine.opacity(0.43), lineWidth: 1))
                        .shadow(color: pine.opacity(0.16), radius: 0, x: 1, y: 2)
                        .scaleEffect(avatarScale)
                }.frame(width: diameter, height: diameter).accessibilityHidden(true)
                Text(cue).font(.system(size: 15, weight: .medium)).foregroundStyle(pine)
            }
        }
    }

    private var ticks: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = size.width / 2 - 1
            for tick in 0..<60 {
                let angle = Double(tick) * .pi / 30 - .pi / 2
                let inner = radius - (tick.isMultiple(of: 5) ? 7 : 3)
                var mark = Path()
                mark.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                mark.addLine(to: CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius))
                context.stroke(mark, with: .color(pine.opacity(tick.isMultiple(of: 5) ? 0.56 : 0.29)), lineWidth: 1)
            }
        }
    }

    private func ripple(ratio: CGFloat, fill: Color, scale: CGFloat, opacity: Double) -> some View {
        Circle().fill(fill).overlay(Circle().strokeBorder(pine, lineWidth: 1))
            .frame(width: diameter * ratio, height: diameter * ratio)
            .scaleEffect(scale)
            .opacity(opacity)
    }
}

private struct ResponsiveRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.primary.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 11))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

private struct MoodOption: Identifiable {
    let emoji: String
    let name: String
    var id: String { name }
    static let all = [
        MoodOption(emoji: "🙂", name: "平静"),
        MoodOption(emoji: "😊", name: "轻松"),
        MoodOption(emoji: "😐", name: "一般"),
        MoodOption(emoji: "😟", name: "低落"),
        MoodOption(emoji: "😤", name: "烦躁")
    ]
}

struct QueuedBubbleView: View {
    @ObservedObject var queue: BubbleQueue
    let finish: (UUID, Bool) -> Void

    var body: some View {
        if let entry = queue.current {
            BubbleView(message: entry.message, pendingCount: queue.pendingCount,
                       onAction: { finish(entry.id, true) }, onDismiss: { finish(entry.id, false) })
                .id(entry.id)
        }
    }
}

struct BubbleView: View {
    static let panelSize = NSSize(width: 368, height: 196)
    let message: BubbleMessage
    var pendingCount = 0
    let onAction: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: message.symbol).font(.system(size: 23, weight: .medium))
                    .foregroundStyle(StationeryTheme.Scene.focus.accent).frame(width: 32).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    Text(message.text).font(.system(size: 17, weight: .semibold)).lineLimit(2)
                    Text(message.detail).font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true).lineLimit(3)
                }
                Spacer(minLength: 0)
                Button(action: onDismiss) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).frame(width: 24, height: 24)
                }.buttonStyle(StationeryButtonStyle()).accessibilityLabel("关闭提示")
            }
            Spacer(minLength: 0)
            HStack(spacing: 9) {
                if pendingCount > 0 {
                    Button(action: onDismiss) {
                        Text("下一条 · \(pendingCount)").font(.system(size: 12, weight: .medium))
                            .padding(.horizontal, 8).frame(height: 30)
                    }.buttonStyle(StationeryButtonStyle()).accessibilityIdentifier("bubble.next")
                } else if let title = message.secondaryTitle {
                    Button(title, action: onDismiss).buttonStyle(SettingsActionStyle())
                }
                Spacer(minLength: 0)
                Button(message.actionTitle, action: onAction).buttonStyle(SettingsActionStyle(primary: true))
            }
        }
        .padding(15).frame(width: 352, height: 180, alignment: .topLeading)
        .foregroundStyle(StationeryTheme.ink)
        .background { StationeryPaper(scene: .idle).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.largeRadius)) }
        .modifier(StationeryFrame(radius: StationeryTheme.largeRadius))
        .padding(8)
    }
}
