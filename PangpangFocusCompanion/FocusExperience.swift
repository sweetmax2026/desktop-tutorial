import SwiftUI

struct FocusCat: View {
    var size: CGFloat = 48
    var asset: String = "pangpang-head-v1"
    var body: some View {
        Group {
            if let url = Bundle.main.url(forResource: asset, withExtension: "png"), let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit()
            } else { Image(systemName: "cat.fill").resizable().scaledToFit() }
        }.frame(width: size, height: size)
    }
}

// Compatibility wrapper for existing routes. There is no separate immersive mode.
struct FocusExperienceView: View {
    @ObservedObject var store: PomodoroStore
    var appBlocker: AppBlockerStore
    let onBack: () -> Void
    let onClose: () -> Void
    let onHistory: () -> Void
    var editLatestNote = false
    var body: some View {
        FocusFlowScreen(store: store, appBlocker: appBlocker,
            onTool: { _ in onBack() }, onHistory: onHistory, editLatestNote: editLatestNote)
    }
}

struct CompactFocusCard: View {
    @ObservedObject var store: PomodoroStore
    let onOpen: () -> Void
    let onHide: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func illustration(for phase: PomodoroPhase) -> StationeryTheme.Scene {
        switch phase {
        case .focus: return .focus
        case .paused, .readyForFocus, .idle: return .idle
        case .shortBreak, .longBreak: return .rest
        case .completed: return .done
        }
    }

    var body: some View {
        let scene = StationeryTheme.Scene(phase: store.phase, isRestSession: store.isRestSession)
        let illustration = Self.illustration(for: store.phase)
        HStack(spacing: 10) {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    ZStack {
                        StationeryCat(name: illustration.rawValue)
                            .id(illustration)
                            .transition(reduceMotion ? .identity : .opacity)
                    }.frame(width: 66, height: 66)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: illustration)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.phaseTitle).font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StationeryTheme.secondary).lineLimit(1)
                        if let remaining = store.remainingText() {
                            StationeryTimer(text: remaining, size: 24).foregroundStyle(scene.accent)
                        } else {
                            Text(store.phase == .completed ? "查看收获" : "准备下一轮")
                                .font(.system(size: 15, weight: .semibold)).foregroundStyle(scene.accent)
                        }
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help("打开专注").accessibilityIdentifier("mini.open")
            Button(action: onHide) {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                    .frame(width: 28, height: 28)
            }.buttonStyle(StationeryButtonStyle())
                .help("本轮收起计时卡").accessibilityLabel("收起计时卡").accessibilityIdentifier("mini.close")
        }
        .padding(.horizontal, 13)
        .frame(width: 252, height: 80)
        .background { StationeryPaper(scene: scene).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.largeRadius)) }
        .modifier(StationeryFrame(radius: StationeryTheme.largeRadius))
        .frame(width: 264, height: 92)
    }
}

struct FocusFlowScreen: View {
    @ObservedObject var store: PomodoroStore
    @ObservedObject var appBlocker: AppBlockerStore
    let onTool: (ToolboxTool) -> Void
    let onHistory: () -> Void
    var editLatestNote = false
    var entryDuration: TimeInterval = 0.35

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsSettings = false
    @State private var showsNote = false
    @State private var note = ""
    @State private var noteRecordID: UUID?
    @State private var showsAbandonedFeedback = false

    private var scene: StationeryTheme.Scene {
        .init(phase: store.phase, isRestSession: store.isRestSession)
    }

    private var timerText: String {
        if scene == .done { return "+\(Int((store.completionRecord?.seconds ?? 0) / 60))m" }
        return store.remainingText() ?? store.configuredFocusText
    }

    var body: some View {
        Group {
            if showsSettings {
                FocusSettingsView(store: store, appBlocker: appBlocker) { showsSettings = false }
            } else {
                flow
            }
        }
        .onAppear { if editLatestNote { openNote() } }
        .onChange(of: store.phase) { _ in
            showsNote = false
            if store.phase == .focus {
                showsSettings = false
                showsAbandonedFeedback = false
            }
        }
        .task(id: store.lastAbandonedRecordID) {
            showsAbandonedFeedback = store.lastAbandonedRecordID != nil && store.phase == .idle
            guard showsAbandonedFeedback else { return }
            do { try await Task.sleep(nanoseconds: 6_000_000_000) } catch { return }
            showsAbandonedFeedback = false
        }
    }

