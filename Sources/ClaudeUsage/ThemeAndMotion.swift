import AppKit
import SwiftUI

enum AITheme {
    // Minimal Glass Palette (Alcove / Raycast / Liquid Glass)
    static let glassTintBase = Color(red: 0.04, green: 0.045, blue: 0.065).opacity(0.46)
    static let cardBg = Color.white.opacity(0.036)
    static let cardElevatedBg = Color.white.opacity(0.062)
    static let cardStroke = Color.white.opacity(0.14)
    static let hairline = Color.white.opacity(0.09)

    static let textPrimary = Color(red: 0.97, green: 0.975, blue: 0.99)
    static let textSecondary = Color(red: 0.65, green: 0.68, blue: 0.75)

    static let claudeAccent = Color(red: 0.91, green: 0.50, blue: 0.38)     // #E87F61 Coral
    static let duetStart = Color(red: 0.34, green: 0.58, blue: 1.00)        // #5794FF Sapphire
    static let duetEnd = Color(red: 0.65, green: 0.48, blue: 0.98)          // #A67BFA Violet
    static let codexAccent = Color(red: 0.20, green: 0.82, blue: 0.58)      // #33D194 Emerald
    static let dotsStart = Color(red: 0.22, green: 0.88, blue: 0.96)        // #38E0F5 Cyan
    static let dotsEnd = Color(red: 0.52, green: 0.56, blue: 0.99)          // #858FFC Indigo
    static let geminiAccent = Color(red: 0.45, green: 0.69, blue: 1.00)     // #73B0FF Sky Blue

    static let warning = Color(red: 0.98, green: 0.68, blue: 0.20)
    static let critical = Color(red: 0.99, green: 0.43, blue: 0.52)

    static func statusColor(for usedPercent: Double, base: Color) -> Color {
        if usedPercent >= 90 { return critical }
        if usedPercent >= 75 { return warning }
        return base
    }
}

enum Motion {
    static let tabSpring = Animation.spring(response: 0.36, dampingFraction: 0.84)
    static let gaugeSpring = Animation.spring(response: 0.68, dampingFraction: 0.82)
    static let cardSpring = Animation.spring(response: 0.42, dampingFraction: 0.80)
    static let lineDraw = Animation.easeOut(duration: 0.85)
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Editorial Line-Art Shapes

private struct SparkFourShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cx = rect.midX
        let cy = rect.midY
        let r = min(rect.width, rect.height) * 0.48
        let inner = r * 0.26

        path.move(to: CGPoint(x: cx, y: cy - r))
        path.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + inner, y: cy + inner))
        path.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - inner, y: cy - inner))
        path.closeSubpath()
        return path
    }
}

private struct GeminiPrismShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.44
        let ry = rect.height * 0.44
        let inner = rect.width * 0.15

        path.move(to: CGPoint(x: cx, y: cy - ry))
        path.addQuadCurve(to: CGPoint(x: cx + rx, y: cy), control: CGPoint(x: cx + inner * 0.6, y: cy - inner * 0.6))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy + ry), control: CGPoint(x: cx + inner * 0.6, y: cy + inner * 0.6))
        path.addQuadCurve(to: CGPoint(x: cx - rx, y: cy), control: CGPoint(x: cx - inner * 0.6, y: cy + inner * 0.6))
        path.addQuadCurve(to: CGPoint(x: cx, y: cy - ry), control: CGPoint(x: cx - inner * 0.6, y: cy - inner * 0.6))

        path.move(to: CGPoint(x: cx, y: cy - ry * 0.65))
        path.addLine(to: CGPoint(x: cx + rx * 0.65, y: cy))
        path.addLine(to: CGPoint(x: cx, y: cy + ry * 0.65))
        path.addLine(to: CGPoint(x: cx - rx * 0.65, y: cy))
        path.closeSubpath()
        return path
    }
}

// MARK: - Serene Minimal Glass Backdrop

struct AmbientProviderGlow: View {
    let tab: AIProviderTab
    var isAnimating: Bool = true

    private var primaryColor: Color {
        switch tab {
        case .overview: return AITheme.claudeAccent
        case .claude: return AITheme.claudeAccent
        case .codexDots: return AITheme.dotsStart
        case .gemini: return AITheme.geminiAccent
        }
    }

    private var secondaryColor: Color {
        switch tab {
        case .overview: return AITheme.duetStart
        case .claude: return AITheme.duetEnd
        case .codexDots: return AITheme.dotsEnd
        case .gemini: return AITheme.duetEnd
        }
    }

