import Combine
import Foundation
import ServiceManagement
import SwiftUI

enum PopoverSheetRequest: String, Identifiable {
    case duetEditor
    case settings
    case diagnostics
    var id: String { rawValue }
}

@MainActor
final class UsageStore: ObservableObject {
    @Published var selectedTab: AIProviderTab = .overview
    @Published var claude = ClaudeUsageState()
    @Published var codex = CodexUsageState()
    @Published var gemini = GeminiUsageState()
    @Published var isRefreshing = false
    @Published var isRenewingClaudeLogin = false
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
    @Published var appLanguage: AppLanguage {
        didSet {
            UserDefaults.standard.set(appLanguage.rawValue, forKey: Self.appLanguageKey)
        }
    }
    @Published var warnThreshold: Int {
        didSet {
            UserDefaults.standard.set(warnThreshold, forKey: Self.warnThresholdKey)
        }
    }
    @Published var critThreshold: Int {
        didSet {
            UserDefaults.standard.set(critThreshold, forKey: Self.critThresholdKey)
        }
    }
    @Published var notifyOnReset: Bool {
        didSet {
            UserDefaults.standard.set(notifyOnReset, forKey: Self.notifyOnResetKey)
        }
    }
    @Published var refreshIntervalSeconds: Int {
        didSet {
            UserDefaults.standard.set(refreshIntervalSeconds, forKey: Self.refreshIntervalKey)
            startAutoRefresh()
        }
    }
    @Published var enabledProviders: Set<QuotaProviderKind> {
        didSet {
            let raw = enabledProviders.map(\.rawValue).sorted()
            UserDefaults.standard.set(raw, forKey: Self.enabledProvidersKey)
        }
    }
    @Published var updateState: UpdateCheckState = .idle
    @Published var menuBarStyle: MenuBarStyle {
        didSet {
            UserDefaults.standard.set(menuBarStyle.rawValue, forKey: Self.menuBarStyleKey)
        }
    }
    @Published var menuBarLimit: MenuBarLimit {
        didSet {
            UserDefaults.standard.set(menuBarLimit.rawValue, forKey: Self.menuBarLimitKey)
        }
    }
    @Published var globalHotKeyEnabled: Bool {
        didSet {
            UserDefaults.standard.set(globalHotKeyEnabled, forKey: Self.globalHotKeyKey)
        }
    }
    @Published var toastMessage: String?
    @Published var requestedSheet: PopoverSheetRequest?
    @Published var launchAtLogin: Bool = false
    @Published private(set) var isLoginItemOfferDismissed: Bool

    private static let duetCacheKey = "cached.claudeDuetCredit"
    private static let claudeCacheKey = "cached.claudeLiveSnapshot"
    private static let menuBarModeKey = "pref.menuBarDisplayMode"
    private static let menuBarStyleKey = "pref.menuBarStyle"
    private static let menuBarLimitKey = "pref.menuBarLimit"
    private static let globalHotKeyKey = "pref.globalHotKeyEnabled"
    private static let percentStyleKey = "pref.percentDisplayStyle"
    private static let alertsEnabledKey = "pref.quotaAlertsEnabled"
    private static let v21ModeMigratedKey = "pref.v21MenuBarAllMigrated"
    private static let appLanguageKey = "pref.appLanguage"
    private static let warnThresholdKey = "pref.alertWarnThreshold"
    private static let critThresholdKey = "pref.alertCritThreshold"
    private static let notifyOnResetKey = "pref.notifyOnReset"
    private static let refreshIntervalKey = "pref.refreshIntervalSeconds"
    private static let loginItemOfferDismissedKey = "pref.loginItemOfferDismissed"
    private static let loginRenewalDateKey = "claudeLogin.lastRenewalAt"
    private static let loginRenewalSucceededKey = "claudeLogin.lastRenewalSucceeded"
    private static let enabledProvidersKey = "pref.enabledProviders"

    var resolvedIsThai: Bool {
        appLanguage.isThai
    }

    var visibleTabs: [AIProviderTab] {
        AIProviderTab.allCases.filter { tab in
            switch tab {
            case .overview: return true
            case .claude: return enabledProviders.contains(.claude)
            case .codexDots: return enabledProviders.contains(.codex)
            case .gemini: return enabledProviders.contains(.gemini)
            }
        }
    }

