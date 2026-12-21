import SwiftUI

enum StationeryTheme {
    static let ink = color(0x2E2723)
    static let secondary = color(0x6B615A)
    static let annotation = color(0x9B9086)
    static let stamp = color(0xC8503E)
    static let card = color(0xFFFDF8)
    static let smallRadius: CGFloat = 6
    static let mediumRadius: CGFloat = 10
    static let largeRadius: CGFloat = 16
    static let lineWidth: CGFloat = 1.5
    static let pressDepth: CGFloat = 2
    static let pressDuration: TimeInterval = 0.09
    static let dotSpacing: CGFloat = 14

    static func color(_ hex: UInt32) -> Color { Color(nsColor: nativeColor(hex)) }

    static func nativeColor(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    enum Scene: String {
        case idle, focus, done, rest

        init(phase: PomodoroPhase, isRestSession: Bool) {
            switch phase {
            case .focus: self = .focus
            case .completed: self = .done
            default: self = isRestSession ? .rest : .idle
            }
        }

        var paper: Color {
            switch self {
            case .idle: return color(0xFAF8F3)
            case .focus: return color(0xF3F6F1)
            case .done: return color(0xFDF7F4)
            case .rest: return color(0xFAF5EC)
            }
        }

        var dots: Color {
            switch self {
            case .idle: return color(0xDFDBD0)
            case .focus: return color(0xCFD7C9)
            case .done: return color(0xEAD4CC)
            case .rest: return color(0xE3D9C8)
            }
        }

        var accent: Color {
            switch self {
            case .idle: return ink
            case .focus: return color(0x2B5243)
            case .done: return stamp
            case .rest: return color(0x8C6D46)
            }
        }

        var caption: String {
            switch self {
            case .idle: return "准备好了就点开始，我陪着你。"
            case .focus: return "你照着自己的节奏来。"
            case .done: return "干得不错，赏你一枚猫爪印。"
            case .rest: return "先歇一歇，像我一样躺平。"
            }
        }
    }
}

struct StationeryPaper: View {
    let scene: StationeryTheme.Scene

    var body: some View {
        Canvas { context, size in
            let spacing = StationeryTheme.dotSpacing
            var dots = Path()
            for y in stride(from: spacing / 2, to: size.height, by: spacing) {
                for x in stride(from: spacing / 2, to: size.width, by: spacing) {
                    dots.addEllipse(in: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4))
                }
            }
            context.fill(dots, with: .color(scene.dots))
        }
        .background(scene.paper)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct StationeryTimer: View {
    let text: String
    let size: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .bold, design: .monospaced))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.68)
    }
}

struct StationeryCat: View {
    let name: String

    // Use folder references so replacing a PNG requires no code or asset-catalog edits.
    private static let images: [String: NSImage] = ["idle", "focus", "done", "rest", "avatar"].reduce(into: [:]) { images, name in
        guard let url = Bundle.main.url(forResource: "pang-\(name)", withExtension: "png", subdirectory: "StationeryCats"),
              let image = NSImage(contentsOf: url) else { return }
        images[name] = image
    }

    var body: some View {
        Group {
            if let image = Self.images[name] {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
            } else {
                GeometryReader { geometry in
                    FocusCat(size: min(geometry.size.width, geometry.size.height) * 0.72)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct StationeryFrame: ViewModifier {
    var fill = StationeryTheme.card
    var radius = StationeryTheme.mediumRadius
    var depth = StationeryTheme.pressDepth

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        content
            .background(fill, in: shape)
            .background { shape.fill(StationeryTheme.ink.opacity(0.19)).offset(x: 1, y: depth) }
            .overlay(shape.strokeBorder(StationeryTheme.ink, lineWidth: StationeryTheme.lineWidth)
                .allowsHitTesting(false))
    }
}

struct StationeryButtonStyle: ButtonStyle {
    var fill = StationeryTheme.card
    var ink = StationeryTheme.ink
    var radius = StationeryTheme.smallRadius
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(StationeryButtonChrome(fill: fill, ink: ink, radius: radius,
                                                           pressed: configuration.isPressed))
    }
}

struct StationeryButtonChrome: ViewModifier {
    let fill: Color
    let ink: Color
    var radius = StationeryTheme.smallRadius
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content.foregroundStyle(ink)
            .modifier(StationeryFrame(fill: fill, radius: radius, depth: pressed ? 0 : StationeryTheme.pressDepth))
            .contentShape(RoundedRectangle(cornerRadius: radius))
            .offset(y: pressed && !reduceMotion ? StationeryTheme.pressDepth : 0)
            .opacity(enabled ? 1 : 0.48)
            .animation(reduceMotion ? nil : .easeOut(duration: StationeryTheme.pressDuration), value: pressed)
    }
}
