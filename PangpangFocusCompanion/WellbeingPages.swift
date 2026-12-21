import AppKit
import SwiftUI

private enum JournalMood: String, CaseIterable, Identifiable {
    case calm = "平静", relaxed = "轻松", neutral = "一般", sad = "低落", irritated = "烦躁"
    var id: String { rawValue }
    var emoji: String {
        switch self { case .calm: return "🙂"; case .relaxed: return "😊"; case .neutral: return "😐"; case .sad: return "😟"; case .irritated: return "😤" }
    }
    var asset: String {
        switch self { case .calm: return "mood-calm"; case .relaxed: return "mood-relaxed"; case .neutral: return "mood-neutral"; case .sad: return "mood-low"; case .irritated: return "mood-irritable" }
    }
    var paper: Color {
        switch self {
        case .calm: return StationeryTheme.color(0xD9E7DB)
        case .relaxed: return StationeryTheme.color(0xF6E6BD)
        case .neutral: return StationeryTheme.color(0xE9E4D9)
        case .sad: return StationeryTheme.color(0xDAE6EF)
        case .irritated: return StationeryTheme.color(0xF5D6D1)
        }
    }
}

private struct MoodStickerStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        StickerBody(label: configuration.label, selected: selected, pressed: configuration.isPressed)
    }

    private struct StickerBody: View {
        let label: ButtonStyle.Configuration.Label
        let selected: Bool
        let pressed: Bool
        @State private var hovering = false
        @Environment(\.isFocused) private var focused
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: StationeryTheme.mediumRadius)
            label
                .foregroundStyle(StationeryTheme.ink)
                .background(selected ? StationeryTheme.color(0xFFF7E8) : hovering ? StationeryTheme.color(0xF4EFE4) : .clear, in: shape)
                .overlay {
                    if selected || focused {
                        shape.strokeBorder(StationeryTheme.color(0x4A3B32).opacity(selected ? 0.8 : 0.45),
                                           lineWidth: selected ? 1.5 : 1)
                    }
                }
                .shadow(color: selected ? StationeryTheme.color(0x4A3B32).opacity(0.16) : .clear,
                        radius: 2, x: 0, y: 2)
                .contentShape(shape)
                .rotationEffect(.degrees(selected ? -2 : 0))
                .offset(y: reduceMotion ? 0 : pressed ? 1 : hovering && !selected ? -2 : 0)
                .onHover { hovering = $0 }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: hovering)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: selected)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: pressed)
        }
    }
}

private struct MoodCatSticker: View {
    let mood: JournalMood
    private let line = StationeryTheme.color(0x4A3B32)
    private let pink = StationeryTheme.color(0xEFB9B7)