    private var flow: some View {
        GeometryReader { geometry in
            let width = min(geometry.size.width - 80, 950)
            let heroHeight = min(geometry.size.height - 232, 450)
            VStack(spacing: 0) {
                header
                Spacer(minLength: 0)
                HStack(spacing: 32) {
                    VStack(alignment: .leading, spacing: 13) {
                        StationeryTimer(text: timerText, size: width > 810 ? 90 : 76)
                            .foregroundStyle(scene.accent)
                            .accessibilityLabel(timerLabel)
                            .accessibilityValue(scene == .done ? timerText.replacingOccurrences(of: "m", with: " 分钟") : timerText)
                            .accessibilityIdentifier(scene == .done ? "focus.reward" : (store.hasActiveSession ? "focus.countdown" : "focus.duration"))
                        phaseControls.frame(minHeight: 141, alignment: .topLeading)
                    }
                    .frame(width: (width - 32) * 0.51, alignment: .leading)
                    illustration
                }
                .frame(height: heroHeight)
                .zIndex(1)
                Spacer(minLength: 0)
                footer
            }
            .foregroundStyle(StationeryTheme.ink)
            .frame(width: width)
            .padding(.top, 46)
            .padding(.bottom, 26)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background {
            ZStack {
                StationeryPaper(scene: scene).id(scene).transition(.opacity)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: entryDuration), value: scene)
            .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }

    private var timerLabel: String {
        if store.isPaused { return "暂停时剩余时间" }
        switch scene {
        case .idle: return "专注时长"
        case .focus: return "剩余专注时间"
        case .done: return "本轮专注时长"
        case .rest: return "剩余休息时间"
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(AppBrand.wordmark).font(.system(size: 15, weight: .semibold))
            Text("·").foregroundStyle(StationeryTheme.annotation)
            Text(store.phase == .idle ? "准备专注" : store.phaseTitle)
                .font(.system(size: 14, weight: .medium)).foregroundStyle(scene.accent)
            Spacer()
            Label(appBlocker.headerStatusText, systemImage: appBlocker.isEnabled ? "checkmark.shield" : "shield")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(appBlocker.isBlockingNow ? scene.accent : StationeryTheme.secondary)
                .accessibilityIdentifier("focus.guardStatus")
        }
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) { Rectangle().fill(StationeryTheme.annotation.opacity(0.24)).frame(height: 1) }
    }

