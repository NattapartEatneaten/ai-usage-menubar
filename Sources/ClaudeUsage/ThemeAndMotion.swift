import AppKit
import SwiftUI

enum AITheme {
    // Translucent Modern Liquid Glass Palette
    static let glassTintBase = Color.black.opacity(0.36)
    static let cardBg = Color.white.opacity(0.05)
    static let cardElevatedBg = Color.white.opacity(0.08)
    static let cardStroke = Color.white.opacity(0.16)
    static let hairline = Color.white.opacity(0.14)

    static let textPrimary = Color(red: 0.98, green: 0.98, blue: 0.99)      // Crisp frosted white
    static let textSecondary = Color(red: 0.72, green: 0.75, blue: 0.82)    // Cool silver mist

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
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Editorial Line-Art Shapes

private struct TopographicContourShape: Shape {
    let variant: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let shift = CGFloat(variant) * 18.0
        path.move(to: CGPoint(x: w * 0.36 + shift, y: -10))
        path.addCurve(
            to: CGPoint(x: w * 0.72, y: h * 0.24 + shift * 0.45),
            control1: CGPoint(x: w * 0.46, y: h * 0.14),
            control2: CGPoint(x: w * 0.60, y: h * 0.10 + shift * 0.3)
        )
        path.addCurve(
            to: CGPoint(x: w + 14, y: h * 0.38 + shift * 0.6),
            control1: CGPoint(x: w * 0.86, y: h * 0.38 + shift * 0.4),
            control2: CGPoint(x: w * 0.94, y: h * 0.26 + shift * 0.7)
        )
        return path
    }
}

private struct FineStarburstShape: Shape {
    let rays: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outerR = min(rect.width, rect.height) * 0.48
        let shortR = outerR * 0.70
        let innerR = outerR * 0.22

        for i in 0..<rays {
            let angle = (CGFloat(i) * (2.0 * .pi / CGFloat(rays))) + (.pi / CGFloat(rays))
            let rEnd = (i % 2 == 0) ? outerR : shortR
            path.move(to: CGPoint(
                x: center.x + cos(angle) * innerR,
                y: center.y + sin(angle) * innerR
            ))
            path.addLine(to: CGPoint(
                x: center.x + cos(angle) * rEnd,
                y: center.y + sin(angle) * rEnd
            ))
        }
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

// MARK: - Aurora Liquid Glass Backdrop

struct AmbientProviderGlow: View {
    let tab: AIProviderTab
    var isAnimating: Bool = true

    @State private var drawProgress: CGFloat = 0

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
            // Translucent smoke glass veil allowing desktop refraction
            AITheme.glassTintBase

            // 3 layered luminous aurora blooms for frosted refraction
            RadialGradient(
                colors: [primaryColor.opacity(0.28), .clear],
                center: .topLeading,
                startRadius: 8,
                endRadius: 280
            )
            RadialGradient(
                colors: [secondaryColor.opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 260
            )
            RadialGradient(
                colors: [primaryColor.opacity(0.14), secondaryColor.opacity(0.10), .clear],
                center: .bottom,
                startRadius: 15,
                endRadius: 280
            )

            // Delicate floating fine-line art inside the glass
            ZStack(alignment: .topTrailing) {
                ForEach(0..<3, id: \.self) { idx in
                    TopographicContourShape(variant: idx)
                        .trim(from: 0, to: drawProgress)
                        .stroke(
                            Color.white.opacity(0.14 - Double(idx) * 0.035),
                            style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
                        )
                }

                Circle()
                    .trim(from: 0.45, to: 0.45 + 0.35 * drawProgress)
                    .stroke(
                        Color.white.opacity(0.12),
                        style: StrokeStyle(lineWidth: 0.75, lineCap: .round, dash: [2, 5])
                    )
                    .frame(width: 210, height: 210)
                    .offset(x: 78, y: -88)

                FineStarburstShape(rays: 12)
                    .trim(from: 0, to: drawProgress)
                    .stroke(
                        primaryColor.opacity(0.16),
                        style: StrokeStyle(lineWidth: 0.75, lineCap: .round)
                    )
                    .frame(width: 84, height: 84)
                    .offset(x: -14, y: 10)
            }
            .allowsHitTesting(false)
        }
        .animation(Motion.tabSpring, value: tab)
        .onAppear { triggerLineDraw() }
        .onChange(of: tab) { _, _ in triggerLineDraw() }
        .onChange(of: isAnimating) { _, open in
            if open { triggerLineDraw() }
        }
        .ignoresSafeArea()
    }