    private var refreshTimer: Timer?
    private var toastClearTask: Task<Void, Never>?
    private var lastClaudeOAuthFetch: Date?
    private var lastRefreshCompleted: Date?
    private var needsFollowUpRefresh = false
    private var nextLoginRenewal = Date.distantPast
    private var nextSilentUpdateCheck = Date.distantPast
    private var duetSyncController: DuetWebSyncWindowController?

    init() {
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Self.v21ModeMigratedKey) {
            defaults.set(MenuBarDisplayMode.all.rawValue, forKey: Self.menuBarModeKey)
            defaults.set(true, forKey: Self.v21ModeMigratedKey)
        }
        let savedMode = defaults.string(forKey: Self.menuBarModeKey)
        self.menuBarMode = MenuBarDisplayMode(rawValue: savedMode ?? "") ?? .all

        let savedBarStyle = defaults.string(forKey: Self.menuBarStyleKey)
        self.menuBarStyle = MenuBarStyle(rawValue: savedBarStyle ?? "") ?? .monochrome

        let savedLimit = defaults.string(forKey: Self.menuBarLimitKey)
        self.menuBarLimit = MenuBarLimit(rawValue: savedLimit ?? "") ?? .automatic

        if defaults.object(forKey: Self.globalHotKeyKey) == nil {
            defaults.set(true, forKey: Self.globalHotKeyKey)
        }
        self.globalHotKeyEnabled = defaults.bool(forKey: Self.globalHotKeyKey)

        let savedStyle = defaults.string(forKey: Self.percentStyleKey)
        self.percentStyle = PercentDisplayStyle(rawValue: savedStyle ?? "") ?? .used

        if defaults.object(forKey: Self.alertsEnabledKey) == nil {
            defaults.set(true, forKey: Self.alertsEnabledKey)
        }
        self.alertsEnabled = defaults.bool(forKey: Self.alertsEnabledKey)

        let savedLang = defaults.string(forKey: Self.appLanguageKey)
        self.appLanguage = AppLanguage(rawValue: savedLang ?? "") ?? .system

        let savedWarn = defaults.object(forKey: Self.warnThresholdKey) as? Int ?? 85
        let savedCrit = defaults.object(forKey: Self.critThresholdKey) as? Int ?? 95
        let clampedWarn = min(max(savedWarn, 50), 94)
        let clampedCrit = min(max(savedCrit, clampedWarn + 5), 99)
        self.warnThreshold = clampedWarn
        self.critThreshold = clampedCrit

        if defaults.object(forKey: Self.notifyOnResetKey) == nil {
            defaults.set(true, forKey: Self.notifyOnResetKey)
        }
        self.notifyOnReset = defaults.bool(forKey: Self.notifyOnResetKey)

        let savedInterval = defaults.object(forKey: Self.refreshIntervalKey) as? Int ?? 180
        self.refreshIntervalSeconds = max(60, savedInterval)

        if let savedProviders = defaults.stringArray(forKey: Self.enabledProvidersKey) {
            let parsed = Set(savedProviders.compactMap(QuotaProviderKind.init(rawValue:)))
            self.enabledProviders = parsed.isEmpty ? Set(QuotaProviderKind.allCases) : parsed
        } else {
            self.enabledProviders = Set(QuotaProviderKind.allCases)
        }