    var body: some View {
        if let url = Bundle.main.url(forResource: mood.asset, withExtension: "png", subdirectory: "StationeryMoods"),
           let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                .scaleEffect(1.10)
                .background {
                    Circle().fill(mood.paper)
                        .overlay(Circle().strokeBorder(.white.opacity(0.56), lineWidth: 1))
                }
        } else {
            Canvas { rawContext, size in
                var context = rawContext
                context.scaleBy(x: size.width / 64, y: size.height / 64)
                context.fill(Path(ellipseIn: CGRect(x: 1, y: 1, width: 62, height: 62)), with: .color(mood.paper))
                context.fill(Path(ellipseIn: CGRect(x: 7, y: 8, width: 50, height: 50)), with: .color(.white.opacity(0.22)))
                let head = silhouette
                context.fill(head, with: .color(.white))
                context.stroke(head, with: .color(line), style: StrokeStyle(lineWidth: 1.45, lineCap: .round, lineJoin: .round))

                for side in [false, true] {
                    var cheekContext = context
                    if side { cheekContext.translateBy(x: 64, y: 0); cheekContext.scaleBy(x: -1, y: 1) }
                    let ear = Path { path in
                        path.move(to: CGPoint(x: 17, y: 23))
                        path.addQuadCurve(to: CGPoint(x: 16, y: 15), control: CGPoint(x: 14, y: 15))
                        path.addQuadCurve(to: CGPoint(x: 23, y: 20), control: CGPoint(x: 19, y: 13))
                        path.closeSubpath()
                    }
                    cheekContext.fill(ear, with: .color(pink.opacity(0.73)))
                    whiskers(in: cheekContext)
                    if mood == .relaxed || mood == .irritated || mood == .calm {
                        let blush = Path(ellipseIn: CGRect(x: 17, y: 39, width: mood == .relaxed ? 9 : 7, height: 5))
                        cheekContext.fill(blush, with: .color(pink.opacity(mood == .calm ? 0.42 : 0.76)))
                    }
                }
                expression(in: context)
                context.fill(nose, with: .color(StationeryTheme.color(0xD98F92)))
            }
        }
    }

    private var silhouette: Path {
        Path { path in
            path.move(to: CGPoint(x: 13, y: 29))
            path.addQuadCurve(to: CGPoint(x: 12, y: 13), control: CGPoint(x: 8, y: 20))
            path.addQuadCurve(to: CGPoint(x: 26, y: 18), control: CGPoint(x: 16, y: 7))
            path.addQuadCurve(to: CGPoint(x: 38, y: 18), control: CGPoint(x: 32, y: 16))
            path.addQuadCurve(to: CGPoint(x: 52, y: 13), control: CGPoint(x: 48, y: 7))
            path.addQuadCurve(to: CGPoint(x: 51, y: 29), control: CGPoint(x: 56, y: 20))
            let cheek: CGFloat = mood == .irritated ? 62 : 57
            path.addCurve(to: CGPoint(x: 32, y: 54), control1: CGPoint(x: cheek, y: 46), control2: CGPoint(x: 51, y: 54))
            path.addCurve(to: CGPoint(x: 13, y: 29), control1: CGPoint(x: 13, y: 54), control2: CGPoint(x: 64 - cheek, y: 46))
            path.closeSubpath()
        }
    }

    private var nose: Path {
        Path { path in
            path.move(to: CGPoint(x: 28.8, y: 36))
            path.addQuadCurve(to: CGPoint(x: 35.2, y: 36), control: CGPoint(x: 32, y: 34.2))
            path.addQuadCurve(to: CGPoint(x: 32, y: 39.8), control: CGPoint(x: 34.7, y: 38.9))
            path.addQuadCurve(to: CGPoint(x: 28.8, y: 36), control: CGPoint(x: 29.3, y: 38.9))
            path.closeSubpath()
        }
    }

    private func whiskers(in context: GraphicsContext) {
        let marks = Path { path in
            path.move(to: CGPoint(x: 10, y: 38)); path.addLine(to: CGPoint(x: 16, y: 39))
            path.move(to: CGPoint(x: 10, y: 43)); path.addLine(to: CGPoint(x: 16, y: 42))
        }
        context.stroke(marks, with: .color(line.opacity(0.68)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
    }

    private func expression(in context: GraphicsContext) {
        for x in [CGFloat(23), 41] {
            if mood == .neutral || mood == .irritated {
                let eye = Path(ellipseIn: CGRect(x: x - 1.35, y: 33, width: 2.7, height: 3.4))
                context.fill(eye, with: .color(line))
            }
            let accent = Path { path in
                switch mood {
                case .calm:
                    path.move(to: CGPoint(x: x - 4, y: 32)); path.addQuadCurve(to: CGPoint(x: x + 4, y: 32), control: CGPoint(x: x, y: 37))
                case .relaxed:
                    path.move(to: CGPoint(x: x - 4, y: 34)); path.addQuadCurve(to: CGPoint(x: x + 4, y: 34), control: CGPoint(x: x, y: 27))
                case .sad:
                    let inner: CGFloat = x < 32 ? 1 : -1
                    path.move(to: CGPoint(x: x - 4 * inner, y: 36))
                    path.addQuadCurve(to: CGPoint(x: x + 4 * inner, y: 33), control: CGPoint(x: x + 1 * inner, y: 36))
                case .irritated:
                    let inner: CGFloat = x < 32 ? 1 : -1
                    path.move(to: CGPoint(x: x - 4 * inner, y: 29)); path.addLine(to: CGPoint(x: x + 4 * inner, y: 32))
                case .neutral: break
                }
            }
            context.stroke(accent, with: .color(line), style: StrokeStyle(lineWidth: 1.65, lineCap: .round))
        }
        let mouth = Path { path in
            switch mood {
            case .calm, .relaxed:
                path.move(to: CGPoint(x: 25, y: 41))
                path.addQuadCurve(to: CGPoint(x: 32, y: 40), control: CGPoint(x: 29, y: 46))
                path.addQuadCurve(to: CGPoint(x: 39, y: 41), control: CGPoint(x: 35, y: 46))
            case .neutral:
                path.move(to: CGPoint(x: 29.5, y: 42.5)); path.addLine(to: CGPoint(x: 34.5, y: 42.5))
            case .sad, .irritated:
                path.move(to: CGPoint(x: 28, y: 44))
                path.addQuadCurve(to: CGPoint(x: 36, y: 44), control: CGPoint(x: 32, y: mood == .sad ? 38.5 : 40.5))
            }
        }
        context.stroke(mouth, with: .color(line), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
    }
}

struct WellbeingPageHeader: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        HStack {
            Button(action: onBack) {
                Label("返回专注", systemImage: "chevron.left").font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 10).frame(height: 30)
            }.buttonStyle(StationeryButtonStyle()).accessibilityIdentifier("wellbeing.back")
            Spacer()
            Text(title).font(.system(size: 18, weight: .semibold))
        }
        .padding(.bottom, 13)
        .overlay(alignment: .bottom) { Rectangle().fill(StationeryTheme.annotation.opacity(0.28)).frame(height: 1) }
        .padding(.horizontal, 40).padding(.top, 43)
    }
}