    private var illustration: some View {
        VStack(spacing: 12) {
            StationeryCat(name: scene.rawValue)
                .frame(maxWidth: 360, maxHeight: .infinity)
                .id(scene).transition(.opacity)
            Text(scene.caption)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(scene.accent)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(StationeryTheme.card.opacity(0.82), in: RoundedRectangle(cornerRadius: StationeryTheme.largeRadius))
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: entryDuration), value: scene)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var phaseControls: some View {
        if store.isPaused {
            Text("本轮计时已暂停").foregroundStyle(StationeryTheme.secondary)
            HStack(spacing: 10) {
                primary("继续这轮计时", id: "focus.resumeLegacy") { store.togglePause() }
                Button {
                    if store.isPausedFocus {
                        store.requestPausedFocusAbandonment(in: NSApp.keyWindow)
                    } else {
                        store.resetToReady()
                    }
                } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 34, height: 34)
                }.buttonStyle(StationeryButtonStyle())
                    .help(store.isPausedFocus ? "确认后放弃本轮，保留已投入时长" : "结束休息，回到准备")
                    .accessibilityLabel(store.isPausedFocus ? "放弃本轮专注" : "结束休息")
                    .accessibilityIdentifier("focus.reset")
            }
            Text("已完成记录不会清空").font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
        } else {
            switch scene {
            case .idle: readyControls
            case .focus: focusControls
            case .done: completionControls
            case .rest: restControls
            }
        }
    }

    private var readyControls: some View {
        VStack(alignment: .leading, spacing: 15) {
            StationeryTaskControls(store: store)
            HStack(spacing: 12) {
                primary("开始专注", id: "focus.start") { store.startFocus() }
                AutomaticCycleToggle(store: store)
            }.zIndex(1)
            if showsAbandonedFeedback, let record = store.lastAbandonedRecord {
                let elapsed = record.seconds < 60 ? "\(Int(record.seconds)) 秒" : "\(Int(record.seconds / 60)) 分钟"
                Text("本轮已结束，\(elapsed)已记录")
                    .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                    .accessibilityIdentifier("focus.abandonedFeedback")
            }
        }
    }

    private var focusControls: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(store.activeTask.isEmpty ? "专注中" : store.activeTask)
                .font(.system(size: 16, weight: .semibold)).lineLimit(1)
            ProgressView(value: store.progress)
                .progressViewStyle(StationeryProgressStyle(tint: scene.accent))
                .accessibilityLabel("本轮专注进度")
            HStack(spacing: 12) {
                HoldToAbandon(action: store.endCurrentSession).frame(width: 164, height: 42)
                AutomaticCycleToggle(store: store)
            }
        }
    }

    private var completionControls: some View {
        VStack(alignment: .leading, spacing: 15) {
            if let record = store.completionRecord, !record.task.isEmpty {
                Text(record.task).font(.system(size: 16, weight: .semibold)).lineLimit(1)
            }
            HStack(spacing: 9) {
                primary("开始休息", id: "focus.startRest") { store.startBreak() }
                tool("记一笔", icon: "pencil", id: "focus.note", action: openNote)
                    .popover(isPresented: $showsNote) { noteEditor }
            }
            HStack(spacing: 12) {
                AutomaticCycleToggle(store: store)
                Button("先不休息") { store.resetToReady() }
                    .buttonStyle(.link)
                    .tint(StationeryTheme.secondary)
                    .accessibilityIdentifier("focus.skipRest")
            }.font(.system(size: 13, weight: .medium))
        }
    }

    private var restControls: some View {
        HStack(spacing: 12) {
            primary("结束休息", id: "focus.endRest") { store.resetToReady() }
                .help("结束休息，回到准备；不会自动开始下一轮。")
            AutomaticCycleToggle(store: store)
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            if scene != .focus {
                if scene != .done {
                    HStack(spacing: 8) {
                        tool("记录心情", icon: "heart", id: "focus.mood") { onTool(.mood) }
                        tool("呼吸放松", icon: "wind", id: "focus.meditation") { onTool(.meditation) }
                        tool("统计", icon: "chart.bar", id: "focus.statistics", action: onHistory)
                        tool("设置", icon: "gearshape", id: "focus.settings") { showsSettings = true }
                    }
                }
                Spacer(minLength: 0)
                Button(action: onHistory) {
                    TodayHarvestView(store: store)
                }.buttonStyle(StationeryButtonStyle(ink: StationeryTheme.stamp, radius: StationeryTheme.mediumRadius))
                    .accessibilityLabel("今日收获，\(store.focusCountToday) 轮，\(store.todayMinutes) 分钟，查看记录")
                    .accessibilityIdentifier("focus.history")
            }
        }
        .frame(height: 44)
        .padding(.top, 14)
        .overlay(alignment: .top) { Rectangle().fill(StationeryTheme.annotation.opacity(0.24)).frame(height: 1) }
        .opacity(scene == .focus ? 0 : 1)
    }

    private func tool(_ title: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 10).frame(height: 34)
        }
        .buttonStyle(StationeryButtonStyle())
        .accessibilityIdentifier(id)
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .semibold)).frame(width: 148, height: 42)
        }.buttonStyle(StationeryButtonStyle(fill: scene.accent, ink: .white, radius: StationeryTheme.mediumRadius))
            .accessibilityIdentifier(id)
    }

    private func openNote() {
        guard let record = store.completionRecord ?? store.latestCompleted else { return }
        note = record.note
        noteRecordID = record.id
        showsNote = true
    }

    private var noteEditor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("记下这一轮的成果").font(.system(size: 16, weight: .semibold))
            TextField("完成了什么？（选填）", text: $note).textFieldStyle(.roundedBorder)
            HStack {
                Text("\(note.count)/100").font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                Spacer()
                Button("保存") {
                    if let noteRecordID { store.updateNote(id: noteRecordID, note: note) }
                    showsNote = false
                }.disabled(note.count > 100).keyboardShortcut(.defaultAction)
                    .buttonStyle(StationeryButtonStyle())
            }
        }.padding(22).frame(width: 330).background(StationeryTheme.card)
    }
}

