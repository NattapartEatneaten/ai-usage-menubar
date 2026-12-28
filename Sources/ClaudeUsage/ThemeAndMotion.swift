import AppKit
import SwiftUI

enum AITheme {
    static let textPrimary = Color.primary
    static let textSecondary = Color(nsColor: .secondaryLabelColor)
    static let cardBg = Color(nsColor: .controlBackgroundColor)
    static let hairline = Color(nsColor: .separatorColor)
    static let track = Color.primary.opacity(0.09)

    // Separate ink values maintain legibility on light and dark system surfaces.
    private static func ink(_ light: Int, _ dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let rgb = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }

    static let claudeAccent = ink(0xC2410C, 0xFF8A5C)
    static let codexAccent = ink(0x047857, 0x34E5A8)
    static let geminiAccent = ink(0x1D5FE0, 0x66AEFF)
    static let duetStart = ink(0x7C3AED, 0xB794FF)
    static let dotsStart = ink(0x0B7490, 0x3FD8F7)
    static let warning = ink(0x9A5700, 0xFFC14D)
    static let critical = ink(0xC81E3A, 0xFF7A8A)

    static func statusColor(for usedPercent: Double, base: Color) -> Color {
        usedPercent >= 90 ? critical : base
    }
}

enum Motion {
    static let tabSpring = Animation.spring(response: 0.36, dampingFraction: 0.84)
    static let gaugeSpring = Animation.spring(response: 0.70, dampingFraction: 0.86)
    static let cardSpring = Animation.spring(response: 0.40, dampingFraction: 0.86)
    static let barWave = Animation.spring(response: 0.50, dampingFraction: 0.78)
    static let press = Animation.spring(response: 0.24, dampingFraction: 0.72)
    static let drift = Animation.easeInOut(duration: 7).repeatForever(autoreverses: true)
}

struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        RowButtonBody(configuration: configuration)
    }

    private struct RowButtonBody: View {
        let configuration: Configuration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .brightness(isHovered && !configuration.isPressed ? 0.035 : 0)
                .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? 0.975 : 1))
                .opacity(configuration.isPressed && reduceMotion ? 0.65 : 1)
                .animation(reduceMotion ? nil : Motion.press, value: configuration.isPressed)
                .animation(.easeOut(duration: 0.18), value: isHovered)
                .onHover { isHovered = $0 }
        }
    }
}

/// Liquid Glass on macOS 26 and later, a frosted material before that, and a solid card when the
/// user asks for less transparency.
private struct GlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(AITheme.cardBg, in: shape)
                .overlay(shape.strokeBorder(AITheme.hairline, lineWidth: 0.5))
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular.tint(tint?.opacity(0.14)), in: shape)
        } else {
            content
                .background((tint ?? .clear).opacity(0.10), in: shape)
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.38), .white.opacity(0.06)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.7
                    )
                )
        }
    }
}

extension View {
    func glassSurface<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        modifier(GlassSurface(shape: shape, tint: tint))
    }
}

/// Lets neighbouring glass shapes blend and render together where the system supports it.
struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 8) { content() }
        } else {
            content()
        }
    }
}

/// Soft colour behind the glass. It drifts slowly while visible and is still when it is not.
struct GlassBackdrop: View {
    let colors: [Color]
    var isAnimated = false
    /// Sheets need their own base; the popover already has a system material behind it.
    var isOpaque = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @State private var drifts = false

    var body: some View {
        ZStack {
            // The popover stays translucent, with enough base colour to keep text readable on any wallpaper.
            Color(nsColor: .windowBackgroundColor)
                .opacity(isOpaque || reduceTransparency ? 1 : 0.62)
            if !reduceTransparency {
                GeometryReader { geo in
                    let size = max(geo.size.width, geo.size.height)
                    glow(0, size: size)
                        .position(x: geo.size.width * (drifts ? 0.22 : 0.02), y: geo.size.height * (drifts ? 0.02 : 0.14))
                    glow(1, size: size)
                        .position(x: geo.size.width * (drifts ? 0.86 : 1.04), y: geo.size.height * (drifts ? 0.56 : 0.40))
                    glow(2, size: size)
                        .position(x: geo.size.width * (drifts ? 0.34 : 0.14), y: geo.size.height * (drifts ? 0.90 : 1.02))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
        .onAppear { updateDrift() }
        .onChange(of: isAnimated) { updateDrift() }
    }

    private func updateDrift() {
        if isAnimated && !reduceMotion {
            withAnimation(Motion.drift) { drifts = true }
        } else {
            withTransaction(Transaction(animation: nil)) { drifts = false }
        }
    }

    private func glow(_ index: Int, size: CGFloat) -> some View {
        let color = colors[index % colors.count]
        return RadialGradient(
            colors: [color.opacity(colorScheme == .dark ? 0.42 : 0.30), color.opacity(0)],
            center: .center, startRadius: 0, endRadius: size * 0.42
        )
        .frame(width: size, height: size)
    }
}

struct AppMark: View {
    var body: some View {
        Image(systemName: "chart.bar.xaxis")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(
                LinearGradient(
                    colors: [AITheme.claudeAccent, AITheme.duetStart, AITheme.geminiAccent],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
    }
}

struct Panel<Content: View>: View {
    var tint: Color?
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: tint)
    }
}

extension View {
    func controlPill(tint: Color = .clear) -> some View {
        background(tint == .clear ? AITheme.track : tint.opacity(0.1), in: Capsule())
    }
}

struct QuotaSummary: View {
    let title: String
    let window: UsageWindow
    let baseAccent: Color
    var percentStyle: PercentDisplayStyle = .used
    var isThai = false

    var body: some View {
        let amount = percentStyle == .used ? window.clampedUsedPercent : window.remainingPercent
        let color = AITheme.statusColor(for: window.usedPercent, base: baseAccent)
        Panel(tint: color) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline.weight(.medium))
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(Int(amount.rounded()))%")
                        .font(.system(size: 30, weight: .medium)).monospacedDigit()
                        .contentTransition(.numericText())
                    Text(percentStyle == .used ? "used" : "left")
                        .foregroundStyle(.secondary).font(.caption)
                }
                QuotaBar(progress: amount / 100, color: color, paceMarker: window.paceMarker(style: percentStyle))
                HStack(spacing: 6) {
                    Text(window.resetCountdownText()).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    if let runOut = window.runOutDate() {
                        Text(L10n.runsOutAbout(runOut, isThai: isThai)).foregroundStyle(AITheme.warning)
                    }
                }
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .combine)
            .help(L10n.paceMarkerHelp(isThai: isThai))
        }
    }
}