struct MoodJournalPage: View {
    @ObservedObject var wellbeing: WellbeingStore
    let onBack: () -> Void
    let onHistory: () -> Void
    @State private var selected: JournalMood?
    @State private var note = ""
    @State private var editorFocused = false
    @State private var saved = false

    private var excess: Int { max(0, note.count - WellbeingStore.moodNoteLimit) }
    private var canSave: Bool {
        excess == 0 && (selected != nil || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            WellbeingPageHeader(title: "心情记录", onBack: onBack)
            ScrollView {
                journal.padding(.horizontal, 45).padding(.vertical, 23)
            }
            HStack(spacing: 12) {
                Label("今日记录 · \(wellbeing.moodCountToday()) 次", systemImage: "heart.text.square")
                    .foregroundStyle(StationeryTheme.secondary)
                Spacer()
                Button("查看记录", action: onHistory).buttonStyle(SettingsActionStyle())
                    .accessibilityIdentifier("mood.history")
            }.font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 40).padding(.bottom, 24)
        }.foregroundStyle(StationeryTheme.ink).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { StationeryPaper(scene: .done) }.ignoresSafeArea()
            .onChange(of: note) { if !$0.isEmpty { saved = false } }
    }

    private var journal: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("记录此刻的心情").font(.system(size: 22, weight: .semibold))
                Spacer()
                Text("\(Date.now.formatted(.dateTime.year().month(.twoDigits).day(.twoDigits))) · 第 \(wellbeing.moodCountToday() + 1) 则")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(StationeryTheme.secondary)
            }
            HStack(spacing: 10) {
                ForEach(JournalMood.allCases) { mood in
                    Button {
                        selected = selected == mood ? nil : mood
                        saved = false
                    } label: {
                        VStack(spacing: 3) {
                            MoodCatSticker(mood: mood)
                                .frame(width: 60, height: 60).accessibilityHidden(true)
                            Text(mood.rawValue).font(.system(size: 13, weight: .medium))
                        }.frame(maxWidth: .infinity).frame(height: 82)
                    }.buttonStyle(MoodStickerStyle(selected: selected == mood))
                        .accessibilityAddTraits(selected == mood ? .isSelected : [])
                        .accessibilityIdentifier("mood.\(mood.asset)")
                }
            }
            ZStack(alignment: .topLeading) {
                MoodNoteEditor(text: $note, focused: $editorFocused)
                if note.isEmpty && !editorFocused {
                    Text("想说的话，留在这里。（选填）").font(.system(size: 15))
                        .foregroundStyle(StationeryTheme.secondary).padding(.leading, 16).padding(.top, 12)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }.frame(height: 115)
                .background(StationeryTheme.Scene.idle.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
                .clipShape(RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: StationeryTheme.smallRadius)
                        .strokeBorder(StationeryTheme.color(editorFocused ? 0xC8BDAA : 0xE2DDD2), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            HStack(spacing: 12) {
                if excess > 0 {
                    Text("超出 \(excess) 字，请精简后再保存").foregroundStyle(StationeryTheme.stamp)
                        .accessibilityIdentifier("mood.overLimit")
                } else {
                    Text(saved ? "已保存到这台 Mac。" : "也可以只写文字，不选心情。")
                        .foregroundStyle(StationeryTheme.secondary)
                }
                Spacer(minLength: 0)
                StationeryTimer(text: "\(note.count) / \(WellbeingStore.moodNoteLimit)", size: 12)
                    .foregroundStyle(excess > 0 ? StationeryTheme.stamp : StationeryTheme.secondary)
                    .padding(.horizontal, 8).frame(height: 26)
                    .background(excess > 0 ? StationeryTheme.stamp.opacity(0.12) : StationeryTheme.color(0xF4EFE4), in: Capsule())
                    .overlay(Capsule().strokeBorder(excess > 0 ? StationeryTheme.stamp : .clear, lineWidth: 1))
                Button("保存记录", action: save).buttonStyle(SettingsActionStyle(primary: true))
                    .disabled(!canSave).accessibilityIdentifier("mood.save")
            }.font(.system(size: 13))
        }.padding(22).padding(.top, 5).modifier(StationeryFrame(radius: StationeryTheme.largeRadius))
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: StationeryTheme.smallRadius)
                    .fill(StationeryTheme.Scene.rest.dots.opacity(0.9)).frame(width: 126, height: 13)
                    .rotationEffect(.degrees(-3)).offset(y: -6).allowsHitTesting(false).accessibilityHidden(true)
            }
    }

    private func save() {
        guard canSave, wellbeing.recordMood(emoji: selected?.emoji ?? "📝", name: selected?.rawValue ?? "随手记", note: note)
        else { return }
        selected = nil
        note = ""
        saved = true
    }
}