        self.isLoginItemOfferDismissed = defaults.bool(forKey: Self.loginItemOfferDismissedKey)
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
        Task {
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            await checkForUpdates(silent: true)
        }
    }

    func setProvider(_ provider: QuotaProviderKind, enabled: Bool) {
        if enabled {
            enabledProviders.insert(provider)
            if isRefreshing {
                // The running refresh started without this provider, so run another when it ends.
                needsFollowUpRefresh = true
            } else {
                Task { await refreshAll(force: true) }
            }
        } else {
            guard enabledProviders.count > 1 else { return }
            enabledProviders.remove(provider)
            if selectedTab == provider.tab {
                selectedTab = .overview
            }
            if !isMenuBarModeCompatible(menuBarMode) {
                menuBarMode = .all
            }
        }
    }

    private func isMenuBarModeCompatible(_ mode: MenuBarDisplayMode) -> Bool {
        switch mode {
        case .all:
            return true
        case .claudeAndCodex:
            return enabledProviders.contains(.claude) || enabledProviders.contains(.codex)
        case .claudeOnly:
            return enabledProviders.contains(.claude)
        case .codexOnly:
            return enabledProviders.contains(.codex)
        case .geminiOnly:
            return enabledProviders.contains(.gemini)
        }
    }

    func updateWarnThreshold(_ value: Int) {
        let clamped = min(max(value, 50), 94)
        warnThreshold = clamped
        if critThreshold <= clamped {
            critThreshold = min(99, clamped + 5)
        }
    }

    func updateCritThreshold(_ value: Int) {
        let clamped = min(max(value, 55), 99)
        critThreshold = clamped
        if warnThreshold >= clamped {
            warnThreshold = max(50, clamped - 5)
        }
    }

    func checkForUpdates(silent: Bool = false) async {
        if silent {
            guard Date() >= nextSilentUpdateCheck else { return }
            // Also stops overlapping checks; shortened below only by a failure.
            nextSilentUpdateCheck = Date().addingTimeInterval(43200)
        } else {
            updateState = .checking
        }

        let result = await UpdateChecker.checkLatestRelease()
        if case .failed = result {
            nextSilentUpdateCheck = Date().addingTimeInterval(1800)
        } else {
            nextSilentUpdateCheck = Date().addingTimeInterval(43200)
        }

        if silent {
            if case .updateAvailable = result {
                updateState = result
            }
        } else {
            updateState = result
        }
    }

    func showToast(_ message: String) {
        toastClearTask?.cancel()
        withAnimation(Motion.cardSpring) {
            toastMessage = message
        }
        toastClearTask = Task {
            try? await Task.sleep(nanoseconds: 1_900_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.cardSpring) {
                if self.toastMessage == message {
                    self.toastMessage = nil
                }
            }
        }
    }

    /// Menu bar text for the chosen limit; weekly figures start with "W". Automatic shows the weekly
    /// limit once it is past the warning level and is the tighter of the two.
    static func menuBarText(
        fiveHour: UsageWindow,
        weekly: UsageWindow,
        hasReading: Bool,
        limit: MenuBarLimit = .automatic,
        style: PercentDisplayStyle,
        warnThreshold: Int
    ) -> String {
        guard hasReading else { return "—" }
        let showsWeekly = switch limit {
        case .automatic:
            weekly.clampedUsedPercent >= Double(warnThreshold)
                && weekly.clampedUsedPercent > fiveHour.clampedUsedPercent
        case .fiveHour: false
        case .weekly: true
        }
        let window = showsWeekly ? weekly : fiveHour
        let percent = style == .used ? window.clampedUsedPercent : window.remainingPercent
        return (showsWeekly ? "W " : "") + "\(Int(percent.rounded()))%"
    }

    func menuBarText(for provider: QuotaProviderKind) -> String {
        let reading: (UsageWindow, UsageWindow, Bool) = switch provider {
        case .claude: (claude.fiveHour, claude.sevenDay, claude.lastUpdated != nil)
        case .codex: (codex.fiveHour, codex.sevenDay, codex.hasQuota)
        case .gemini: (gemini.geminiFiveHour, gemini.geminiWeekly, gemini.hasQuota)
        }
        return Self.menuBarText(
            fiveHour: reading.0, weekly: reading.1, hasReading: reading.2,
            limit: menuBarLimit, style: percentStyle, warnThreshold: warnThreshold
        )
    }

    var quotaSummaryText: String {
        let isLeft = (percentStyle == .remaining)
        let suffix = isLeft ? "left" : "used"
        var parts: [String] = []
        func text(_ window: UsageWindow, _ available: Bool) -> String {
            available ? "\(displayPercent(for: window))%" : "—"
        }
        if enabledProviders.contains(.claude) {
            let f5 = text(claude.fiveHour, claude.lastUpdated != nil)
            let f7 = text(claude.sevenDay, claude.lastUpdated != nil)
            parts.append("Claude: 5h \(f5) / 7d \(f7) \(suffix)")
        }
        if enabledProviders.contains(.codex) {
            let x5 = text(codex.fiveHour, codex.hasQuota)
            let x7 = text(codex.sevenDay, codex.hasQuota)
            parts.append("Codex: 5h \(x5) / 7d \(x7) \(suffix)")
        }
        if enabledProviders.contains(.gemini) {
            let g5 = text(gemini.geminiFiveHour, gemini.hasQuota)
            let g7 = text(gemini.geminiWeekly, gemini.hasQuota)
            parts.append("Gemini: 5h \(g5) / 7d \(g7) \(suffix)")
        }
        return "AI Usage (" + parts.joined(separator: " | ") + ")"
    }

    func copyQuotaSummaryToClipboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(quotaSummaryText, forType: .string)
        showToast(L10n.copiedSummaryToast(isThai: resolvedIsThai))
    }

    func copyCommandToClipboard(_ command: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        showToast(L10n.copiedCommandToast(command: command, isThai: resolvedIsThai))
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
        let isThai = resolvedIsThai
        let hasClaude = enabledProviders.contains(.claude)
        // Providers without a reading must not be reported as healthy or suggested as a backup.
        let hasCodex = enabledProviders.contains(.codex) && codex.hasQuota
        let hasGemini = enabledProviders.contains(.gemini) && gemini.hasQuota

        if hasClaude, !claude.isFresh(), let problem = claude.loginProblem {
            return PaceAdvisory(
                title: L10n.claudeLoginTitle(problem, isRenewing: isRenewingClaudeLogin, isThai: isThai),
                detail: L10n.claudeLoginDetail(problem, isRenewing: isRenewingClaudeLogin, isThai: isThai),
                severity: "warning",
                suggestedTab: .claude,
                claudeLoginProblem: problem
            )
        }
        if hasClaude && !claude.isFresh() {
            return PaceAdvisory(
                title: isThai ? "รอข้อมูลล่าสุดจาก Claude" : "Waiting for Claude usage",
                detail: isThai ? "ตรวจอินเทอร์เน็ตและล็อกอินของ Claude Code แล้วกดรีเฟรช" : "Check your connection and Claude Code login, then refresh.",
                severity: "warning", suggestedTab: .claude)
        }
        if !hasClaude && !hasCodex && !hasGemini {
            return PaceAdvisory(
                title: L10n.advisoryConnectTitle(isThai: isThai),
                detail: L10n.advisoryConnectDetail(isThai: isThai),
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

        let bestForClaudeTab: AIProviderTab? = {
            if hasGemini && (!hasCodex || gHeadroom >= xHeadroom) {
                return .gemini
            }
            if hasCodex {
                return .codexDots
            }
            return nil
        }()
        let bestForClaudeHeadroom: Int? = bestForClaudeTab.map { $0 == .gemini ? Int(gHeadroom.rounded()) : Int(xHeadroom.rounded()) }

        if hasClaude && (cWeekUsed >= Double(critThreshold) || c5hUsed >= Double(critThreshold) || cWeekUsed >= 90 || c5hUsed >= 90) {
            return PaceAdvisory(
                title: L10n.advisoryClaudeCritTitle(usedPercent: Int(max(cWeekUsed, c5hUsed).rounded()), isThai: isThai),
                detail: L10n.advisoryClaudeCritDetail(
                    bestBackupTab: bestForClaudeTab,
                    bestBackupHeadroom: bestForClaudeHeadroom,
                    duetRemainingUSD: claude.duet?.remainingUSD,
                    isThai: isThai
                ),
                severity: "critical",
                suggestedTab: bestForClaudeTab ?? .claude
            )
        }

        if hasCodex && (x5hUsed >= Double(warnThreshold) || xWeekUsed >= Double(warnThreshold)) {
            let canSwitchGemini = hasGemini
            return PaceAdvisory(
                title: L10n.advisoryCodexWarnTitle(usedPercent: Int(max(x5hUsed, xWeekUsed).rounded()), isThai: isThai),
                detail: L10n.advisoryCodexWarnDetail(hasGeminiBackup: canSwitchGemini, isThai: isThai),
                severity: "warning",
                suggestedTab: canSwitchGemini ? .gemini : .codexDots
            )
        }

        if hasGemini && (g5hUsed >= Double(warnThreshold) || gWeekUsed >= Double(warnThreshold)) {
            let backupTab: AIProviderTab? = {
                if hasClaude && (!hasCodex || cHeadroom >= xHeadroom) { return .claude }
                if hasCodex { return .codexDots }
                return nil
            }()
            let backupName = backupTab.map { $0 == .claude ? "Claude" : "Codex" }
            return PaceAdvisory(
                title: L10n.advisoryGeminiWarnTitle(usedPercent: Int(max(g5hUsed, gWeekUsed).rounded()), isThai: isThai),
                detail: L10n.advisoryGeminiWarnDetail(backupName: backupName, isThai: isThai),
                severity: "warning",
                suggestedTab: backupTab
            )
        }

        var limits: [(name: String, isWeekly: Bool, window: UsageWindow, tab: AIProviderTab)] = []
        if hasClaude {
            limits += [("Claude", false, claude.fiveHour, .claude), ("Claude", true, claude.sevenDay, .claude)]
        }
        if hasCodex {
            limits += [("Codex", false, codex.fiveHour, .codexDots), ("Codex", true, codex.sevenDay, .codexDots)]
        }
        if hasGemini {
            limits += [("Gemini", false, gemini.geminiFiveHour, .gemini), ("Gemini", true, gemini.geminiWeekly, .gemini)]
        }
        let now = Date()
        let soonest = limits
            .compactMap { limit in limit.window.runOutDate(now: now).map { (limit: limit, date: $0) } }
            .min { $0.date < $1.date }
        if let soonest, let reset = soonest.limit.window.resetsAt {
            return PaceAdvisory(
                title: L10n.paceRunOutTitle(
                    provider: soonest.limit.name, isWeekly: soonest.limit.isWeekly, date: soonest.date, isThai: isThai
                ),
                detail: L10n.paceRunOutDetail(reset: reset, isThai: isThai),
                severity: "warning",
                suggestedTab: soonest.limit.tab
            )
        }

        var parts: [(String, Int)] = []
        if hasClaude { parts.append(("Claude", Int(cHeadroom.rounded()))) }
        if hasCodex { parts.append(("Codex", Int(xHeadroom.rounded()))) }
        if hasGemini { parts.append(("Gemini", Int(gHeadroom.rounded()))) }

        return PaceAdvisory(
            title: L10n.advisoryHealthyTitle(enabledCount: parts.count, isThai: isThai),
            detail: L10n.advisoryHealthyDetail(parts: parts, isThai: isThai),
            severity: "ok",
            suggestedTab: nil
        )
    }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            showToast(L10n.launchAtLoginFailed(isThai: resolvedIsThai))
        }
        syncLaunchAtLogin()
        if SMAppService.mainApp.status == .requiresApproval {
            // macOS keeps the item off until the user allows it there.
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    /// The user can also change this in System Settings while the app is running.
    func syncLaunchAtLogin() {
        launchAtLogin = (SMAppService.mainApp.status == .enabled)
    }

    var offersLaunchAtLogin: Bool {
        !launchAtLogin && !isLoginItemOfferDismissed
    }

    func dismissLoginItemOffer() {
        isLoginItemOfferDismissed = true
        UserDefaults.standard.set(true, forKey: Self.loginItemOfferDismissedKey)
    }

    var lastLoginRenewal: (date: Date, succeeded: Bool)? {
        guard let date = UserDefaults.standard.object(forKey: Self.loginRenewalDateKey) as? Date else { return nil }
        return (date, UserDefaults.standard.bool(forKey: Self.loginRenewalSucceededKey))
    }

    func startAutoRefresh() {
        refreshTimer?.invalidate()
        let interval = TimeInterval(max(60, refreshIntervalSeconds))
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshAll()
                await self?.checkForUpdates(silent: true)
            }
        }
    }

    /// Reads everything again after the Mac wakes. The network often needs a moment, so a failed
    /// Claude read is retried instead of waiting for the usual 5-minute gap.
    func refreshAfterWake() async {
        for delaySeconds in [4, 15, 45] {
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds) * 1_000_000_000)
            lastRefreshCompleted = nil
            lastClaudeOAuthFetch = nil
            await refreshAll()
            let claudeSettled = !enabledProviders.contains(.claude)
                || claude.dataSource.hasPrefix("Live ") || claude.loginProblem != nil
            if claudeSettled { return }
        }
    }

    func refreshAll(force: Bool = false) async {
        guard !isRefreshing else { return }
        await performRefresh(force: force)
        while needsFollowUpRefresh, !isRefreshing {
            needsFollowUpRefresh = false
            await performRefresh(force: true)
        }
    }

    private func performRefresh(force: Bool) async {
        if !force, let last = lastRefreshCompleted, Date().timeIntervalSince(last) < 30 {
            return
        }
        isRefreshing = true
        defer {
            isRefreshing = false
            lastRefreshCompleted = Date()
        }

        let now = Date()
        let allowOAuth = force || claude.loginProblem != nil || lastClaudeOAuthFetch.map { now.timeIntervalSince($0) >= 300 } ?? true
        if allowOAuth && enabledProviders.contains(.claude) {
            lastClaudeOAuthFetch = now
        }

        let fetchClaude = enabledProviders.contains(.claude)
        let fetchCodex = enabledProviders.contains(.codex)
        let fetchGemini = enabledProviders.contains(.gemini)

        let cachedDuet = Self.loadCachedDuet()
        let cachedLive = Self.loadCachedClaude()
        let currentClaude = self.claude
        let currentCodex = self.codex
        let currentGemini = self.gemini

        async let claudeTask: ClaudeUsageState = fetchClaude
            ? ClaudeService.fetchState(cachedDuet: cachedDuet, cachedLive: cachedLive, allowOAuth: allowOAuth, isUserInitiated: force)
            : currentClaude
        async let codexTask: CodexUsageState = fetchCodex
            ? CodexDotsService.fetchState()
            : currentCodex
        async let geminiTask: GeminiUsageState = fetchGemini
            ? GeminiService.fetchState()
            : currentGemini

        let (fetchedClaude, x, g) = await (claudeTask, codexTask, geminiTask)

        var c = fetchedClaude
        if c.duet == cachedDuet {
            // Nothing new was fetched: keep any credit the user saved while this refresh was running.
            c.duet = Self.loadCachedDuet()
        }
        let resolvedCodex = x.fallingBack(to: self.codex)
        let resolvedGemini = g.fallingBack(to: self.gemini)

        withAnimation(Motion.cardSpring) {
            if fetchClaude { self.claude = c }
            if fetchCodex { self.codex = resolvedCodex }
            if fetchGemini { self.gemini = resolvedGemini }
        }
        if fetchClaude && c.loginProblem == .expired {
            Task { await renewClaudeLogin(isUserInitiated: force) }
        }
        if fetchClaude && c.dataSource.hasPrefix("Live "), let updated = c.lastUpdated {
            Self.saveCachedClaude(
                ClaudeLiveSnapshot(
                    fiveHour: c.fiveHour,
                    sevenDay: c.sevenDay,
                    breakdown: c.breakdown,
                    lastUpdated: updated
                )
            )
        }
        if fetchClaude, let liveDuet = c.duet, liveDuet.source != "Not synced" {
            Self.saveCachedDuet(liveDuet)
        }
        if alertsEnabled {
            QuotaAlertManager.shared.evaluate(
                claude: self.claude,
                codex: self.codex,
                gemini: self.gemini,
                enabledProviders: self.claude.isFresh() ? enabledProviders : enabledProviders.subtracting([.claude]),
                warnThreshold: warnThreshold,
                critThreshold: critThreshold,
                notifyOnReset: notifyOnReset,
                isThai: resolvedIsThai
            )
        }
    }

    /// Has Claude Code renew its expired login, then reads usage again. Tried at most every
    /// 30 minutes in the background; a refresh or button press by the user tries right away.
    func renewClaudeLogin(isUserInitiated: Bool) async {
        guard !isRenewingClaudeLogin, isUserInitiated || Date() >= nextLoginRenewal else { return }
        nextLoginRenewal = Date().addingTimeInterval(1800)
        isRenewingClaudeLogin = true
        let problem = await ClaudeService.renewLogin()
        let renewed = problem == nil
        claude.loginProblem = problem
        UserDefaults.standard.set(Date(), forKey: Self.loginRenewalDateKey)
        UserDefaults.standard.set(renewed, forKey: Self.loginRenewalSucceededKey)
        isRenewingClaudeLogin = false
        guard renewed else { return }
        nextLoginRenewal = .distantPast
        if isRefreshing {
            needsFollowUpRefresh = true
        } else {
            await refreshAll(force: true)
        }
    }

    func openDuetWebSync() {
        if duetSyncController == nil {
            duetSyncController = DuetWebSyncWindowController(
                isThaiProvider: { [weak self] in self?.resolvedIsThai ?? false },
                onSynced: { [weak self] credit in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        Self.saveCachedDuet(credit)
                        withAnimation(Motion.cardSpring) {
                            self.claude.duet = credit
                        }
                    }
                }
            )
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
        return (try? JSONDecoder().decode(ClaudeDuetCredit.self, from: data))?.current()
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