private struct StationeryProgressStyle: ProgressViewStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { geometry in
            let shape = RoundedRectangle(cornerRadius: StationeryTheme.smallRadius)
            shape.fill(tint.opacity(0.12))
                .overlay(alignment: .leading) {
                    Rectangle().fill(tint).frame(width: geometry.size.width * (configuration.fractionCompleted ?? 0))
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(tint.opacity(0.65), lineWidth: StationeryTheme.lineWidth))
        }.frame(height: 10)
    }
}

private struct AutomaticCycleToggle: View {
    @ObservedObject var store: PomodoroStore
    @State private var hovered = false
    @State private var showsTooltip = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: store.toggleAutomaticCycle) {
            HStack(spacing: 6) {
                Image(systemName: "repeat")
                    .overlay {
                        if !store.hasAutomaticTransitions { Image(systemName: "line.diagonal") }
                    }
                Text(store.hasAutomaticTransitions ? "循环开" : "循环关")
            }.font(.system(size: 12, weight: .medium)).padding(.horizontal, 9).frame(height: 34)
        }
        .buttonStyle(StationeryButtonStyle(fill: store.hasAutomaticTransitions ? StationeryTheme.Scene.focus.paper : StationeryTheme.card,
                                           ink: store.hasAutomaticTransitions ? StationeryTheme.Scene.focus.accent : StationeryTheme.secondary))
        .onHover {
            hovered = $0
            if !$0 { showsTooltip = false }
        }
        .task(id: hovered) {
            guard hovered else { return }
            do { try await Task.sleep(nanoseconds: 200_000_000) } catch { return }
            if hovered { showsTooltip = true }
        }
        .overlay(alignment: .topLeading) {
            if showsTooltip {
                AutomaticCycleTooltip(text: store.automaticCycleHelp)
                    .offset(y: 44)
                    .allowsHitTesting(false).accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: showsTooltip)
        .zIndex(showsTooltip ? 20 : 0)
        .accessibilityLabel(store.hasAutomaticTransitions ? "关闭自动循环" : "恢复自动循环")
        .accessibilityValue(store.hasAutomaticTransitions ? "已开启" : "已关闭")
        .accessibilityHint(store.automaticCycleHelp)
        .accessibilityIdentifier("focus.automaticCycleToggle")
    }
}

struct AutomaticCycleTooltip: View {
    let text: String

    var body: some View {
        let lines = text.components(separatedBy: "\n")
        VStack(alignment: .leading, spacing: 5) {
            Text(lines.first ?? "").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(StationeryTheme.ink)
            Text(lines.dropFirst().joined(separator: "\n"))
                .font(.system(size: 11)).lineSpacing(3).foregroundStyle(StationeryTheme.secondary)
        }
        .padding(12)
        .frame(width: 260, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(StationeryFrame())
    }
}

private struct StationeryTaskControls: View {
    @ObservedObject var store: PomodoroStore
    @State private var showsPresets = false
    @State private var showsEditor = false