extension UsageWindow {
    func paceMarker(style: PercentDisplayStyle) -> Double? {
        pacePercent().map { style == .used ? $0 / 100 : 1 - $0 / 100 }
    }
}

struct QuotaBar: View {
    let progress: Double
    let color: Color
    /// Share of the window that has passed; a fill beyond it means faster than an even pace.
    var paceMarker: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(AITheme.track)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.62), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * (isRevealed || reduceMotion ? min(max(progress, 0), 1) : 0))
                        .shadow(color: color.opacity(0.45), radius: 4)
                        .animation(reduceMotion ? nil : Motion.gaugeSpring, value: progress)
                }
                .overlay(alignment: .leading) {
                    if let paceMarker {
                        Capsule().fill(AITheme.textPrimary)
                            .frame(width: 2, height: 11)
                            .offset(x: (geo.size.width - 2) * min(max(paceMarker, 0), 1))
                    }
                }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
        .onAppear {
            guard !isRevealed else { return }
            withAnimation(reduceMotion ? nil : Motion.gaugeSpring.delay(0.06)) { isRevealed = true }
        }
    }
}

struct InteractivePromptChartCard: View {
    let title: String
    let todayCount: Int
    let counts: [DailyPromptCount]
    let accent: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredDayId: String?
    @State private var barsRevealed = false

    var body: some View {
        let totalWeek = counts.reduce(0) { $0 + $1.count }
        let maxCount = max(1, counts.map(\.count).max() ?? 1)
        let hoveredDay = counts.first { $0.id == hoveredDayId }

        Panel {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                    Spacer()
                    if let hoveredDay {
                        Text("\(hoveredDay.label) • \(hoveredDay.count)")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(AITheme.textPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.16), in: Capsule())
                            .overlay(Capsule().strokeBorder(accent.opacity(0.32), lineWidth: 0.55))
                            .transition(.opacity)
                    } else if totalWeek == 0 {
                        Text("No CLI activity")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary.opacity(0.65))
                    } else {
                        Text("\(todayCount) today")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                }

                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(counts.enumerated()), id: \.element.id) { idx, day in
                        let ratio = Double(day.count) / Double(maxCount)
                        let isHovered = hoveredDayId == day.id
                        let anyHovered = hoveredDayId != nil
                        let targetHeight: CGFloat = day.count == 0 ? 3 : max(6, 38 * ratio)
                        let displayHeight: CGFloat = (barsRevealed || reduceMotion) ? targetHeight : 3

                        VStack(spacing: 4) {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(AITheme.track)
                                    .frame(height: 38)

                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(accent.opacity(day.count == 0 ? 0.15 : (isHovered ? 1 : 0.72)))
                                    .frame(height: displayHeight)
                                    .animation(
                                        Motion.barWave.delay(reduceMotion ? 0 : Double(idx) * 0.035),
                                        value: barsRevealed
                                    )
                            }
                            .opacity(anyHovered && !isHovered ? 0.68 : 1.0)

                            Text(day.label)
                                .font(.system(size: 9, weight: isHovered ? .semibold : .medium))
                                .foregroundStyle(isHovered ? AITheme.textPrimary : AITheme.textSecondary.opacity(0.8))
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            withAnimation(.easeOut(duration: 0.15)) {
                                if inside {
                                    hoveredDayId = day.id
                                } else if hoveredDayId == day.id {
                                    hoveredDayId = nil
                                }
                            }
                        }
                    }
                }
                .frame(height: 52)
            }
        }
        .onAppear {
            if !barsRevealed {
                barsRevealed = true
            }
        }
    }
}
