import AppKit

enum MenuBarBadgeRenderer {
    private static let claudeLogo: NSImage? = loadTemplateLogo(named: "claude-logo")
    private static let openAILogo: NSImage? = loadTemplateLogo(named: "openai-logo")
    private static let geminiLogo: NSImage? = loadTemplateLogo(named: "gemini-logo")

    private static func loadTemplateLogo(named name: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let img = NSImage(contentsOf: url) else {
            return nil
        }
        img.isTemplate = true
        return img
    }

    static func brandImage(for tab: AIProviderTab) -> NSImage? {
        switch tab {
        case .overview: return nil
        case .claude: return claudeLogo
        case .codexDots: return openAILogo
        case .gemini: return geminiLogo
        }
    }

    private static func tintedLogo(_ image: NSImage, color: NSColor) -> NSImage {
        let out = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        out.isTemplate = false
        return out
    }

    private static func accentColor(for provider: QuotaProviderKind, used: Double, warnThreshold: Int, critThreshold: Int, isDark: Bool) -> (logo: NSColor, text: NSColor, isAlert: Bool) {
        if used >= Double(critThreshold) {
            let crit = isDark
                ? NSColor(calibratedRed: 1.0, green: 0.40, blue: 0.49, alpha: 1.0)
                : NSColor(calibratedRed: 0.85, green: 0.14, blue: 0.25, alpha: 1.0)
            return (crit, crit, true)
        }
        if used >= Double(warnThreshold) {
            let warn = isDark
                ? NSColor(calibratedRed: 0.99, green: 0.72, blue: 0.22, alpha: 1.0)
                : NSColor(calibratedRed: 0.82, green: 0.48, blue: 0.02, alpha: 1.0)
            return (warn, warn, true)
        }

        let baseText = isDark
            ? NSColor.white.withAlphaComponent(0.94)
            : NSColor(calibratedWhite: 0.12, alpha: 0.95)
        let brand: NSColor = {
            switch provider {
            case .claude:
                return isDark
                    ? NSColor(calibratedRed: 0.94, green: 0.52, blue: 0.38, alpha: 1.0)
                    : NSColor(calibratedRed: 0.84, green: 0.35, blue: 0.22, alpha: 1.0)
            case .codex:
                return isDark
                    ? NSColor(calibratedRed: 0.18, green: 0.85, blue: 0.62, alpha: 1.0)
                    : NSColor(calibratedRed: 0.05, green: 0.62, blue: 0.42, alpha: 1.0)
            case .gemini:
                return isDark
                    ? NSColor(calibratedRed: 0.36, green: 0.69, blue: 1.0, alpha: 1.0)
                    : NSColor(calibratedRed: 0.13, green: 0.48, blue: 0.88, alpha: 1.0)
            }
        }()
        return (brand, baseText, false)
    }