    var body: some View {
        ZStack {
            AITheme.glassTintBase

            RadialGradient(
                colors: [primaryColor.opacity(0.15), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 310
            )
            RadialGradient(
                colors: [secondaryColor.opacity(0.11), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 290
            )
        }
        .animation(Motion.tabSpring, value: tab)
        .ignoresSafeArea()
    }
}

// MARK: - Header Emblem & Minimal Glass Surfaces

struct ClaudeHeaderLineEmblem: View {
    let isRefreshing: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(width: 28, height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.6
                        )
                )

            ZStack {
                Circle()
                    .trim(from: 0.56, to: 0.82)
                    .stroke(AITheme.claudeAccent, style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                Circle()
                    .trim(from: 0.90, to: 1.16)
                    .stroke(AITheme.geminiAccent, style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                Circle()
                    .trim(from: 0.22, to: 0.48)
                    .stroke(AITheme.codexAccent, style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
            }
            .frame(width: 17, height: 17)
            .rotationEffect(.degrees(isRefreshing ? 360 : 0))
            .animation(
                isRefreshing
                    ? .linear(duration: 1.2).repeatForever(autoreverses: false)
                    : .easeOut(duration: 0.3),
                value: isRefreshing
            )

            SparkFourShape()
                .fill(Color.white.opacity(0.92))
                .frame(width: 7, height: 7)
        }
    }
}

struct GlassCard<Content: View>: View {
    var borderGradient: LinearGradient? = nil
    var backgroundGradient: LinearGradient? = nil
    @ViewBuilder var content: () -> Content

    @State private var isHovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        content()
            .padding(13)
            .background(
                ZStack {
                    shape.fill(.ultraThinMaterial)

                    if let backgroundGradient {
                        shape.fill(backgroundGradient)
                    } else {
                        shape.fill(AITheme.cardBg)
                    }

                    // Delicate top specular sheen fading cleanly
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isHovered ? 0.085 : 0.055),
                                Color.white.opacity(0.01),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: UnitPoint(x: 0.5, y: 0.30)
                        )
                    )
                }
            )
            .overlay(
                shape.strokeBorder(
                    borderGradient ?? LinearGradient(
                        colors: [
                            Color.white.opacity(isHovered ? 0.30 : 0.19),
                            Color.white.opacity(0.04),
                            Color.white.opacity(isHovered ? 0.14 : 0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.6
                )
            )
            .shadow(color: Color.black.opacity(0.14), radius: 6, y: 2)
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.18)) {
                    isHovered = hovering
                }
            }
    }
}

struct GlassPillModifier: ViewModifier {
    var tint: Color = .clear

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(tint == .clear ? Color.white.opacity(0.045) : tint.opacity(0.13))
                }
            )
            .overlay(
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.6
                )
            )
    }
}

extension View {
    func glassCapsule(tint: Color = .clear) -> some View {
        modifier(GlassPillModifier(tint: tint))
    }
}

// MARK: - Minimal Frosted Arc Gauge

struct AnimatedArcGauge: View {
    let title: String
    let window: UsageWindow
    let baseAccent: Color
    var percentStyle: PercentDisplayStyle = .used

    @State private var animatedProgress: Double = 0

    private var clampedProgress: Double {
        switch percentStyle {
        case .used: return window.clampedUsedPercent / 100.0
        case .remaining: return window.remainingPercent / 100.0
        }
    }

    private var activeColor: Color {
        AITheme.statusColor(for: window.usedPercent, base: baseAccent)
    }