struct MeditationPage: View {
    @ObservedObject var wellbeing: WellbeingStore
    let onBack: () -> Void
    let onHistory: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsReminders = false
    @State private var reminderTime = Date()
    @State private var duplicateTime: MeditationTime?
    private let accent = StationeryTheme.Scene.focus.accent

    private var reminderSummary: String {
        wellbeing.meditationTimes.isEmpty ? "尚未设置" : wellbeing.meditationTimes.map(\.clockText).joined(separator: " · ")
    }

    var body: some View {
        VStack(spacing: 0) {
            WellbeingPageHeader(title: "呼吸放松", onBack: onBack)
            if showsReminders {
                reminders.padding(.horizontal, 54).padding(.top, 26).padding(.bottom, 18)
                    .transition(.opacity)
                Spacer(minLength: 0)
            } else {
                breathing.transition(.opacity)
                Spacer(minLength: 0)
            }
            HStack(spacing: 12) {
                Label("今日完成 · \(wellbeing.meditationCountToday) 次", systemImage: "leaf").foregroundStyle(accent)
                Spacer()
                Button("查看记录", action: onHistory).buttonStyle(SettingsActionStyle())
                    .accessibilityIdentifier("meditation.history")
                Button { setReminderVisibility(!showsReminders) } label: {
                    Label(showsReminders ? "返回呼吸" : "每日提醒", systemImage: "clock")
                }.buttonStyle(SettingsActionStyle()).help(reminderSummary)
                    .accessibilityValue(reminderSummary).accessibilityIdentifier("meditation.reminders")
            }.font(.system(size: 13, weight: .medium)).padding(.horizontal, 40).padding(.bottom, 24)
        }.foregroundStyle(StationeryTheme.ink).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { StationeryPaper(scene: .focus) }.ignoresSafeArea()
    }