    var body: some View {
        HStack(spacing: 8) {
            Button { showsPresets.toggle() } label: {
                HStack(spacing: 9) {
                    Text(store.draftTask.isEmpty ? "添加本轮任务（选填）" : store.draftTask)
                        .font(.system(size: 14, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text("\(store.settings.focusMinutes)m").font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(StationeryTheme.secondary)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }.padding(.horizontal, 11).frame(width: 238, height: 36)
            }
            .buttonStyle(StationeryButtonStyle(radius: StationeryTheme.mediumRadius))
            .accessibilityLabel("切换任务和专注时长")
            .accessibilityValue("\(store.draftTask.isEmpty ? "未添加任务" : store.draftTask)，\(store.settings.focusMinutes) 分钟")
            .accessibilityIdentifier("focus.quickPresets")
            .popover(isPresented: $showsPresets, arrowEdge: .bottom) { quickPresets }
            Button { showsEditor = true } label: {
                Text("编辑").font(.system(size: 13, weight: .medium)).padding(.horizontal, 10).frame(height: 36)
            }.buttonStyle(StationeryButtonStyle())
                .accessibilityLabel("编辑本轮任务和时长").accessibilityIdentifier("focus.taskEdit")
        }
        .sheet(isPresented: $showsEditor) {
            StationeryTaskEditor(store: store, dismiss: { showsEditor = false })
        }
    }

    private var quickPresets: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("任务").font(.system(size: 12, weight: .semibold)).foregroundStyle(StationeryTheme.secondary)
            if store.taskPresets.isEmpty {
                Text("还没有任务").font(.system(size: 13)).foregroundStyle(StationeryTheme.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 3) {
                        ForEach(store.taskPresets) { preset in
                            Button {
                                store.saveTaskConfiguration(name: preset.name, category: preset.category, focusMinutes: preset.focusMinutes)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark").opacity(store.draftTask == preset.name ? 1 : 0).frame(width: 14)
                                    Text(preset.name).lineLimit(1)
                                    Spacer(minLength: 0)
                                    Text("\(preset.focusMinutes)m").foregroundStyle(StationeryTheme.secondary)
                                }.padding(.horizontal, 9).frame(height: 28).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                                .background(store.draftTask == preset.name ? StationeryTheme.ink.opacity(0.07) : .clear,
                                            in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
                                .accessibilityAddTraits(store.draftTask == preset.name ? .isSelected : [])
                        }
                    }
                }.frame(height: min(158, CGFloat(store.taskPresets.count) * 31))
            }
            Text("专注时长").font(.system(size: 12, weight: .semibold)).foregroundStyle(StationeryTheme.secondary)
            HStack(spacing: 7) {
                ForEach([15, 25, 45, 60], id: \.self) { minutes in
                    let selected = store.settings.focusMinutes == minutes
                    Button {
                        store.saveTaskConfiguration(name: store.draftTask, category: store.draftCategory, focusMinutes: minutes)
                        showsPresets = false
                    } label: {
                        Text("\(minutes)m").font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .frame(width: 44, height: 28)
                    }.buttonStyle(StationeryButtonStyle(fill: selected ? StationeryTheme.ink : StationeryTheme.card, ink: selected ? .white : StationeryTheme.ink))
                        .accessibilityLabel("\(minutes) 分钟")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .font(.system(size: 13)).foregroundStyle(StationeryTheme.ink)
        .padding(16).frame(width: 264, alignment: .leading).background(StationeryTheme.card)
    }
}

private struct StationeryTaskEditor: View {
    @ObservedObject var store: PomodoroStore
    let dismiss: () -> Void
    @State private var taskDraft = ""
    @State private var minutesDraft = 25
    @State private var presets: [FocusTaskPreset] = []
    @State private var isAddingTask = false
    @FocusState private var taskFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("本轮任务").font(.system(size: 17, weight: .semibold))
            if isAddingTask {
                TextField("例如：阅读、写方案", text: $taskDraft)
                    .textFieldStyle(.roundedBorder).focused($taskFocused)
                    .accessibilityIdentifier("focus.taskName")
                if !presets.isEmpty {
                    Button("返回任务列表") {
                        let previous = presets.first { $0.name == store.draftTask } ?? presets.first
                        if let previous { select(previous) }
                        isAddingTask = false
                    }.buttonStyle(.link).accessibilityIdentifier("focus.backToTaskList")
                }
            } else {
                taskList
                Button {
                    taskDraft = ""
                    isAddingTask = true
                    DispatchQueue.main.async { taskFocused = true }
                } label: {
                    Label("新增任务…", systemImage: "plus").padding(.horizontal, 9).frame(height: 30)
                }.buttonStyle(StationeryButtonStyle()).accessibilityIdentifier("focus.newTask")
            }
            Stepper("专注时长 · \(minutesDraft) 分钟", value: $minutesDraft, in: 1...180)
                .accessibilityIdentifier("focus.taskMinutes")
            Text("保存后，下次继续沿用所选任务和时长。")
                .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
            HStack {
                Button("取消", action: dismiss).keyboardShortcut(.cancelAction)
                Spacer()
                Button("保存并使用") {
                    store.saveUnifiedTask(name: taskDraft, focusMinutes: minutesDraft, presets: presets)
                    dismiss()
                }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
                    .disabled(isAddingTask && taskDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("focus.saveTask")
            }
        }
        .font(.system(size: 13)).padding(22).frame(width: 370).background(StationeryTheme.card)
        .onAppear {
            taskDraft = store.draftTask
            minutesDraft = store.settings.focusMinutes
            presets = store.taskPresets
            isAddingTask = presets.isEmpty
            taskFocused = isAddingTask
        }
    }

    private var taskList: some View {
        Group {
            if presets.isEmpty {
                Text("还没有任务").foregroundStyle(StationeryTheme.secondary).padding(8)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(presets) { preset in
                            HStack(spacing: 0) {
                                Button { select(preset) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "checkmark").opacity(taskDraft == preset.name ? 1 : 0).frame(width: 14)
                                        Text(preset.name).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }.padding(.leading, 8).frame(height: 31).contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityLabel("选择任务 \(preset.name)")
                                    .accessibilityAddTraits(taskDraft == preset.name ? .isSelected : [])
                                Button {
                                    presets.removeAll { $0.id == preset.id }
                                    if taskDraft == preset.name {
                                        if let first = presets.first { select(first) }
                                        else { taskDraft = "" }
                                    }
                                } label: {
                                    Image(systemName: "trash").frame(width: 27, height: 27)
                                }.buttonStyle(StationeryButtonStyle(ink: StationeryTheme.secondary))
                                    .help("移除选项，历史专注记录保留；保存后生效")
                                    .accessibilityLabel("删除任务 \(preset.name)")
                            }
                            .background(taskDraft == preset.name ? StationeryTheme.ink.opacity(0.07) : .clear,
                                        in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
                        }
                    }.padding(.trailing, 4)
                }.frame(height: min(166, CGFloat(presets.count) * 33))
            }
        }.accessibilityIdentifier("focus.taskPicker")
    }