    private func triggerLineDraw() {
        drawProgress = 0
        withAnimation(Motion.lineDraw) {
            drawProgress = 1
        }
    }
}

// MARK: - Header Emblem & Modern Liquid Glass Surfaces

struct ClaudeHeaderLineEmblem: View {
    let isRefreshing: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(.ultraThinMaterial)
                .frame(width: 34, height: 34)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [AITheme.claudeAccent.opacity(0.22), Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.42), AITheme.claudeAccent.opacity(0.35), Color.white.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.95
                        )
                )
                .shadow(color: Color.black.opacity(0.25), radius: 6, y: 3)

            FineStarburstShape(rays: 10)
                .stroke(
                    AITheme.claudeAccent,
                    style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
                )
                .frame(width: 16, height: 16)
                .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                .animation(
                    isRefreshing
                        ? .linear(duration: 1.4).repeatForever(autoreverses: false)
                        : .easeOut(duration: 0.3),
                    value: isRefreshing
                )
        }
    }
}

struct GlassCard<Content: View>: View {
    var borderGradient: LinearGradient? = nil
    var backgroundGradient: LinearGradient? = nil
    @ViewBuilder var content: () -> Content

    @State private var isHovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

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

                    // Specular top glass sheen fading cleanly into the card
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isHovered ? 0.16 : 0.11),
                                Color.white.opacity(0.02),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: UnitPoint(x: 0.5, y: 0.42)
                        )
                    )
                }
            )
            .overlay(
                shape.strokeBorder(
                    borderGradient ?? LinearGradient(
                        colors: [
                            Color.white.opacity(isHovered ? 0.44 : 0.34),
                            Color.white.opacity(0.08),
                            Color.white.opacity(isHovered ? 0.22 : 0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.95
                )
            )
            .shadow(color: Color.black.opacity(0.24), radius: 10, y: 5)
            .scaleEffect(isHovered ? 1.006 : 1.0)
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
                    Capsule().fill(tint == .clear ? Color.white.opacity(0.06) : tint.opacity(0.18))
                }
            )
            .overlay(
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.36), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.85
                )
            )
    }
}

extension View {
    func glassCapsule(tint: Color = .clear) -> some View {
        modifier(GlassPillModifier(tint: tint))
    }
}

// MARK: - Specular Frosted Arc Gauge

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
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                    Spacer()
                    if let pace = window.pacePercent() {
                        Text("Pace \(Int(pace.rounded()))%")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(AITheme.textSecondary.opacity(0.85))
                    }
                }

                ZStack {
                    // Subtle recessed glass well
                    Circle()
                        .fill(Color.white.opacity(0.035))
                        .frame(width: 82, height: 82)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75)
                        )

                    // 24-tick radial drafting scale
                    Canvas { context, size in
                        let center = CGPoint(x: size.width / 2, y: size.height / 2)
                        let outerR = min(size.width, size.height) / 2 - 2
                        let ticks = 24
                        for i in 0..<ticks {
                            let angle = Double(i) * (2.0 * .pi / Double(ticks)) - .pi / 2
                            let isCardinal = (i % 6 == 0)
                            let tickLen: CGFloat = isCardinal ? 4.5 : 2.3
                            let innerR = outerR - tickLen
                            var tick = Path()
                            tick.move(to: CGPoint(
                                x: center.x + cos(angle) * innerR,
                                y: center.y + sin(angle) * innerR
                            ))
                            tick.addLine(to: CGPoint(
                                x: center.x + cos(angle) * outerR,
                                y: center.y + sin(angle) * outerR
                            ))
                            context.stroke(
                                tick,
                                with: .color(Color.white.opacity(isCardinal ? 0.30 : 0.12)),
                                lineWidth: isCardinal ? 1.05 : 0.7
                            )
                        }
                    }

                    // Track
                    Circle()
                        .stroke(Color.white.opacity(0.09), lineWidth: 6.5)
                        .frame(width: 66, height: 66)

                    // Active luminous stroke
                    Circle()
                        .trim(from: 0, to: max(0.01, animatedProgress))
                        .stroke(
                            AngularGradient(
                                colors: [activeColor.opacity(0.70), activeColor, activeColor.opacity(0.95)],
                                center: .center,
                                startAngle: .degrees(0),
                                endAngle: .degrees(360)
                            ),
                            style: StrokeStyle(lineWidth: 6.5, lineCap: .round)
                        )
                        .frame(width: 66, height: 66)
                        .rotationEffect(.degrees(-90))
                        .shadow(color: activeColor.opacity(0.42), radius: 6)

                    // Radial pace needle tick
                    if let pace = window.pacePercent() {
                        let angle = Angle.degrees((pace / 100.0) * 360.0 - 90.0)
                        GeometryReader { geo in
                            let r = 33.0
                            let cx = geo.size.width / 2.0
                            let cy = geo.size.height / 2.0
                            Path { p in
                                p.move(to: CGPoint(x: cx + (r - 4) * cos(angle.radians), y: cy + (r - 4) * sin(angle.radians)))
                                p.addLine(to: CGPoint(x: cx + (r + 4) * cos(angle.radians), y: cy + (r + 4) * sin(angle.radians)))
                            }
                            .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        }
                    }

                    VStack(spacing: 1) {
                        let primaryVal = percentStyle == .used
                            ? Int(window.clampedUsedPercent.rounded())
                            : Int(window.remainingPercent.rounded())
                        let secondaryText = percentStyle == .used
                            ? "\(Int(window.remainingPercent.rounded()))% left"
                            : "\(Int(window.clampedUsedPercent.rounded()))% used"

                        Text("\(primaryVal)%")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(AITheme.textPrimary)
                            .contentTransition(.numericText())
                        Text(secondaryText)
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundStyle(activeColor)
                    }
                }
                .frame(width: 82, height: 82)
                .padding(.vertical, 1)

                Text(window.resetCountdownText())
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary)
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

