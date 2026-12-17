import Foundation
import UserNotifications

@MainActor
final class QuotaAlertManager {
    static let shared = QuotaAlertManager()

    private let stateKey = "quotaAlert.lastStates"

    private init() {}

    func requestPermissionIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
            }
        }
    }

    func evaluate(claude: ClaudeUsageState, codex: CodexUsageState, gemini: GeminiUsageState) {
        guard Bundle.main.bundleIdentifier != nil else { return }

        var buckets: [(key: String, label: String, used: Double)] = []

        if claude.lastUpdated != nil,
           claude.error == nil,
           claude.dataSource != "Offline",
           claude.dataSource != "Loading..." {
            buckets.append(("claude.5h", "Claude 5h Session", claude.fiveHour.clampedUsedPercent))
            buckets.append(("claude.7d", "Claude Weekly", claude.sevenDay.clampedUsedPercent))
        }

        if codex.lastUpdated != nil,
           codex.error == nil,
           codex.dataSource == "Live ChatGPT" {
            buckets.append(("codex.5h", "Codex 5h Shared", codex.fiveHour.clampedUsedPercent))
            buckets.append(("codex.7d", "Codex Weekly", codex.sevenDay.clampedUsedPercent))
        }

        if gemini.hasLiveQuota {
            buckets.append(("gemini.5h", "Gemini 5h", gemini.geminiFiveHour.clampedUsedPercent))
            buckets.append(("gemini.7d", "Gemini Weekly", gemini.geminiWeekly.clampedUsedPercent))
        }

        var prevStates = UserDefaults.standard.dictionary(forKey: stateKey) as? [String: Int] ?? [:]

        for bucket in buckets {
            let prevLevel = prevStates[bucket.key] ?? 0
            let usedInt = Int(bucket.used.rounded())

            // Level: 0 (<85), 1 (85..94), 2 (>=95)
            let newLevel: Int
            if bucket.used >= 95 {
                newLevel = 2
            } else if bucket.used >= 85 {
                newLevel = 1
            } else {
                newLevel = 0
            }

            if newLevel > prevLevel {
                if newLevel == 2 {
                    sendNotification(
                        id: "\(bucket.key).crit",
                        title: "\(bucket.label) ใกล้เต็มแล้ว (\(usedInt)%)",
                        body: "เหลือโควตาอีก \(max(0, 100 - usedInt))% — แนะนำสลับไปใช้โมเดลอื่นหรือเครดิตสำรอง"
                    )
                } else if newLevel == 1 {
                    sendNotification(
                        id: "\(bucket.key).warn",
                        title: "\(bucket.label) ใช้ไปแล้ว \(usedInt)%",
                        body: "เหลือโควตาอีก \(max(0, 100 - usedInt))%"
                    )
                }
            } else if prevLevel >= 1 && bucket.used < 10 {
                sendNotification(
                    id: "\(bucket.key).reset",
                    title: "\(bucket.label) รีเซ็ตโควตาแล้ว",
                    body: "กลับมาใช้งานได้เต็มรอบใหม่แล้ว (ใช้ไป \(usedInt)%)"
                )
            }

            // Track highest reached or reset cleanly when <10%
            if bucket.used < 10 {
                prevStates[bucket.key] = 0
            } else if newLevel > prevLevel {
                prevStates[bucket.key] = newLevel
            }
        }

        UserDefaults.standard.set(prevStates, forKey: stateKey)
    }

    private func sendNotification(id: String, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }
}