    private func select(_ preset: FocusTaskPreset) {
        taskDraft = preset.name
        minutesDraft = preset.focusMinutes
    }
}

@MainActor
private func showFocusAbandonmentConfirmation(in window: NSWindow, onFinish: @escaping (Bool) -> Void) {
    let alert = NSAlert()
    alert.messageText = "结束这轮专注？"
    alert.informativeText = "已投入的时间会保留，但不计为完成一轮。"
    alert.addButton(withTitle: "保留本轮")
    alert.addButton(withTitle: "放弃本轮").hasDestructiveAction = true
    alert.beginSheetModal(for: window) { result in onFinish(result == .alertSecondButtonReturn) }
}

extension PomodoroStore {
    func requestPausedFocusAbandonment(in window: NSWindow?) {
        guard let window, window.attachedSheet == nil, isPausedFocus else { return }
        let sessionID = activeSessionID
        showFocusAbandonmentConfirmation(in: window) { [weak self] confirmed in
            if confirmed { self?.abandonPausedFocus(confirmedSessionID: sessionID) }
        }
    }
}

/// Pointer hold can be cancelled. Keyboard and VoiceOver use a confirmation sheet.
struct HoldToAbandon: NSViewRepresentable {
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> HoldAbandonButton { HoldAbandonButton() }
    func updateNSView(_ view: HoldAbandonButton, context: Context) {
        view.onConfirm = action
        view.reduceMotion = reduceMotion
    }
}

final class HoldAbandonButton: NSButton {
    var onConfirm: (() -> Void)?
    var reduceMotion = false
    private let holdDuration: TimeInterval = 1
    private let dragTolerance: CGFloat = 16
    private var work: DispatchWorkItem?
    private var started: TimeInterval?
    private var progressTimer: Timer?
    private var showsConfirmation = false

    override var acceptsFirstResponder: Bool { true }

    init() {
        super.init(frame: .zero)
        isBordered = false
        title = "长按 1 秒放弃"
        setAccessibilityLabel("长按放弃专注")
        setAccessibilityHelp("按住一秒放弃，松开或移出可取消。键盘或辅助功能激活时需要确认。")
        setAccessibilityIdentifier("focus.abandon")
    }

    required init?(coder: NSCoder) { nil }

