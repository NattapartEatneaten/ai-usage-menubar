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

    static let claudeAccent = ink(0x974E34, 0xE0AA91)
    static let codexAccent = ink(0x306455, 0x97C6B2)
    static let geminiAccent = ink(0x435F84, 0xA4BEDD)
    static let duetStart = claudeAccent
    static let dotsStart = codexAccent
    static let warning = ink(0x805314, 0xDAB47B)
    static let critical = ink(0xAD3434, 0xF09A95)

    static func statusColor(for usedPercent: Double, base: Color) -> Color {
        usedPercent >= 90 ? critical : base
    }
}

enum Motion {
    static let tabSpring = Animation.easeOut(duration: 0.15)
    static let gaugeSpring = Animation.easeOut(duration: 0.22)
    static let cardSpring = Animation.easeOut(duration: 0.18)
    static let barWave = Animation.easeOut(duration: 0.20)
}

struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct AppMark: View {
    var body: some View {
        Image(systemName: "chart.bar.xaxis")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AITheme.cardBg, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(AITheme.hairline, lineWidth: 0.5))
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
        Panel {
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

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(AITheme.track)
                .overlay(alignment: .leading) {
                    Capsule().fill(color)
                        .frame(width: geo.size.width * min(max(progress, 0), 1))
                        .animation(reduceMotion ? nil : Motion.gaugeSpring, value: progress)
                }
                .overlay(alignment: .leading) {
                    if let paceMarker {
                        Capsule().fill(AITheme.textPrimary)
                            .frame(width: 2, height: 9)
                            .offset(x: (geo.size.width - 2) * min(max(paceMarker, 0), 1))
                    }
                }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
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