    static func render(
        claudePercent: Int,
        codexPercent: Int,
        geminiPercent: Int,
        claudeUsed: Double = 0,
        codexUsed: Double = 0,
        geminiUsed: Double = 0,
        mode: MenuBarDisplayMode,
        enabledProviders: Set<QuotaProviderKind> = Set(QuotaProviderKind.allCases),
        style: MenuBarStyle = .monochrome,
        warnThreshold: Int = 85,
        critThreshold: Int = 95,
        isDarkMenuBar: Bool = true
    ) -> NSImage {
        let showBar = (style == .colorMiniBar)
        let isMono = (style == .monochrome)
        let font = NSFont.monospacedDigitSystemFont(ofSize: showBar ? 11.5 : 12, weight: .semibold)

        let iconSize: CGFloat = showBar ? 12 : 13
        let iconTextGap: CGFloat = 3.5
        let itemGap: CGFloat = 8
        let sidePad: CGFloat = 2
        let height: CGFloat = showBar ? 20 : 18

        struct RenderItem {
            let provider: QuotaProviderKind
            let logo: NSImage?
            let usedPercent: Double
            let percentText: String
        }

        // Negative means "no reading yet".
        func label(_ percent: Int) -> String { percent < 0 ? "—" : "\(percent)%" }
        let claudeItem = RenderItem(provider: .claude, logo: claudeLogo, usedPercent: claudeUsed, percentText: label(claudePercent))
        let codexItem = RenderItem(provider: .codex, logo: openAILogo, usedPercent: codexUsed, percentText: label(codexPercent))
        let geminiItem = RenderItem(provider: .gemini, logo: geminiLogo, usedPercent: geminiUsed, percentText: label(geminiPercent))

        var rawItems: [RenderItem] = []
        switch mode {
        case .all:
            if enabledProviders.contains(.claude) { rawItems.append(claudeItem) }
            if enabledProviders.contains(.codex) { rawItems.append(codexItem) }
            if enabledProviders.contains(.gemini) { rawItems.append(geminiItem) }
        case .claudeAndCodex:
            if enabledProviders.contains(.claude) { rawItems.append(claudeItem) }
            if enabledProviders.contains(.codex) { rawItems.append(codexItem) }
        case .claudeOnly:
            if enabledProviders.contains(.claude) { rawItems.append(claudeItem) }
        case .codexOnly:
            if enabledProviders.contains(.codex) { rawItems.append(codexItem) }
        case .geminiOnly:
            if enabledProviders.contains(.gemini) { rawItems.append(geminiItem) }
        }
        if rawItems.isEmpty {
            rawItems = [claudeItem]
        }

        let prepared: [(item: RenderItem, attrText: NSAttributedString, tint: NSColor, textWidth: CGFloat)] = rawItems.map { item in
            let colors = accentColor(
                for: item.provider,
                used: item.usedPercent,
                warnThreshold: warnThreshold,
                critThreshold: critThreshold,
                isDark: isDarkMenuBar
            )
            let fg: NSColor = isMono ? .black : colors.text
            let attr = NSAttributedString(string: item.percentText, attributes: [
                .font: font,
                .foregroundColor: fg
            ])
            return (item, attr, colors.logo, ceil(attr.size().width))
        }

        let contentWidth = prepared.enumerated().reduce(CGFloat(0)) { sum, pair in
            let w = iconSize + iconTextGap + pair.element.textWidth
            let gap = pair.offset < prepared.count - 1 ? itemGap : 0
            return sum + w + gap
        }
        let totalWidth = sidePad + contentWidth + sidePad

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            NSGraphicsContext.current?.imageInterpolation = .high
            var cursorX = sidePad

            for (idx, entry) in prepared.enumerated() {
                let spanStart = cursorX
                let itemWidth = iconSize + iconTextGap + entry.textWidth
                let topShift: CGFloat = showBar ? 2.0 : 0.0

                let iconRect = NSRect(
                    x: cursorX,
                    y: (height - iconSize) / 2.0 + topShift,
                    width: iconSize,
                    height: iconSize
                )
                if let rawLogo = entry.item.logo {
                    if isMono {
                        rawLogo.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                    } else {
                        tintedLogo(rawLogo, color: entry.tint)
                            .draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                    }
                }
                cursorX += iconSize + iconTextGap

                let textSize = entry.attrText.size()
                entry.attrText.draw(at: NSPoint(x: cursorX, y: (height - textSize.height) / 2.0 + 0.5 + topShift))
                cursorX += entry.textWidth

                if showBar {
                    let barHeight: CGFloat = 2.0
                    let trackRect = NSRect(x: spanStart, y: 1.5, width: itemWidth, height: barHeight)
                    let trackColor = isDarkMenuBar
                        ? NSColor.white.withAlphaComponent(0.20)
                        : NSColor.black.withAlphaComponent(0.16)
                    trackColor.setFill()
                    NSBezierPath(roundedRect: trackRect, xRadius: 1, yRadius: 1).fill()

                    let ratio = min(max(entry.item.usedPercent / 100.0, 0), 1)
                    let fillW = max(2.0, itemWidth * ratio)
                    let fillRect = NSRect(x: spanStart, y: 1.5, width: fillW, height: barHeight)
                    entry.tint.setFill()
                    NSBezierPath(roundedRect: fillRect, xRadius: 1, yRadius: 1).fill()
                }

                if idx < prepared.count - 1 {
                    cursorX += itemGap
                }
            }

            return true
        }
        image.isTemplate = isMono
        return image
    }
}