    override func mouseDown(with event: NSEvent) {
        guard work == nil, !showsConfirmation, window?.isKeyWindow == true else { return }
        started = ProcessInfo.processInfo.systemUptime
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let shouldConfirm = self.started != nil && self.window?.isKeyWindow == true
            self.cancelHold()
            if shouldConfirm { self.onConfirm?() }
        }
        work = item
        DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration, execute: item)
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.needsDisplay = true }
        progressTimer = timer
        RunLoop.main.add(timer, forMode: .common)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) { cancelHold() }

    override func mouseDragged(with event: NSEvent) {
        if !bounds.insetBy(dx: -dragTolerance, dy: -dragTolerance).contains(convert(event.locationInWindow, from: nil)) {
            cancelHold()
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if let window { NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window) }
        cancelHold()
        if let newWindow {
            NotificationCenter.default.addObserver(self, selector: #selector(windowResignedKey(_:)),
                                                   name: NSWindow.didResignKeyNotification, object: newWindow)
        }
        super.viewWillMove(toWindow: newWindow)
    }

    @objc private func windowResignedKey(_ notification: Notification) { cancelHold() }

    override func keyDown(with event: NSEvent) {
        if [49, 36, 76].contains(event.keyCode) {
            if !event.isARepeat { confirmAccessible() }
        } else {
            super.keyDown(with: event)
        }
    }

    override func accessibilityPerformPress() -> Bool {
        confirmAccessible()
        return true
    }

    private func confirmAccessible() {
        guard let window, window.attachedSheet == nil, !showsConfirmation else { return }
        cancelHold()
        showsConfirmation = true
        showFocusAbandonmentConfirmation(in: window) { [weak self] confirmed in
            self?.showsConfirmation = false
            if confirmed { self?.onConfirm?() }
        }
    }

    private func cancelHold() {
        work?.cancel()
        work = nil
        started = nil
        progressTimer?.invalidate()
        progressTimer = nil
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = StationeryTheme.nativeColor(0x2E2723)
        let accent = StationeryTheme.nativeColor(0x2B5243)
        let elapsed = started.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0
        let progress = min(1, elapsed / holdDuration)
        let press = reduceMotion ? 0 : StationeryTheme.pressDepth * min(1, elapsed / StationeryTheme.pressDuration)
        let direction: CGFloat = isFlipped ? 1 : -1
        let borderWidth = StationeryTheme.lineWidth
        let rect = bounds.insetBy(dx: borderWidth / 2, dy: 3)
        let face = rect.offsetBy(dx: 0, dy: direction * press)
        let radius = StationeryTheme.smallRadius
        let outline = NSBezierPath(roundedRect: face, xRadius: radius, yRadius: radius)

        ink.withAlphaComponent(0.19).setFill()
        NSBezierPath(roundedRect: rect.offsetBy(dx: 1, dy: direction * StationeryTheme.pressDepth),
                     xRadius: radius, yRadius: radius).fill()
        StationeryTheme.nativeColor(0xFFFDF8).setFill()
        outline.fill()
        NSGraphicsContext.saveGraphicsState()
        outline.addClip()
        accent.withAlphaComponent(0.27).setFill()
        NSBezierPath(rect: CGRect(x: face.minX, y: face.minY, width: face.width * progress, height: face.height)).fill()
        NSGraphicsContext.restoreGraphicsState()
        ink.setStroke()
        outline.lineWidth = borderWidth
        outline.stroke()

        let label = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: ink
        ])
        let size = label.size()
        label.draw(at: NSPoint(x: face.midX - size.width / 2, y: face.midY - size.height / 2))
    }

    override func drawFocusRingMask() {
        let radius = StationeryTheme.smallRadius
        NSBezierPath(roundedRect: focusRingMaskBounds, xRadius: radius, yRadius: radius).fill()
    }

    override var focusRingMaskBounds: NSRect { bounds.insetBy(dx: 1, dy: 2) }
}

struct TodayHarvestView: View {
    @ObservedObject var store: PomodoroStore
    private let displayLimit = 8

    var body: some View {
        HStack(spacing: 7) {
            Text("今日收获").font(.system(size: 13, weight: .semibold))
            HStack(spacing: 4) {
                if store.todayRecords.isEmpty {
                    Image(systemName: "pawprint").font(.system(size: 13))
                        .foregroundStyle(StationeryTheme.stamp.opacity(0.62))
                }
                ForEach(store.todayRecords.suffix(displayLimit)) { record in
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(record.completed ? StationeryTheme.stamp : StationeryTheme.annotation)
                        .help(record.completed ? "完成一轮" : "提前结束")
                }
            }.accessibilityHidden(true)
            Text("\(store.focusCountToday) 轮 · \(store.todayMinutes) 分钟")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(StationeryTheme.ink)
        }
        .foregroundStyle(StationeryTheme.stamp)
        .lineLimit(1)
        .padding(.horizontal, 10).frame(height: 34)
    }
}
struct FocusPaw: View {
    let size: CGFloat
    var body: some View {
        if let url = Bundle.main.url(forResource: "focus-paw-simple-v1", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
        }
    }
}