    private var breathing: some View {
        VStack(spacing: 11) {
            StationeryBreathingRing(start: wellbeing.meditationStartDate, end: wellbeing.meditationEndDate)
            StationeryTimer(text: wellbeing.meditationRemainingText ?? wellbeing.meditationConfiguredText, size: 46)
                .foregroundStyle(accent).accessibilityIdentifier("meditation.countdown")
            if !wellbeing.isMeditating {
                durationPicker.transition(.opacity)
            }
            Button { wellbeing.startMeditation() } label: {
                Text(wellbeing.isMeditating ? "重新开始" : "开始呼吸").font(.system(size: 15, weight: .semibold))
                    .frame(width: 146, height: 38)
            }.buttonStyle(StationeryButtonStyle(fill: accent, ink: .white, radius: StationeryTheme.mediumRadius))
                .disabled(!wellbeing.canStartMeditation)
                .accessibilityIdentifier("meditation.start")
            if !wellbeing.canStartMeditation {
                Text("专注进行中，本轮结束后再开始冥想。")
                    .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                    .accessibilityIdentifier("meditation.focusBlocked")
            }
        }.frame(maxWidth: .infinity).padding(.top, 14)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.20), value: wellbeing.isMeditating)
    }

    private var durationPicker: some View {
        HStack(spacing: 8) {
            adjustment("minus", label: "减少 1 分钟", delta: -1)
            ForEach([1, 3, 5, 10], id: \.self) { minutes in
                let selected = wellbeing.meditationMinutes == minutes
                Button { wellbeing.setMeditationMinutes(minutes) } label: {
                    Text("\(minutes) 分钟").font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 11).frame(height: 29)
                }.buttonStyle(StationeryButtonStyle(fill: selected ? accent : StationeryTheme.card,
                                                    ink: selected ? .white : accent, radius: StationeryTheme.largeRadius))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("meditation.duration.\(minutes)")
            }
            adjustment("plus", label: "增加 1 分钟", delta: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("呼吸时长")
    }

    private func adjustment(_ icon: String, label: String, delta: Int) -> some View {
        let minutes = wellbeing.meditationMinutes + delta
        return Button { wellbeing.setMeditationMinutes(minutes) } label: {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold)).frame(width: 29, height: 29)
        }.buttonStyle(StationeryButtonStyle(ink: accent, radius: StationeryTheme.largeRadius))
            .disabled(!WellbeingStore.meditationMinuteRange.contains(minutes))
            .accessibilityLabel(label)
            .accessibilityIdentifier("meditation.duration.\(icon)")
    }

    private func setReminderVisibility(_ visible: Bool) {
        duplicateTime = nil
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { showsReminders = visible }
    }

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("每日提醒").font(.system(size: 21, weight: .semibold))
                Spacer()
                Button("完成") { setReminderVisibility(false) }.buttonStyle(SettingsActionStyle(primary: true))
                    .accessibilityIdentifier("meditation.reminders.done")
            }
            ScrollView {
                VStack(spacing: 7) {
                    if wellbeing.meditationTimes.isEmpty {
                        Text("还没有提醒，添加一个适合你的时间。").font(.system(size: 13))
                            .foregroundStyle(StationeryTheme.secondary).frame(height: 48)
                    }
                    ForEach(wellbeing.meditationTimes) { time in
                        HStack {
                            StationeryTimer(text: time.clockText, size: 17).foregroundStyle(accent)
                            Spacer()
                            Button {
                                wellbeing.removeMeditationTime(time)
                                if duplicateTime == time { duplicateTime = nil }
                            } label: {
                                Image(systemName: "minus").frame(width: 26, height: 24)
                            }.buttonStyle(StationeryButtonStyle()).accessibilityLabel("移除 \(time.clockText) 提醒")
                        }.padding(.horizontal, 10).frame(height: 37)
                            .background(StationeryTheme.Scene.focus.paper, in: RoundedRectangle(cornerRadius: StationeryTheme.smallRadius))
                    }
                }
            }.frame(maxHeight: 186)
            HStack(spacing: 12) {
                DatePicker("提醒时间", selection: $reminderTime, displayedComponents: .hourAndMinute)
                    .labelsHidden().accessibilityLabel("提醒时间")
                    .accessibilityIdentifier("meditation.reminders.time")
                Button(action: addReminder) { Label("添加提醒", systemImage: "plus") }
                    .buttonStyle(SettingsActionStyle()).accessibilityIdentifier("meditation.reminders.add")
                Spacer()
                if let duplicateTime {
                    Text("\(duplicateTime.clockText) 已在提醒列表中").font(.system(size: 13))
                        .foregroundStyle(StationeryTheme.stamp).accessibilityIdentifier("meditation.reminders.duplicate")
                }
            }.onChange(of: reminderTime) { _ in duplicateTime = nil }
            Text(wellbeing.isMeditating ? "呼吸计时继续进行，修改提醒不会中断冥想。" : "提醒每天重复，关闭 App 后由系统通知提醒。")
                .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
        }.padding(20).modifier(StationeryFrame(radius: StationeryTheme.largeRadius))
    }

    private func addReminder() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        guard let hour = components.hour, let minute = components.minute else { return }
        duplicateTime = wellbeing.addMeditationTime(hour: hour, minute: minute) ? nil : MeditationTime(hour: hour, minute: minute)
    }
}