    var body: some View {
        GlassCard {
            VStack(spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                    Spacer()
                    if let pace = window.pacePercent() {
                        let delta = window.clampedUsedPercent - pace
                        let verdict: (text: String, color: Color) = {
                            if delta >= 12 {
                                return ("+\(Int(delta.rounded()))% fast", window.clampedUsedPercent >= 90 ? AITheme.critical : AITheme.warning)
                            } else if delta <= -10 {
                                return ("\(Int(delta.rounded()))% safe", AITheme.codexAccent)
                            } else {
                                return ("On pace", AITheme.textSecondary.opacity(0.8))
                            }
                        }()
                        Text(verdict.text)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(verdict.color)
                    }
                }

                ZStack {
                    // Translucent glass ring track
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 5.5)
                        .frame(width: 64.5, height: 64.5)

                    // Active smooth luminous stroke
                    Circle()
                        .trim(from: 0, to: max(0.01, animatedProgress))
                        .stroke(
                            AngularGradient(
                                colors: [activeColor.opacity(0.75), activeColor, activeColor.opacity(0.95)],
                                center: .center,
                                startAngle: .degrees(0),
                                endAngle: .degrees(360)
                            ),
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                        )
                        .frame(width: 64.5, height: 64.5)
                        .rotationEffect(.degrees(-90))
                        .shadow(color: activeColor.opacity(0.32), radius: 5)

                    // Minimalist luminous pace dot on ring circumference
                    if let pace = window.pacePercent() {
                        let angle = Angle.degrees((pace / 100.0) * 360.0 - 90.0)
                        let r = 32.25
                        Circle()
                            .fill(Color.white.opacity(0.96))
                            .frame(width: 4.5, height: 4.5)
                            .shadow(color: Color.white.opacity(0.7), radius: 2)
                            .offset(
                                x: r * CGFloat(cos(angle.radians)),
                                y: r * CGFloat(sin(angle.radians))
                            )
                    }

                    VStack(spacing: 1) {
                        let primaryVal = percentStyle == .used
                            ? Int(window.clampedUsedPercent.rounded())
                            : Int(window.remainingPercent.rounded())
                        let secondaryText = percentStyle == .used
                            ? "\(Int(window.remainingPercent.rounded()))% left"
                            : "\(Int(window.clampedUsedPercent.rounded()))% used"

                        Text("\(primaryVal)%")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(AITheme.textPrimary)
                            .contentTransition(.numericText())
                        Text(secondaryText)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(activeColor)
                    }
                }
                .frame(width: 70, height: 70)
                .padding(.vertical, 2)

                Text(window.resetCountdownText())
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary.opacity(0.85))
                    .lineLimit(1)
            }
        }
        .onAppear {
            withAnimation(Motion.gaugeSpring) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: window.usedPercent) { _, _ in
            withAnimation(Motion.gaugeSpring) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: percentStyle) { _, _ in
            withAnimation(Motion.gaugeSpring) {
                animatedProgress = clampedProgress
            }
        }
    }
}

// MARK: - Slim Minimal Glass Progress Meter

struct ShimmerProgressBar: View {
    let progress: Double
    let gradient: LinearGradient
    let glowColor: Color
    var isAnimating: Bool = true

    @State private var animatedFill: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = (timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.2)) / 3.2

            GeometryReader { geo in
                let fillWidth = max(6, geo.size.width * min(max(animatedFill, 0), 1))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5)
                        )

                    Capsule()
                        .fill(gradient)
                        .frame(width: fillWidth)
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, Color.white.opacity(0.30), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: 38)
                                .offset(x: (phase * (fillWidth + 52)) - 26)
                                .mask(Capsule().frame(width: fillWidth))
                        )
                        .shadow(color: glowColor.opacity(0.28), radius: 4, y: 1)
                }
            }
        }
        .frame(height: 6)
        .onAppear {
            withAnimation(Motion.gaugeSpring) {
                animatedFill = progress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(Motion.gaugeSpring) {
                animatedFill = newValue
            }
        }
    }
}

// MARK: - Hero Card Line-Art Motifs

struct DuetHarmonicWaveArt: View {
    var isAnimating: Bool = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate * 1.15
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let midY = h * 0.54

                var wave1 = Path()
                var wave2 = Path()
                let steps = 64
                for step in 0...steps {
                    let u = Double(step) / Double(steps)
                    let x = u * w
                    let y1 = midY + sin(u * .pi * 3.0 + phase) * 9.0
                    let y2 = midY + cos(u * .pi * 2.5 - phase * 0.85) * 7.5
                    let pt1 = CGPoint(x: x, y: y1)
                    let pt2 = CGPoint(x: x, y: y2)
                    if step == 0 {
                        wave1.move(to: pt1)
                        wave2.move(to: pt2)
                    } else {
                        wave1.addLine(to: pt1)
                        wave2.addLine(to: pt2)
                    }
                }

                context.stroke(wave1, with: .color(AITheme.claudeAccent.opacity(0.22)), lineWidth: 0.9)
                context.stroke(wave2, with: .color(AITheme.duetStart.opacity(0.28)), lineWidth: 0.9)
            }
        }
        .allowsHitTesting(false)
    }
}

