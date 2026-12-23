import AppKit
import SwiftUI

struct NotificationFocusSettings: View {
    @State private var openingFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("系统专注模式 / 勿扰", systemImage: "moon")
                .font(.system(size: 14, weight: .semibold))
            Text("macOS 不允许第三方 App 直接开关勿扰。专注时可配合系统专注模式使用。")
                .font(.system(size: 12)).foregroundStyle(StationeryTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("打开系统专注模式设置") {
                let url = URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension")!
                openingFailed = !NSWorkspace.shared.open(url)
            }.buttonStyle(SettingsActionStyle())
                .accessibilityIdentifier("guard.openSystemFocus")
            if openingFailed {
                Text("暂时无法打开。可在「系统设置 → 专注模式」中手动开启。")
                    .font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("也可点击屏幕右上角控制中心一键开启勿扰。")
                .font(.system(size: 11)).foregroundStyle(StationeryTheme.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .modifier(StationeryFrame(fill: StationeryTheme.Scene.focus.paper))
    }
}
