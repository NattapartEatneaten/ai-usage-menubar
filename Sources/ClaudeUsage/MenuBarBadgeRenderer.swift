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

    static func render(
        claudePercent: Int,
        codexPercent: Int,
        geminiPercent: Int,
        mode: MenuBarDisplayMode
    ) -> NSImage {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]

        let iconSize: CGFloat = 13
        let iconTextGap: CGFloat = 3.5
        let itemGap: CGFloat = 8
        let sidePad: CGFloat = 2
        let height: CGFloat = 18

        var items: [(logo: NSImage?, text: NSAttributedString)] = []
        switch mode {
        case .all:
            items = [
                (claudeLogo, NSAttributedString(string: "\(claudePercent)%", attributes: attrs)),
                (openAILogo, NSAttributedString(string: "\(codexPercent)%", attributes: attrs)),
                (geminiLogo, NSAttributedString(string: "\(geminiPercent)%", attributes: attrs))
            ]
        case .claudeAndCodex:
            items = [
                (claudeLogo, NSAttributedString(string: "\(claudePercent)%", attributes: attrs)),
                (openAILogo, NSAttributedString(string: "\(codexPercent)%", attributes: attrs))
            ]
        case .claudeOnly:
            items = [(claudeLogo, NSAttributedString(string: "\(claudePercent)%", attributes: attrs))]
        case .codexOnly:
            items = [(openAILogo, NSAttributedString(string: "\(codexPercent)%", attributes: attrs))]
        case .geminiOnly:
            items = [(geminiLogo, NSAttributedString(string: "\(geminiPercent)%", attributes: attrs))]
        }

        let contentWidth = items.enumerated().reduce(CGFloat(0)) { sum, pair in
            let w = iconSize + iconTextGap + ceil(pair.element.text.size().width)
            let gap = pair.offset < items.count - 1 ? itemGap : 0
            return sum + w + gap
        }
        let totalWidth = sidePad + contentWidth + sidePad

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
            NSGraphicsContext.current?.imageInterpolation = .high
            var cursorX = sidePad

            for (idx, item) in items.enumerated() {
                let iconRect = NSRect(x: cursorX, y: (height - iconSize) / 2.0, width: iconSize, height: iconSize)
                item.logo?.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1.0)
                cursorX += iconSize + iconTextGap

                let textSize = item.text.size()
                item.text.draw(at: NSPoint(x: cursorX, y: (height - textSize.height) / 2.0 + 0.5))
                cursorX += ceil(textSize.width)
                if idx < items.count - 1 {
                    cursorX += itemGap
                }
            }

            return true
        }
        image.isTemplate = true
        return image
    }
}
