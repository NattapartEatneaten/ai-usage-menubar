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
    var claudeLoginProblem: ClaudeLoginProblem?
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

enum MenuBarLimit: String, CaseIterable, Identifiable, Sendable {
    /// The 5-hour limit, or the weekly one when that is running out first.
    case automatic
    case fiveHour
    case weekly

    var id: String { rawValue }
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

    /// When the limit would be reached at the average speed since the window started, or nil when it
    /// lasts until the reset or there is too little use so far to tell.
    func runOutDate(now: Date = Date()) -> Date? {
        guard let resetsAt, resetsAt > now, windowSeconds > 0,
              usedPercent >= 5, usedPercent < 100 else { return nil }
        let elapsed = now.timeIntervalSince(resetsAt.addingTimeInterval(-windowSeconds))
        guard elapsed >= max(900, windowSeconds * 0.05) else { return nil }
        let runOut = now.addingTimeInterval((100 - usedPercent) * elapsed / usedPercent)
        return runOut < resetsAt ? runOut : nil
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

    /// Cached credit brought up to date: usage returns to zero once the weekly reset has passed
    /// since the last sync, and nil is returned once the promo has expired.
    func current(now: Date = Date(), calendar: Calendar = .current) -> ClaudeDuetCredit? {
        if let expiry = expiryDate(calendar: calendar), now >= expiry { return nil }
        guard let lastSynced,
              let reset = nextWeeklyReset(after: lastSynced, calendar: calendar),
              now >= reset else { return self }
        var updated = self
        updated.usedUSD = 0
        updated.lastSynced = now
        return updated
    }

    /// Understands "Resets Thu 8:00 AM"; other wording (e.g. "Resets in 3 hr") yields nil.
    private func nextWeeklyReset(after date: Date, calendar: Calendar) -> Date? {
        let pattern = #/(?i)\b(sun|mon|tue|wed|thu|fri|sat)[a-z]*\.?,?\s+(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)/#
        guard let match = resetsAtText.firstMatch(of: pattern),
              let hour12 = Int(match.2), (1...12).contains(hour12) else { return nil }
        let days = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
        guard let dayIndex = days.firstIndex(of: match.1.lowercased()) else { return nil }
        var parts = DateComponents()
        parts.weekday = dayIndex + 1
        parts.hour = hour12 % 12 + (match.4.lowercased() == "pm" ? 12 : 0)
        parts.minute = match.3.flatMap { Int($0) } ?? 0
        return calendar.nextDate(after: date, matching: parts, matchingPolicy: .nextTime)
    }

    /// End of the day named by `expiresText`.
    private func expiryDate(calendar: Calendar) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        for format in ["MMM d, yyyy", "MMMM d, yyyy"] {
            formatter.dateFormat = format
            if let day = formatter.date(from: expiresText) {
                return calendar.date(byAdding: .day, value: 1, to: day)
            }
        }
        return nil
    }
}

struct ClaudeLiveSnapshot: Codable, Equatable, Sendable {
    var fiveHour: UsageWindow
    var sevenDay: UsageWindow
    var breakdown: [BreakdownRow]
    var lastUpdated: Date
}

enum ClaudeLoginProblem: Equatable, Sendable {
    /// Claude Code can renew it by itself.
    case expired
    /// Signed out, or the sign-in reached its maximum age: the user has to sign in again.
    case signedOut
}

struct ClaudeLogin: Equatable, Sendable {
    var accessToken: String
    var expiresAt: Date?
    /// When the whole sign-in ends and can no longer be renewed.
    var renewableUntil: Date?

    func problem(now: Date = Date()) -> ClaudeLoginProblem? {
        if accessToken.isEmpty { return .signedOut }
        guard isExpired(now: now) else { return nil }
        if let renewableUntil, renewableUntil <= now { return .signedOut }
        return .expired
    }

    func isExpired(now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now.addingTimeInterval(30)
    }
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

    /// Set when Claude Code's saved login cannot be used to read usage.
    var loginProblem: ClaudeLoginProblem?

    /// Live OAuth reads are throttled to every 5 minutes, so a recent cached reading is still healthy.
    func isFresh(now: Date = Date()) -> Bool {
        guard let lastUpdated else { return false }
        return dataSource.hasPrefix("Live ") || now.timeIntervalSince(lastUpdated) < 900
    }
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
    static let fetchFailedSource = "Network Error"

    var email: String = ""
    var planType: String = ""
    var fiveHour: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
    var sevenDay: UsageWindow = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
    var dots: DotsStatusState = DotsStatusState()
    var dataSource: String = "Loading..."
    var lastUpdated: Date?
    var error: String?

    var hasQuota: Bool { lastUpdated != nil }

    /// After a failed fetch, keeps the previous reading for up to 30 minutes, labelled as cached.
    func fallingBack(to previous: CodexUsageState, now: Date = Date()) -> CodexUsageState {
        guard dataSource == Self.fetchFailedSource,
              let updated = previous.lastUpdated, now.timeIntervalSince(updated) < 1800 else { return self }
        var kept = previous
        kept.dots.todaySessions = dots.todaySessions
        kept.dots.totalSessions = dots.totalSessions
        kept.dataSource = "Cached"
        kept.error = error
        return kept
    }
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

    /// True for live and recently cached quota; `hasLiveQuota` is true only for the latest fetch.
    var hasQuota: Bool { lastUpdated != nil }

    /// After a failed fetch, keeps the previous quota for up to 30 minutes, labelled as cached.
    func fallingBack(to previous: GeminiUsageState, now: Date = Date()) -> GeminiUsageState {
        guard !hasLiveQuota,
              let updated = previous.lastUpdated, now.timeIntervalSince(updated) < 1800 else { return self }
        var kept = self
        kept.geminiFiveHour = previous.geminiFiveHour
        kept.geminiWeekly = previous.geminiWeekly
        kept.thirdPartyFiveHour = previous.thirdPartyFiveHour
        kept.thirdPartyWeekly = previous.thirdPartyWeekly
        kept.dataSource = "Cached"
        kept.lastUpdated = updated
        return kept
    }
}
