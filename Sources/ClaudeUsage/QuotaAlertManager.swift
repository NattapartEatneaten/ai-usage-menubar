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

    private init() {}

    func requestPermissionIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
            }
        }
    }

    func evaluate(claude: ClaudeUsageState, codex: CodexUsageState, gemini: GeminiUsageState) {
        guard Bundle.main.bundleIdentifier != nil else { return }

        struct Bucket {
            let key: String
            let provider: QuotaProviderKind
            let windowLabel: String
            let window: UsageWindow
        }

        var buckets: [Bucket] = []

        if claude.lastUpdated != nil,
           claude.error == nil,
           claude.dataSource != "Offline",
           claude.dataSource != "Loading..." {
            buckets.append(Bucket(key: "claude.5h", provider: .claude, windowLabel: "5h Session", window: claude.fiveHour))
            buckets.append(Bucket(key: "claude.7d", provider: .claude, windowLabel: "Weekly Quota", window: claude.sevenDay))
        }

        if codex.lastUpdated != nil,
           codex.error == nil,
           codex.dataSource == "Live ChatGPT" {
            buckets.append(Bucket(key: "codex.5h", provider: .codex, windowLabel: "5h Shared", window: codex.fiveHour))
            buckets.append(Bucket(key: "codex.7d", provider: .codex, windowLabel: "Weekly Shared", window: codex.sevenDay))
        }

        if gemini.hasLiveQuota {
            buckets.append(Bucket(key: "gemini.5h", provider: .gemini, windowLabel: "5h Quota", window: gemini.geminiFiveHour))
            buckets.append(Bucket(key: "gemini.7d", provider: .gemini, windowLabel: "Weekly Quota", window: gemini.geminiWeekly))
        }

        let backupHintByProvider = buildBackupHints(claude: claude, codex: codex, gemini: gemini)
        var prevStates = UserDefaults.standard.dictionary(forKey: stateKey) as? [String: Int] ?? [:]

        for bucket in buckets {
            let used = bucket.window.clampedUsedPercent
            let prevLevel = prevStates[bucket.key] ?? 0
            let usedInt = Int(used.rounded())
            let leftInt = max(0, 100 - usedInt)
            let resetText = bucket.window.resetCountdownText()

            let newLevel: Int
            if used >= 95 {
                newLevel = 2
            } else if used >= 85 {
                newLevel = 1
            } else {
                newLevel = 0
            }

            if newLevel > prevLevel {
                let isCritical = (newLevel == 2)
                let title = isCritical
                    ? "\(bucket.provider.displayName) • ใกล้เต็มแล้ว \(usedInt)%"
                    : "\(bucket.provider.displayName) • ใช้ไปแล้ว \(usedInt)%"
                let subtitle = "\(bucket.windowLabel) (เหลือ \(leftInt)%) • \(resetText)"
                let backup = backupHintByProvider[bucket.provider] ?? "กดเพื่อเปิดดูรายละเอียดและสลับแท็บใน AI Usage"

                sendNotification(
                    id: "\(bucket.key).\(isCritical ? "crit" : "warn")",
                    provider: bucket.provider,
                    usedPercent: usedInt,
                    isCritical: isCritical,
                    title: title,
                    subtitle: subtitle,
                    body: backup
                )
            } else if prevLevel >= 1 && used < 10 {
                sendNotification(
                    id: "\(bucket.key).reset",
                    provider: bucket.provider,
                    usedPercent: usedInt,
                    isCritical: false,
                    title: "\(bucket.provider.displayName) • รีเซ็ตโควตาแล้ว",
                    subtitle: "\(bucket.windowLabel) • กลับมาใช้งานได้ \(leftInt)% เต็มรอบใหม่",
                    body: "กลับมาใช้งาน \(bucket.provider.displayName) ได้เต็มรอบใหม่แล้ว (ใช้ไป \(usedInt)%)"
                )
            }

            if used < 10 {
                prevStates[bucket.key] = 0
            } else if newLevel > prevLevel {
                prevStates[bucket.key] = newLevel
            }
        }

        UserDefaults.standard.set(prevStates, forKey: stateKey)
    }

    func sendTestNotification(for provider: QuotaProviderKind, usedPercent: Int) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        requestPermissionIfNeeded()

        let isCritical = usedPercent >= 95
        let leftInt = max(0, 100 - usedPercent)
        let title = isCritical
            ? "\(provider.displayName) • ใกล้เต็มแล้ว \(usedPercent)%"
            : "\(provider.displayName) • ใช้ไปแล้ว \(usedPercent)%"
        let subtitle = "Weekly Quota (เหลือ \(leftInt)%) • Resets 2h 40m"
        let body: String
        switch provider {
        case .claude:
            body = "แนะนำสลับไปใช้ Codex / Gemini หรือ Claude Duet (ไม่หักโควตาหลัก)"
        case .codex:
            body = "แชททั่วไปใน ChatGPT Dots ยังไม่หักโควตา — หรือสลับไป Claude / Gemini"
        case .gemini:
            body = "สลับงานหนักไปที่ Claude หรือ Codex ชั่วคราวก่อนรอบรีเซ็ต"
        }

        sendNotification(
            id: "test.\(provider.rawValue).\(Int(Date().timeIntervalSince1970))",
            provider: provider,
            usedPercent: usedPercent,
            isCritical: isCritical,
            title: title,
            subtitle: subtitle,
            body: body
        )
    }

    private func buildBackupHints(
        claude: ClaudeUsageState,
        codex: CodexUsageState,
        gemini: GeminiUsageState
    ) -> [QuotaProviderKind: String] {
        let cLeft = Int(min(claude.fiveHour.remainingPercent, claude.sevenDay.remainingPercent).rounded())
        let xLeft = Int(min(codex.fiveHour.remainingPercent, codex.sevenDay.remainingPercent).rounded())
        let gLeft = Int(min(gemini.geminiFiveHour.remainingPercent, gemini.geminiWeekly.remainingPercent).rounded())

        let claudeBackup: String = {
            var parts: [String] = []
            if codex.dataSource == "Live ChatGPT" { parts.append("Codex เหลือ \(xLeft)%") }
            if gemini.hasLiveQuota { parts.append("Gemini เหลือ \(gLeft)%") }
            if let duet = claude.duet, duet.remainingUSD > 1 {
                parts.append(String(format: "Duet เหลือ $%.0f", duet.remainingUSD))
            }
            return parts.isEmpty
                ? "กดเพื่อเปิดแท็บ Claude ใน AI Usage"
                : "สลับงานไปที่ " + parts.joined(separator: " • ")
        }()

        let codexBackup = gemini.hasLiveQuota && gLeft >= cLeft
            ? "งานคุยทั่วไปใน Dots ยังไม่หักโควตา • หรือสลับไป Gemini (เหลือ \(gLeft)%)"
            : "งานคุยทั่วไปใน Dots ยังไม่หักโควตา • หรือสลับไป Claude (เหลือ \(cLeft)%)"

        let geminiBackup = xLeft >= cLeft && codex.dataSource == "Live ChatGPT"
            ? "แนะนำสลับงานไป Codex (เหลือ \(xLeft)%) ชั่วคราวก่อนรีเซ็ต"
            : "แนะนำสลับงานไป Claude (เหลือ \(cLeft)%) ชั่วคราวก่อนรีเซ็ต"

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
            isCritical: isCritical
        ) {
            content.attachments = [attachment]
        }

        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }

    private func renderNotificationBadgeAttachment(
        for provider: QuotaProviderKind,
        usedPercent: Int,
        isCritical: Bool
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
        } else if usedPercent >= 85 {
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