struct OrbitingDotsEmblem: View {
    var isAnimating: Bool = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let angle1 = t * 1.25
            let angle2 = t * 1.25 + (2.0 * .pi / 3.0)
            let angle3 = t * 1.25 + (4.0 * .pi / 3.0)
            let pulse = 0.88 + 0.12 * sin(t * 2.2)

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [AITheme.dotsStart.opacity(0.26 * pulse), .clear],
                            center: .center,
                            startRadius: 2,
                            endRadius: 20
                        )
                    )
                    .frame(width: 40, height: 40)

                Circle()
                    .strokeBorder(
                        Color.white.opacity(0.22),
                        style: StrokeStyle(lineWidth: 0.8, dash: [2, 3])
                    )
                    .frame(width: 28, height: 28)

                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let r: CGFloat = 13.5
                    let pts = [angle1, angle2, angle3].map { a in
                        CGPoint(x: center.x + r * CGFloat(cos(a)), y: center.y + r * CGFloat(sin(a)))
                    }
                    var lines = Path()
                    lines.move(to: pts[0])
                    lines.addLine(to: pts[1])
                    lines.addLine(to: pts[2])
                    lines.closeSubpath()
                    for pt in pts {
                        lines.move(to: center)
                        lines.addLine(to: pt)
                    }
                    context.stroke(lines, with: .color(AITheme.dotsStart.opacity(0.34)), lineWidth: 0.75)
                }
                .frame(width: 40, height: 40)

                orbitDot(color: AITheme.dotsStart, angle: angle1, radius: 13.5)
                orbitDot(color: AITheme.dotsEnd, angle: angle2, radius: 13.5)
                orbitDot(color: AITheme.codexAccent, angle: angle3, radius: 13.5)

                Circle()
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 4.5, height: 4.5)
                    .shadow(color: AITheme.dotsStart, radius: 4)
            }
            .frame(width: 40, height: 40)
        }
    }

    private func orbitDot(color: Color, angle: Double, radius: CGFloat) -> some View {
        Circle()
            .fill(color)
            .frame(width: 6, height: 6)
            .shadow(color: color.opacity(0.85), radius: 3.5)
            .offset(
                x: radius * CGFloat(cos(angle)),
                y: radius * CGFloat(sin(angle))
            )
    }
}

struct GeminiPrismLineArt: View {
    var isAnimating: Bool = true
    @State private var drawProgress: CGFloat = 0

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    AITheme.geminiAccent.opacity(0.32),
                    style: StrokeStyle(lineWidth: 0.75, dash: [1.5, 2.5])
                )
                .frame(width: 28, height: 28)

            GeminiPrismShape()
                .trim(from: 0, to: drawProgress)
                .stroke(
                    LinearGradient(
                        colors: [AITheme.geminiAccent, AITheme.duetEnd],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 24, height: 24)
        }
        .onAppear { animate() }
        .onChange(of: isAnimating) { _, open in
            if open { animate() }
        }
    }

    private func animate() {
        drawProgress = 0
        withAnimation(Motion.lineDraw) {
            drawProgress = 1
        }
    }
}

// MARK: - Choreographed Staggered Entrance

struct StaggeredEditorialModifier: ViewModifier {
    let index: Int
    let trigger: AIProviderTab

    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 8)
            .onAppear { runStagger() }
            .onChange(of: trigger) { _, _ in runStagger() }
    }

    private func runStagger() {
        appeared = false
        withAnimation(Motion.cardSpring.delay(Double(index) * 0.05)) {
            appeared = true
        }
    }
}

extension View {
    func staggeredCard(index: Int, trigger: AIProviderTab) -> some View {
        modifier(StaggeredEditorialModifier(index: index, trigger: trigger))
    }
}

// MARK: - Interactive Hover-Scrub Activity Chart

struct InteractivePromptChartCard: View {
    let title: String
    let todayCount: Int
    let counts: [DailyPromptCount]
    let accent: Color

    @State private var hoveredDayId: String?

    var body: some View {
        let totalWeek = counts.reduce(0) { $0 + $1.count }
        let maxCount = max(1, counts.map(\.count).max() ?? 1)
        let hoveredDay = counts.first { $0.id == hoveredDayId }

        GlassCard {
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
                    ForEach(counts) { day in
                        let ratio = Double(day.count) / Double(maxCount)
                        let isHovered = hoveredDayId == day.id
                        VStack(spacing: 4) {
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color.white.opacity(0.05))
                                    .frame(height: 38)

                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                accent.opacity(day.count == 0 ? 0.14 : (isHovered ? 0.95 : 0.72)),
                                                accent.opacity(day.count == 0 ? 0.06 : (isHovered ? 0.45 : 0.22))
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(height: day.count == 0 ? 3 : max(6, 38 * ratio))
                                    .shadow(color: isHovered ? accent.opacity(0.32) : .clear, radius: 4)
                            }
                            Text(day.label)
                                .font(.system(size: 9, weight: isHovered ? .semibold : .medium))
                                .foregroundStyle(isHovered ? AITheme.textPrimary : AITheme.textSecondary.opacity(0.8))
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .onHover { inside in
                            withAnimation(.easeOut(duration: 0.14)) {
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
    }
}
