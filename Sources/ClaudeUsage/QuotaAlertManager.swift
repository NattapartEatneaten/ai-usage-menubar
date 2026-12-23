import AppKit
import Foundation
import UserNotifications

enum QuotaProviderKind: String, CaseIterable, Sendable {
    case claude
    case codex
    case gemini

    var displayName: String {
        switch self {
        case .claude: return "Claude"
        case .codex: return "Codex"
        case .gemini: return "Gemini"
        }
    }

    var tab: AIProviderTab {
        switch self {
        case .claude: return .claude
        case .codex: return .codexDots
        case .gemini: return .gemini
        }
    }

    var logoResourceName: String {
        switch self {
        case .claude: return "claude-logo"
        case .codex: return "openai-logo"
        case .gemini: return "gemini-logo"
        }
    }

    var brandColor: NSColor {
        switch self {
        case .claude: return NSColor(calibratedRed: 0.91, green: 0.50, blue: 0.38, alpha: 1.0)
        case .codex: return NSColor(calibratedRed: 0.20, green: 0.82, blue: 0.58, alpha: 1.0)
        case .gemini: return NSColor(calibratedRed: 0.37, green: 0.64, blue: 1.00, alpha: 1.0)
        }
    }
}

@MainActor
final class QuotaAlertManager {
    static let shared = QuotaAlertManager()

    private let stateKey = "quotaAlert.lastStates"
    private let resetKey = "quotaAlert.lastResets"

    private init() {}

    enum AlertEvent: Equatable {
        case warn
        case critical
        case reset
    }

    /// Decides what to send for one quota window and the level to remember.
    /// A window re-arms when its reset time moves on to a new cycle, or when usage falls well
    /// below the warning line (the 10-point gap stops repeats while usage hovers around it).
    nonisolated static func nextAlert(
        used: Double,
        previousLevel: Int,
        resetsAt: Date?,
        previousResetsAt: Date?,
        windowSeconds: Double,
        warnThreshold: Int,
        critThreshold: Int
    ) -> (event: AlertEvent?, level: Int) {
        let level = used >= Double(critThreshold) ? 2 : (used >= Double(warnThreshold) ? 1 : 0)
        let startedNewCycle: Bool = {
            guard let resetsAt, let previousResetsAt else { return false }
            return resetsAt.timeIntervalSince(previousResetsAt) > windowSeconds / 2
        }()
        let rearmed = startedNewCycle || used < Double(warnThreshold - 10)
        let baseline = rearmed ? 0 : previousLevel

        if level > baseline {
            return (level == 2 ? .critical : .warn, level)
        }
        if rearmed && previousLevel >= 1 {
            // A drop alone can come from raising the threshold, so announce only a real reset.
            return (startedNewCycle || used < 10 ? .reset : nil, 0)
        }
        return (nil, baseline)
    }

