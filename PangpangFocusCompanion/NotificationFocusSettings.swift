import SwiftUI

struct NotificationFocusSettings: View {
    @ObservedObject var automation: NotificationFocusAutomation
    @State private var showsSetup = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("专注时静音通知").font(.system(size: 14, weight: .medium))
                    Text("专注时减少通知打扰，结束后恢复。")
                        .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                }
                Spacer()
                Toggle("专注时静音通知", isOn: Binding(get: { automation.isEnabled }, set: {
                    if $0 && !automation.isConfigured { showsSetup = true }
                    else { automation.setEnabled($0) }
                }))
                    .labelsHidden().toggleStyle(.switch).tint(StationeryTheme.Scene.focus.accent)
                    .disabled(!automation.allowsExecution)
                    .accessibilityIdentifier("guard.notifications.enabled")
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(automation.status).font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("guard.notifications.status")
                Spacer(minLength: 0)
                Button(automation.isConfigured ? "管理设置…" : "开始设置") { showsSetup = true }
                    .buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(StationeryTheme.Scene.focus.accent)
                    .fixedSize().accessibilityIdentifier("guard.notifications.setup")
            }
            if automation.needsCleanup && !automation.isBusy {
                Button("尝试恢复通知", action: automation.recoverNotifications)
                    .font(.system(size: 12)).accessibilityIdentifier("guard.notifications.recover")
            }
        }
        .sheet(isPresented: $showsSetup) {
            NotificationFocusSetupView(automation: automation, onClose: { showsSetup = false })
        }
    }
}

