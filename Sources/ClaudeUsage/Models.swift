import Foundation

enum AIProviderTab: String, CaseIterable, Identifiable {
    case overview
    case claude
    case codexDots
    case gemini

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "All"
        case .claude: return "Claude"
        case .codexDots: return "Codex & Dots"
        case .gemini: return "Gemini"
        }
    }

    static func displayTitle(for tab: AIProviderTab, isThai: Bool) -> String {
        switch tab {
        case .overview: return isThai ? "All" : "All"
        case .claude: return "Claude"
        case .codexDots: return "Codex & Dots"
        case .gemini: return "Gemini"
        }
    }

    var symbolName: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .claude: return "sparkles"
        case .codexDots: return "circle.hexagongrid.fill"
        case .gemini: return "diamond.fill"
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case english = "en"
    case thai = "th"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "Auto"
        case .english: return "English"
        case .thai: return "ไทย"
        }
    }

    var isThai: Bool {
        switch self {
        case .english:
            return false
        case .thai:
            return true
        case .system:
            return Locale.preferredLanguages.first?.lowercased().hasPrefix("th") == true
        }
    }
}

enum PercentDisplayStyle: String, CaseIterable, Identifiable {
    case used = "used"
    case remaining = "remaining"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .used: return "Used %"
        case .remaining: return "Left %"
        }
    }
}

struct PaceAdvisory: Equatable, Sendable {
    var title: String
    var detail: String
    var severity: String // "ok", "warning", "critical"
    var suggestedTab: AIProviderTab?
}

enum MenuBarStyle: String, CaseIterable, Identifiable, Sendable {
    case monochrome = "mono"
    case colorAlert = "color"
    case colorMiniBar = "minibar"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .monochrome: return "Mono"
        case .colorAlert: return "Color"
        case .colorMiniBar: return "Color + Bar"
        }
    }
}

enum MenuBarDisplayMode: String, CaseIterable, Identifiable {
    case all = "all"
    case claudeAndCodex = "both"
    case claudeOnly = "claudeOnly"
    case codexOnly = "codexOnly"
    case geminiOnly = "geminiOnly"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .all: return "All 3"
        case .claudeAndCodex: return "C + X"
        case .claudeOnly: return "Claude"
        case .codexOnly: return "Codex"
        case .geminiOnly: return "Gemini"
        }
    }
}

struct UsageWindow: Codable, Equatable, Sendable {
    var usedPercent: Double
    var resetsAt: Date?
    var windowSeconds: Double
    var severity: String?

    var clampedUsedPercent: Double {
        min(max(usedPercent, 0), 100)
    }

    var remainingPercent: Double {
        max(0, 100.0 - clampedUsedPercent)
    }

    func pacePercent(now: Date = Date()) -> Double? {
        guard let resetsAt, windowSeconds > 0 else { return nil }
        let start = resetsAt.addingTimeInterval(-windowSeconds)
        let elapsed = now.timeIntervalSince(start)
        return min(max((elapsed / windowSeconds) * 100.0, 0), 100)
    }

    func resetCountdownText(now: Date = Date()) -> String {
        guard let resetsAt else { return "No reset info" }
        let remaining = resetsAt.timeIntervalSince(now)
        if remaining <= 0 { return "Resetting..." }
        let totalMinutes = Int(remaining / 60)
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let mins = totalMinutes % 60
        if days > 0 {
            return "Resets \(days)d \(hours)h"
        } else if hours > 0 {
            return "Resets \(hours)h \(mins)m"
        } else {
            return "Resets \(max(1, mins))m"
        }
    }
}

struct BreakdownRow: Codable, Equatable, Identifiable, Sendable {
    var key: String
    var displayName: String
    var percent: Double
    var percentOfLimit: Double

    var id: String { key }
}

struct DailyPromptCount: Identifiable, Equatable, Sendable {
    var id: String
    var label: String
    var count: Int
}

struct ClaudeDuetCredit: Codable, Equatable, Sendable {
    var usedUSD: Double
    var limitUSD: Double = 500.0
    var resetsAtText: String
    var expiresText: String = "Jan 8, 2027"
    var source: String = "Not synced"
    var lastSynced: Date?

    var usedPercent: Double {
        guard limitUSD > 0 else { return 0 }
        return min(max((usedUSD / limitUSD) * 100.0, 0), 100)
    }

    var remainingUSD: Double {
        max(0, limitUSD - usedUSD)
    }
}

struct ClaudeLiveSnapshot: Codable, Equatable, Sendable {
    var fiveHour: UsageWindow
    var sevenDay: UsageWindow
    var breakdown: [BreakdownRow]
    var lastUpdated: Date
}

struct ClaudeUsageState: Equatable, Sendable {
    var fiveHour: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
    var sevenDay: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
    var breakdown: [BreakdownRow] = []
    var duet: ClaudeDuetCredit?
    var todayPrompts: Int = 0
    var dailyCounts: [DailyPromptCount] = []
    var dataSource: String = "Loading..."
    var lastUpdated: Date?
    var error: String?
}

struct DotsStatusState: Equatable, Sendable {
    var directWorkCovered: Bool = true
    var statusBadge: String = "Covered • No 5h/7d cap"
    var astraAvailable: Bool = false
    var creditsBalance: String = "0"
    var bankedResets: Int = 0
    var todaySessions: Int = 0
    var totalSessions: Int = 0
    var delegatedNote: String = "Direct tasks unlimited • Delegated Codex/Work shares 5h & 7d"
}

struct CodexUsageState: Equatable, Sendable {
    var email: String = ""
    var planType: String = ""
    var fiveHour: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
    var sevenDay: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
    var dots: DotsStatusState = DotsStatusState()
    var dataSource: String = "Loading..."
    var lastUpdated: Date?
    var error: String?
}

struct GeminiUsageState: Equatable, Sendable {
    var geminiFiveHour: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
    var geminiWeekly: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
    var thirdPartyFiveHour: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
    var thirdPartyWeekly: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
    var hasLiveQuota: Bool = false
    var dataSource: String = "Local CLI"
    var lastUpdated: Date?
    var todayPrompts: Int = 0
    var totalPrompts: Int = 0
    var totalConversations: Int = 0
    var dailyCounts: [DailyPromptCount] = []
    var lastActive: Date?
}