// Text and ruling share the same scrolling document and TextKit geometry.
private struct MoodNoteEditor: NSViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = MoodNoteScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay

        let editor = RuledMoodTextView()
        editor.isRichText = false
        editor.allowsUndo = true
        editor.drawsBackground = false
        editor.usesFindPanel = false
        editor.font = .systemFont(ofSize: 15)
        editor.textColor = StationeryTheme.nativeColor(0x2E2723)
        editor.insertionPointColor = StationeryTheme.nativeColor(0x2B5243)
        let paragraph = NSMutableParagraphStyle()
        paragraph.minimumLineHeight = RuledMoodTextView.lineHeight
        paragraph.maximumLineHeight = RuledMoodTextView.lineHeight
        editor.defaultParagraphStyle = paragraph
        editor.typingAttributes[.paragraphStyle] = paragraph
        editor.textContainerInset = NSSize(width: 11, height: 7)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        editor.delegate = context.coordinator
        editor.focusChanged = { [weak coordinator = context.coordinator] in coordinator?.parent.focused = $0 }
        editor.setAccessibilityLabel("心情文字，最多 100 字")
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ view: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let editor = view.documentView as? NSTextView, !editor.hasMarkedText(), editor.string != text else { return }
        editor.string = text
        editor.needsDisplay = true
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MoodNoteEditor
        init(_ parent: MoodNoteEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView else { return }
            editor.needsDisplay = true
            guard !editor.hasMarkedText() else { return }
            parent.text = editor.string
        }
    }
}

private final class MoodNoteScrollView: NSScrollView {
    override func layout() {
        super.layout()
        guard let editor = documentView as? NSTextView else { return }
        let minimum = NSSize(width: 0, height: contentSize.height)
        if editor.minSize != minimum { editor.minSize = minimum }
        if editor.frame.height < minimum.height {
            editor.setFrameSize(NSSize(width: editor.frame.width, height: minimum.height))
        }
    }
}

final class RuledMoodTextView: NSTextView {
    static let lineHeight: CGFloat = 28
    static let ruleBelowBaseline: CGFloat = 4.5
    var focusChanged: ((Bool) -> Void)?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { focusChanged?(true) }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted { focusChanged?(false) }
        return accepted
    }

    @objc func undo(_ sender: Any?) { undoManager?.undo() }
    @objc func redo(_ sender: Any?) { undoManager?.redo() }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(undo(_:)): return undoManager?.canUndo == true
        case #selector(redo(_:)): return undoManager?.canRedo == true
        default: return super.validateUserInterfaceItem(item)
        }
    }

    /// Existing lines follow the glyph baseline even when a fallback font is used.
    func rulePositions(in rect: NSRect) -> [CGFloat] {
        guard let manager = layoutManager, let container = textContainer, let font else { return [] }
        let origin = textContainerOrigin
        let localRect = NSRect(x: 0, y: rect.minY - origin.y - Self.lineHeight,
                               width: container.containerSize.width, height: rect.height + 2 * Self.lineHeight)
        let glyphs = manager.glyphRange(forBoundingRect: localRect, in: container)
        var positions: [CGFloat] = []
        manager.enumerateLineFragments(forGlyphRange: glyphs) { fragment, _, _, range, _ in
            let baseline = origin.y + fragment.minY + manager.location(forGlyphAt: range.location).y
            positions.append(baseline + Self.ruleBelowBaseline)
        }

        // Carry the same rhythm below the last typed line (and in an empty editor).
        let blankBaseline = origin.y + manager.defaultBaselineOffset(for: font)
            + (Self.lineHeight - manager.defaultLineHeight(for: font)) / 2
        let anchor = positions.last.map { $0 + Self.lineHeight } ?? blankBaseline + Self.ruleBelowBaseline
        let skipped = max(0, ceil((rect.minY - anchor) / Self.lineHeight))
        let next = anchor + skipped * Self.lineHeight
        if next <= rect.maxY {
            positions.append(contentsOf: stride(from: next, through: rect.maxY, by: Self.lineHeight))
        }
        return positions.filter { $0 >= rect.minY && $0 <= rect.maxY }
    }

    override func draw(_ dirtyRect: NSRect) {
        let rules = NSBezierPath()
        for y in rulePositions(in: dirtyRect) {
            rules.move(to: NSPoint(x: 0, y: y))
            rules.line(to: NSPoint(x: bounds.maxX, y: y))
        }
        StationeryTheme.nativeColor(0xE2DDD2).setStroke()
        rules.lineWidth = 1
        rules.stroke()
        super.draw(dirtyRect)
    }
}