// MARK: - Liquid Glass Progress Meter

struct ShimmerProgressBar: View {
    let progress: Double
    let gradient: LinearGradient
    let glowColor: Color
    var isAnimating: Bool = true

    @State private var animatedFill: Double = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = (timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.0)) / 3.0

            GeometryReader { geo in
                let fillWidth = max(10, geo.size.width * min(max(animatedFill, 0), 1))

                ZStack(alignment: .leading) {
                    // Frosted glass trough
                    Capsule()
                        .fill(Color.black.opacity(0.24))
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.06)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.8
                                )
                        )

                    ForEach([0.25, 0.50, 0.75], id: \.self) { mark in
                        Rectangle()
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 0.75, height: 10)
                            .offset(x: geo.size.width * mark)
                    }

                    // Liquid luminous fill with glass top highlight
                    Capsule()
                        .fill(gradient)
                        .frame(width: fillWidth)
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.32), .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        )
                        .overlay(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.clear, Color.white.opacity(0.45), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: 44)
                                .offset(x: (phase * (fillWidth + 60)) - 30)
                                .mask(Capsule().frame(width: fillWidth))
                        )
                        .shadow(color: glowColor.opacity(0.48), radius: 6, y: 1)
                }
            }
        }
        .frame(height: 10)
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
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                    Spacer()
                    if let hoveredDay {
                        Text("\(hoveredDay.label) • \(hoveredDay.count) prompts")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(AITheme.textPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(accent.opacity(0.28), in: Capsule())
                            .transition(.opacity)
                    } else if totalWeek == 0 {
                        Text("No CLI prompts this week")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary.opacity(0.75))
                    } else {
                        Text("\(todayCount) today")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(accent)
                    }
                }

                ZStack(alignment: .bottom) {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 39))
                        p.addLine(to: CGPoint(x: 348, y: 39))
                    }
                    .stroke(AITheme.hairline, style: StrokeStyle(lineWidth: 0.7, dash: [2, 4]))

                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(counts) { day in
                            let ratio = Double(day.count) / Double(maxCount)
                            let isHovered = hoveredDayId == day.id
                            VStack(spacing: 4) {
                                Spacer(minLength: 0)
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                accent.opacity(day.count == 0 ? 0.25 : (isHovered ? 1.0 : 0.84)),
                                                accent.opacity(day.count == 0 ? 0.12 : (isHovered ? 0.48 : 0.26))
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .overlay(alignment: .top) {
                                        Capsule()
                                            .fill(isHovered ? Color.white : accent.opacity(day.count == 0 ? 0.45 : 1.0))
                                            .frame(height: isHovered ? 2.0 : 1.3)
                                    }
                                    .frame(height: day.count == 0 ? 4 : max(6, 38 * ratio))
                                    .shadow(color: isHovered ? accent.opacity(0.45) : .clear, radius: 5)
                                Text(day.label)
                                    .font(.system(size: 9, weight: isHovered ? .bold : .medium))
                                    .foregroundStyle(isHovered ? AITheme.textPrimary : AITheme.textSecondary)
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
                }
                .frame(height: 52)
            }
        }
    }
}