    func requestPermissionIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }

    func evaluate(
        claude: ClaudeUsageState,
        codex: CodexUsageState,
        gemini: GeminiUsageState,
        enabledProviders: Set<QuotaProviderKind> = Set(QuotaProviderKind.allCases),
        warnThreshold: Int = 85,
        critThreshold: Int = 95,
        notifyOnReset: Bool = true,
        isThai: Bool = false
    ) {
        guard Bundle.main.bundleIdentifier != nil else { return }

        struct Bucket {
            let key: String
            let provider: QuotaProviderKind
            let windowLabel: String
            let window: UsageWindow
        }

        var buckets: [Bucket] = []

        if enabledProviders.contains(.claude),
           claude.lastUpdated != nil,
           claude.error == nil,
           claude.dataSource != "Offline",
           claude.dataSource != "Loading..." {
            buckets.append(Bucket(key: "claude.5h", provider: .claude, windowLabel: "5h Session", window: claude.fiveHour))
            buckets.append(Bucket(key: "claude.7d", provider: .claude, windowLabel: "Weekly Quota", window: claude.sevenDay))
        }

        if enabledProviders.contains(.codex),
           codex.lastUpdated != nil,
           codex.error == nil,
           codex.dataSource == "Live ChatGPT" {
            buckets.append(Bucket(key: "codex.5h", provider: .codex, windowLabel: "5h Shared", window: codex.fiveHour))
            buckets.append(Bucket(key: "codex.7d", provider: .codex, windowLabel: "Weekly Shared", window: codex.sevenDay))
        }

        if enabledProviders.contains(.gemini), gemini.hasLiveQuota {
            buckets.append(Bucket(key: "gemini.5h", provider: .gemini, windowLabel: "5h Quota", window: gemini.geminiFiveHour))
            buckets.append(Bucket(key: "gemini.7d", provider: .gemini, windowLabel: "Weekly Quota", window: gemini.geminiWeekly))
        }

        let backupHintByProvider = buildBackupHints(
            claude: claude,
            codex: codex,
            gemini: gemini,
            enabledProviders: enabledProviders,
            isThai: isThai
        )
        var prevStates = UserDefaults.standard.dictionary(forKey: stateKey) as? [String: Int] ?? [:]
        var prevResets = UserDefaults.standard.dictionary(forKey: resetKey) as? [String: Date] ?? [:]

        for bucket in buckets {
            let used = bucket.window.clampedUsedPercent
            let prevLevel = prevStates[bucket.key] ?? 0
            let usedInt = Int(used.rounded())
            let leftInt = max(0, 100 - usedInt)
            let resetText = bucket.window.resetCountdownText()

            let (event, newLevel) = Self.nextAlert(
                used: used,
                previousLevel: prevLevel,
                resetsAt: bucket.window.resetsAt,
                previousResetsAt: prevResets[bucket.key],
                windowSeconds: bucket.window.windowSeconds,
                warnThreshold: warnThreshold,
                critThreshold: critThreshold
            )

            if event == .warn || event == .critical {
                let isCritical = (event == .critical)
                let title = L10n.alertTitle(
                    provider: bucket.provider,
                    usedPercent: usedInt,
                    isCritical: isCritical,
                    isThai: isThai
                )
                let subtitle = L10n.alertSubtitle(
                    windowLabel: bucket.windowLabel,
                    leftPercent: leftInt,
                    resetText: resetText,
                    isThai: isThai
                )
                let backup = backupHintByProvider[bucket.provider] ?? L10n.alertDefaultBody(isThai: isThai)

                sendNotification(
                    id: "\(bucket.key).\(isCritical ? "crit" : "warn")",
                    provider: bucket.provider,
                    usedPercent: usedInt,
                    isCritical: isCritical,
                    warnThreshold: warnThreshold,
                    title: title,
                    subtitle: subtitle,
                    body: backup
                )
            } else if notifyOnReset && event == .reset {
                sendNotification(
                    id: "\(bucket.key).reset",
                    provider: bucket.provider,
                    usedPercent: usedInt,
                    isCritical: false,
                    warnThreshold: warnThreshold,
                    title: L10n.alertResetTitle(provider: bucket.provider, isThai: isThai),
                    subtitle: L10n.alertResetSubtitle(windowLabel: bucket.windowLabel, leftPercent: leftInt, isThai: isThai),
                    body: L10n.alertResetBody(provider: bucket.provider, usedPercent: usedInt, isThai: isThai)
                )
            }

            prevStates[bucket.key] = newLevel
            if let resetsAt = bucket.window.resetsAt {
                prevResets[bucket.key] = resetsAt
            }
        }

        UserDefaults.standard.set(prevStates, forKey: stateKey)
        UserDefaults.standard.set(prevResets, forKey: resetKey)
    }

    func sendTestNotification(
        for provider: QuotaProviderKind,
        usedPercent: Int,
        isThai: Bool = false,
        warnThreshold: Int = 85,
        critThreshold: Int = 95
    ) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        requestPermissionIfNeeded()

        let isCritical = usedPercent >= critThreshold
        let leftInt = max(0, 100 - usedPercent)
        let title = L10n.alertTitle(provider: provider, usedPercent: usedPercent, isCritical: isCritical, isThai: isThai)
        let subtitle = L10n.alertSubtitle(windowLabel: "Weekly Quota", leftPercent: leftInt, resetText: "Resets 2h 40m", isThai: isThai)
        let body = L10n.alertTestBody(provider: provider, isThai: isThai)

        sendNotification(
            id: "test.\(provider.rawValue).\(Int(Date().timeIntervalSince1970))",
            provider: provider,
            usedPercent: usedPercent,
            isCritical: isCritical,
            warnThreshold: warnThreshold,
            title: title,
            subtitle: subtitle,
            body: body
        )
    }

    private func buildBackupHints(
        claude: ClaudeUsageState,
        codex: CodexUsageState,
        gemini: GeminiUsageState,
        enabledProviders: Set<QuotaProviderKind>,
        isThai: Bool
    ) -> [QuotaProviderKind: String] {
        let cLeft = Int(min(claude.fiveHour.remainingPercent, claude.sevenDay.remainingPercent).rounded())
        let xLeft = Int(min(codex.fiveHour.remainingPercent, codex.sevenDay.remainingPercent).rounded())
        let gLeft = Int(min(gemini.geminiFiveHour.remainingPercent, gemini.geminiWeekly.remainingPercent).rounded())

        let claudeBackup = L10n.alertBackupHintClaude(
            codexLeft: (enabledProviders.contains(.codex) && codex.dataSource == "Live ChatGPT") ? xLeft : nil,
            geminiLeft: (enabledProviders.contains(.gemini) && gemini.hasLiveQuota) ? gLeft : nil,
            duetRemainingUSD: claude.duet?.remainingUSD,
            isThai: isThai
        )

        let useGeminiForCodex = enabledProviders.contains(.gemini) && gemini.hasLiveQuota && (!enabledProviders.contains(.claude) || gLeft >= cLeft)
        let codexBackupName = useGeminiForCodex ? "Gemini" : "Claude"
        let codexBackupLeft = useGeminiForCodex ? gLeft : cLeft
        let codexBackup = L10n.alertBackupHintCodex(backupName: codexBackupName, backupLeft: codexBackupLeft, isThai: isThai)

        let useCodexForGemini = enabledProviders.contains(.codex) && codex.dataSource == "Live ChatGPT" && (!enabledProviders.contains(.claude) || xLeft >= cLeft)
        let geminiBackupName = useCodexForGemini ? "Codex" : "Claude"
        let geminiBackupLeft = useCodexForGemini ? xLeft : cLeft
        let geminiBackup = L10n.alertBackupHintGemini(backupName: geminiBackupName, backupLeft: geminiBackupLeft, isThai: isThai)

        return [
            .claude: claudeBackup,
            .codex: codexBackup,
            .gemini: geminiBackup
        ]
    }

    private func sendNotification(
        id: String,
        provider: QuotaProviderKind,
        usedPercent: Int,
        isCritical: Bool,
        warnThreshold: Int,
        title: String,
        subtitle: String,
        body: String
    ) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = body
        content.sound = .default
        content.userInfo = ["providerTab": provider.tab.rawValue]
        content.threadIdentifier = "ai-usage.\(provider.rawValue)"
        if #available(macOS 12.0, *) {
            content.interruptionLevel = isCritical ? .timeSensitive : .active
        }

        if let attachment = renderNotificationBadgeAttachment(
            for: provider,
            usedPercent: usedPercent,
            isCritical: isCritical,
            warnThreshold: warnThreshold
        ) {
            content.attachments = [attachment]
        }

        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }

    private func renderNotificationBadgeAttachment(
        for provider: QuotaProviderKind,
        usedPercent: Int,
        isCritical: Bool,
        warnThreshold: Int
    ) -> UNNotificationAttachment? {
        let size = 128
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: size,
            pixelsHigh: size,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = NSSize(width: size, height: size)

        let ringColor: NSColor
        if isCritical {
            ringColor = NSColor(calibratedRed: 0.99, green: 0.43, blue: 0.52, alpha: 1.0)
        } else if usedPercent >= warnThreshold {
            ringColor = NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.20, alpha: 1.0)
        } else {
            ringColor = provider.brandColor
        }

        NSGraphicsContext.saveGraphicsState()
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return nil
        }
        NSGraphicsContext.current = ctx

        let rect = NSRect(x: 6, y: 6, width: size - 12, height: size - 12)
        let cardPath = NSBezierPath(roundedRect: rect, xRadius: 28, yRadius: 28)

        // Deep obsidian frosted base
        NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.11, alpha: 1.0).setFill()
        cardPath.fill()

        // Brand radial wash
        if let grad = NSGradient(colors: [
            provider.brandColor.withAlphaComponent(0.42),
            provider.brandColor.withAlphaComponent(0.06)
        ]) {
            grad.draw(in: cardPath, relativeCenterPosition: NSPoint(x: 0, y: 0.2))
        }

        // Crisp luminous alert ring
        ringColor.withAlphaComponent(0.92).setStroke()
        cardPath.lineWidth = 4.5
        cardPath.stroke()

        // Official provider logo tinted crisp white in center
        if let url = Bundle.main.url(forResource: provider.logoResourceName, withExtension: "png"),
           let rawLogo = NSImage(contentsOf: url) {
            let logoSize: CGFloat = 68
            let logoRect = NSRect(
                x: (CGFloat(size) - logoSize) / 2.0,
                y: (CGFloat(size) - logoSize) / 2.0,
                width: logoSize,
                height: logoSize
            )
            let tinted = NSImage(size: rawLogo.size, flipped: false) { drawRect in
                rawLogo.draw(in: drawRect)
                NSColor.white.set()
                drawRect.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: logoRect, from: .zero, operation: .sourceOver, fraction: 0.96)
        }

        NSGraphicsContext.restoreGraphicsState()

        guard let pngData = rep.representation(using: .png, properties: [:]) else { return nil }
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ai-usage-alert-\(provider.rawValue)-\(UUID().uuidString).png")
        do {
            try pngData.write(to: fileURL)
            return try UNNotificationAttachment(
                identifier: "badge-\(provider.rawValue)",
                url: fileURL,
                options: [UNNotificationAttachmentOptionsTypeHintKey: "public.png"]
            )
        } catch {
            return nil
        }
    }
}
