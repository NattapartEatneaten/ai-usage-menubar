import Combine
import Foundation
import ServiceManagement
import SwiftUI

@MainActor
final class UsageStore: ObservableObject {
    @Published var selectedTab: AIProviderTab = .overview
    @Published var claude = ClaudeUsageState()
    @Published var codex = CodexUsageState()
    @Published var gemini = GeminiUsageState()
    @Published var isRefreshing = false
    @Published var isPopoverOpen = false
    @Published var menuBarMode: MenuBarDisplayMode {
        didSet {
            UserDefaults.standard.set(menuBarMode.rawValue, forKey: Self.menuBarModeKey)
        }
    }
    @Published var percentStyle: PercentDisplayStyle {
        didSet {
            UserDefaults.standard.set(percentStyle.rawValue, forKey: Self.percentStyleKey)
        }
    }
    @Published var alertsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(alertsEnabled, forKey: Self.alertsEnabledKey)
            if alertsEnabled {
                QuotaAlertManager.shared.requestPermissionIfNeeded()
            }
        }
    }
    @Published var launchAtLogin: Bool = false

    private static let duetCacheKey = "cached.claudeDuetCredit"
    private static let claudeCacheKey = "cached.claudeLiveSnapshot"
    private static let menuBarModeKey = "pref.menuBarDisplayMode"
    private static let percentStyleKey = "pref.percentDisplayStyle"
    private static let alertsEnabledKey = "pref.quotaAlertsEnabled"
    private static let v21ModeMigratedKey = "pref.v21MenuBarAllMigrated"

    private var refreshTimer: Timer?
    private var lastClaudeOAuthFetch: Date?
    private var lastRefreshCompleted: Date?
    private var duetSyncController: DuetWebSyncWindowController?

    init() {
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Self.v21ModeMigratedKey) {
            defaults.set(MenuBarDisplayMode.all.rawValue, forKey: Self.menuBarModeKey)
            defaults.set(true, forKey: Self.v21ModeMigratedKey)
        }
        let savedMode = defaults.string(forKey: Self.menuBarModeKey)
        self.menuBarMode = MenuBarDisplayMode(rawValue: savedMode ?? "") ?? .all

        let savedStyle = defaults.string(forKey: Self.percentStyleKey)
        self.percentStyle = PercentDisplayStyle(rawValue: savedStyle ?? "") ?? .used

        if defaults.object(forKey: Self.alertsEnabledKey) == nil {
            defaults.set(true, forKey: Self.alertsEnabledKey)
        }
        self.alertsEnabled = defaults.bool(forKey: Self.alertsEnabledKey)
        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)

        if let cached = Self.loadCachedDuet() {
            self.claude.duet = cached
        }
        if alertsEnabled {
            QuotaAlertManager.shared.requestPermissionIfNeeded()
        }
        startAutoRefresh()
        Task {
            await refreshAll()
        }
    }

    func displayPercent(for window: UsageWindow) -> Int {
        switch percentStyle {
        case .used:
            return Int(window.clampedUsedPercent.rounded())
        case .remaining:
            return Int(window.remainingPercent.rounded())
        }
    }

    var paceAdvisory: PaceAdvisory {
        let claudeOffline = (claude.dataSource == "Offline" || claude.dataSource == "Loading...")
        if claudeOffline && codex.email.isEmpty && !gemini.hasLiveQuota {
            return PaceAdvisory(
                title: "เชื่อมต่อบัญชี AI เพื่อเริ่มติดตามโควตา",
                detail: "ล็อกอิน Claude CLI, Codex CLI หรือ Antigravity CLI แล้วกดปุ่ม Refresh ด้านบนขวา",
                severity: "ok",
                suggestedTab: nil
            )
        }

        let cWeekUsed = claude.sevenDay.clampedUsedPercent
        let c5hUsed = claude.fiveHour.clampedUsedPercent
        let x5hUsed = codex.fiveHour.clampedUsedPercent
        let xWeekUsed = codex.sevenDay.clampedUsedPercent
        let g5hUsed = gemini.geminiFiveHour.clampedUsedPercent
        let gWeekUsed = gemini.geminiWeekly.clampedUsedPercent

        let gHeadroom = min(100 - g5hUsed, 100 - gWeekUsed)
        let xHeadroom = min(100 - x5hUsed, 100 - xWeekUsed)
        let cHeadroom = min(100 - c5hUsed, 100 - cWeekUsed)

        // Pick healthiest backup provider
        let bestBackupTab: AIProviderTab = (gHeadroom >= xHeadroom && gemini.hasLiveQuota) ? .gemini : .codexDots
        let bestBackupName: String = bestBackupTab == .gemini
            ? "Gemini (\(Int(gHeadroom.rounded()))% เหลือ)"
            : "Codex / Dots (\(Int(xHeadroom.rounded()))% เหลือ)"

        if cWeekUsed >= 90 || c5hUsed >= 90 {
            let duetHint = claude.duet.map { String(format: " หรือใช้ Duet ($%.0f เหลือ)", $0.remainingUSD) } ?? ""
            return PaceAdvisory(
                title: "Claude ใกล้เต็มรอบแล้ว (\(Int(max(cWeekUsed, c5hUsed).rounded()))% used)",
                detail: "แนะนำสลับงานหนักไปที่ \(bestBackupName)\(duetHint)",
                severity: "critical",
                suggestedTab: bestBackupTab
            )
        }

        if x5hUsed >= 85 || xWeekUsed >= 85 {
            return PaceAdvisory(
                title: "Codex แชร์พูลใกล้เต็ม (\(Int(max(x5hUsed, xWeekUsed).rounded()))% used)",
                detail: "งานคุยทั่วไปใน ChatGPT Dots ยังไม่หักโควตา — หรือสลับไปที่ Gemini ได้เลย",
                severity: "warning",
                suggestedTab: gemini.hasLiveQuota ? .gemini : .codexDots
            )
        }

        if g5hUsed >= 85 || gWeekUsed >= 85 {
            return PaceAdvisory(
                title: "Gemini Quota ใกล้เต็ม (\(Int(max(g5hUsed, gWeekUsed).rounded()))% used)",
                detail: "สลับงานไปที่ \(cHeadroom >= xHeadroom ? "Claude" : "Codex") ชั่วคราวก่อนรีเซ็ต",
                severity: "warning",
                suggestedTab: cHeadroom >= xHeadroom ? .claude : .codexDots
            )
        }

        return PaceAdvisory(
            title: "โควตาทั้ง 3 ค่ายอยู่ในเกณฑ์ปลอดภัย",
            detail: "Claude เหลือ \(Int(cHeadroom.rounded()))% • Codex เหลือ \(Int(xHeadroom.rounded()))% • Gemini เหลือ \(Int(gHeadroom.rounded()))%",
            severity: "ok",
            suggestedTab: nil
        )
    }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
                launchAtLogin = false
            } else {
                try SMAppService.mainApp.register()
                launchAtLogin = true
            }
        } catch {
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    func startAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 180, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshAll()
            }
        }
    }

    func refreshAll(force: Bool = false) async {
        guard !isRefreshing else { return }
        if !force, let last = lastRefreshCompleted, Date().timeIntervalSince(last) < 30 {
            return
        }
        isRefreshing = true
        defer {
            isRefreshing = false
            lastRefreshCompleted = Date()
        }

        let now = Date()
        let allowOAuth = force || lastClaudeOAuthFetch.map { now.timeIntervalSince($0) >= 300 } ?? true
        if allowOAuth {
            lastClaudeOAuthFetch = now
        }

        let cachedDuet = Self.loadCachedDuet()
        let cachedLive = Self.loadCachedClaude()
        async let claudeTask = ClaudeService.fetchState(
            cachedDuet: cachedDuet,
            cachedLive: cachedLive,
            allowOAuth: allowOAuth
        )
        async let codexTask = CodexDotsService.fetchState()
        async let geminiTask = GeminiService.fetchState()

        let (c, x, g) = await (claudeTask, codexTask, geminiTask)

        var resolvedCodex = x
        if x.dataSource == "Network Error", self.codex.dataSource == "Live ChatGPT" {
            resolvedCodex = self.codex
            resolvedCodex.dots.todaySessions = x.dots.todaySessions
            resolvedCodex.dots.totalSessions = x.dots.totalSessions
        }

        var resolvedGemini = g
        if !g.hasLiveQuota, self.gemini.hasLiveQuota {
            resolvedGemini.geminiFiveHour = self.gemini.geminiFiveHour
            resolvedGemini.geminiWeekly = self.gemini.geminiWeekly
            resolvedGemini.thirdPartyFiveHour = self.gemini.thirdPartyFiveHour
            resolvedGemini.thirdPartyWeekly = self.gemini.thirdPartyWeekly
            resolvedGemini.hasLiveQuota = true
            resolvedGemini.dataSource = self.gemini.dataSource
            resolvedGemini.lastUpdated = self.gemini.lastUpdated
        }

        withAnimation(Motion.cardSpring) {
            self.claude = c
            self.codex = resolvedCodex
            self.gemini = resolvedGemini
        }
        if c.dataSource == "Live OAuth", let updated = c.lastUpdated {
            Self.saveCachedClaude(
                ClaudeLiveSnapshot(
                    fiveHour: c.fiveHour,
                    sevenDay: c.sevenDay,
                    breakdown: c.breakdown,
                    lastUpdated: updated
                )
            )
        }
        if let liveDuet = c.duet, liveDuet.source != "Not synced" {
            Self.saveCachedDuet(liveDuet)
        }
        if alertsEnabled {
            QuotaAlertManager.shared.evaluate(claude: c, codex: resolvedCodex, gemini: resolvedGemini)
        }
    }

    func openDuetWebSync() {
        if duetSyncController == nil {
            duetSyncController = DuetWebSyncWindowController { [weak self] credit in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    Self.saveCachedDuet(credit)
                    withAnimation(Motion.cardSpring) {
                        self.claude.duet = credit
                    }
                }
            }
        }
        duetSyncController?.show()
    }

    func saveManualDuet(usedUSD: Double, limitUSD: Double, resetsAtText: String) {
        let credit = ClaudeDuetCredit(
            usedUSD: max(0, usedUSD),
            limitUSD: max(1, limitUSD),
            resetsAtText: resetsAtText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Resets Thu 8:00 AM"
                : resetsAtText.trimmingCharacters(in: .whitespacesAndNewlines),
            expiresText: "Jan 8, 2027",
            source: "Manual",
            lastSynced: Date()
        )
        Self.saveCachedDuet(credit)
        withAnimation(Motion.cardSpring) {
            self.claude.duet = credit
        }
    }

    private static func loadCachedDuet() -> ClaudeDuetCredit? {
        guard let data = UserDefaults.standard.data(forKey: duetCacheKey) else { return nil }
        return try? JSONDecoder().decode(ClaudeDuetCredit.self, from: data)
    }

    private static func saveCachedDuet(_ credit: ClaudeDuetCredit) {
        if let data = try? JSONEncoder().encode(credit) {
            UserDefaults.standard.set(data, forKey: duetCacheKey)
        }
    }

    private static func loadCachedClaude() -> ClaudeLiveSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: claudeCacheKey) else { return nil }
        return try? JSONDecoder().decode(ClaudeLiveSnapshot.self, from: data)
    }

    private static func saveCachedClaude(_ snapshot: ClaudeLiveSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: claudeCacheKey)
        }
    }
}