struct NotificationFocusSetupView: View {
    @ObservedObject var automation: NotificationFocusAutomation
    var onClose: () -> Void
    @State var page = 0
    @State private var openedMode = false
    @State private var openedHelper = false
    @State private var testing = false
    @State private var localMessage: String?
    @State private var showsManualRecovery = false
    private var helper: URL? {
        Bundle.main.url(forResource: "Pang 通知助手", withExtension: "shortcut", subdirectory: "NotificationFocus")
    }
    private var recoveryRequired: Bool { automation.needsCleanup && !automation.isBusy }
    private var title: String {
        recoveryRequired ? "先恢复通知，再继续" :
            ["选择要静音的 App", "添加通知助手", "试一下，就准备好了", "可以安心专注了"][page]
    }
    private var detail: String {
        if recoveryRequired { return "上次测试没有完成。\n请在控制中心确认「Pang 专注」已关闭。" }
        switch page {
        case 0: return "新建名为「Pang 专注」的系统模式，\n在「App」里选择「静音部分 App」，加入静音名单。"
        case 1: return "打开我们准备好的通知助手，点「添加」。\n若询问专注模式，选择刚才的「Pang 专注」。"
        case 2: return "测试会短暂开启静音，再恢复通知。\n通过后，下次专注就会自动生效。"
        default: return "专注时自动静音，结束后恢复。\n你原有的工作、睡眠等专注模式会保留。"
        }
    }
    private var primaryTitle: String {
        if recoveryRequired { return "我已关闭 Pang 专注" }
        if automation.isBusy { return page == 1 ? "正在检查…" : "正在测试…" }
        switch page {
        case 0: return openedMode ? "我已设置好，继续" : "打开系统设置"
        case 1: return openedHelper ? "已添加，继续" : "添加通知助手"
        case 2: return automation.needsCleanup ? "先恢复通知" : "测试并开启"
        default: return "完成"
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(0..<3) { index in
                    RoundedRectangle(cornerRadius: StationeryTheme.smallRadius).fill(index <= min(page, 2) ? StationeryTheme.Scene.focus.accent : StationeryTheme.Scene.focus.accent.opacity(0.12))
                        .frame(width: 28, height: 4)
                }
                Spacer()
                Text(page == 3 ? "设置完成" : "第 \(page + 1) 步，共 3 步")
                    .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
            }.accessibilityElement(children: .combine)
            Spacer(minLength: 20)
            Image(systemName: recoveryRequired ? "bell" : ["bell.slash", "square.and.arrow.down", "checkmark.circle", "checkmark.circle.fill"][page])
                .font(.system(size: 38, weight: .light)).foregroundStyle(StationeryTheme.Scene.focus.accent)
                .frame(height: 55).accessibilityHidden(true)
            Text(title).font(.system(size: 22, weight: .semibold)).padding(.top, 14)
                .accessibilityIdentifier("guard.notifications.setupTitle")
            Text(detail).font(.system(size: 14)).foregroundStyle(StationeryTheme.secondary)
                .multilineTextAlignment(.center).lineSpacing(5).padding(.top, 12)
                .fixedSize(horizontal: false, vertical: true)
            if page == 0 && !recoveryRequired {
                Text("只需设置一次。App 管控名单与通知名单分别选择。")
                    .font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary).padding(.top, 12)
            }
            Spacer(minLength: 16)
            if let message = message {
                HStack(alignment: .top, spacing: 8) {
                    if automation.isBusy { ProgressView().controlSize(.small) }
                    Text(message).font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 12)
            }
            if page == 1 && openedHelper && !automation.helperInstalled && !automation.isBusy {
                Button("重新打开添加窗口") {
                    openedHelper = false; performPrimary()
                }.font(.system(size: 12)).buttonStyle(.plain).foregroundStyle(StationeryTheme.Scene.focus.accent)
                    .padding(.bottom, 10)
            }
            Button(action: performPrimary) { Text(primaryTitle).frame(maxWidth: .infinity, minHeight: 30) }
                .buttonStyle(SettingsActionStyle(primary: true))
                .disabled(automation.isBusy || (page == 2 && automation.isFocusActive) ||
                          (page == 1 && helper == nil))
                .accessibilityIdentifier("guard.notifications.setupPrimary")
            HStack {
                if page > 0 && page < 3 {
                    Button("上一步") { page -= 1; localMessage = nil }.buttonStyle(.plain)
                        .disabled(automation.isBusy)
                } else if page == 3 {
                    Button("重新设置") { page = 0 }.buttonStyle(.plain)
                }
                Spacer()
                if page < 3 {
                    Button("稍后设置", action: onClose).buttonStyle(.plain).keyboardShortcut(.cancelAction)
                }
            }.font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary).frame(height: 30).padding(.top, 6)
        }.padding(28).frame(width: 500, height: 430)
            .background { StationeryPaper(scene: .focus).clipShape(RoundedRectangle(cornerRadius: StationeryTheme.largeRadius)) }
            .modifier(StationeryFrame(radius: StationeryTheme.largeRadius)).padding(8)
            .foregroundStyle(StationeryTheme.ink).tint(StationeryTheme.Scene.focus.accent)
            .onAppear { if automation.isConfigured { page = 3 } }
            .onChange(of: automation.helperInstalled) { if $0 && page == 1 { page = 2 } }
            .onChange(of: automation.isConfigured) {
                if $0 && testing { automation.setEnabled(true); page = 3; testing = false }
            }
            .confirmationDialog("确认通知已恢复？", isPresented: $showsManualRecovery, titleVisibility: .visible) {
                Button("已关闭 Pang 专注，继续设置") { automation.confirmManualRecovery() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("请先在菜单栏控制中心确认「Pang 专注」已关闭。保留你原有的工作、睡眠等其他模式。")
            }
    }
    private var message: String? {
        if let localMessage { return localMessage }
        if recoveryRequired { return nil }
        if page == 1 && helper == nil { return "当前安装包缺少通知助手，请更新应用后重试。" }
        if page == 2 && automation.isFocusActive { return "请先完成本轮专注，再测试通知静音。" }
        if (page == 1 && openedHelper) || (page == 2 && testing) || automation.needsCleanup { return automation.status }
        return nil
    }
    private func performPrimary() {
        localMessage = nil
        if recoveryRequired { showsManualRecovery = true; return }
        switch page {
        case 0:
            if openedMode { page = 1 }
            else if let url = URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension"), NSWorkspace.shared.open(url) {
                openedMode = true
            } else { localMessage = "没有打开系统设置，请从苹果菜单进入「系统设置 → 专注模式」。" }
        case 1:
            if openedHelper { automation.checkInstallation() }
            else if let helper, NSWorkspace.shared.open(helper) { openedHelper = true }
            else { localMessage = "没有打开通知助手，请重试添加。" }
        case 2:
            if automation.needsCleanup { automation.recoverNotifications() }
            else { testing = true; automation.testConfiguration() }
        default: onClose()
        }
    }
}
