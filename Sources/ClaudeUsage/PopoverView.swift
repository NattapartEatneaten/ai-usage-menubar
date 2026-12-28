import AppKit
import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: UsageStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabNamespace
    @State private var manualUsedText = ""
    @State private var manualLimitText = "500"
    @State private var manualResetText = "Resets Thu 8:00 AM"

    private var isThai: Bool { store.resolvedIsThai }

    private var visibleTabs: [AIProviderTab] {
        store.visibleTabs
    }

    private func selectTab(_ tab: AIProviderTab) {
        withAnimation(reduceMotion ? nil : Motion.tabSpring) {
            store.selectedTab = tab
        }
    }

    private func accent(for tab: AIProviderTab) -> Color {
        switch tab {
        case .overview: return AITheme.duetStart
        case .claude: return AITheme.claudeAccent
        case .codexDots: return AITheme.codexAccent
        case .gemini: return AITheme.geminiAccent
        }
    }

    private var backdropColors: [Color] {
        switch store.selectedTab {
        case .overview: return [AITheme.claudeAccent, AITheme.geminiAccent, AITheme.codexAccent]
        case .claude: return [AITheme.claudeAccent, AITheme.duetStart, AITheme.claudeAccent]
        case .codexDots: return [AITheme.codexAccent, AITheme.dotsStart, AITheme.codexAccent]
        case .gemini: return [AITheme.geminiAccent, AITheme.duetStart, AITheme.geminiAccent]
        }
    }

    private func isTabVisible(_ tab: AIProviderTab) -> Bool {
        visibleTabs.contains(tab)
    }

    private var isAllDisconnected: Bool {
        let claudeOffline = store.claude.dataSource == "Offline" || store.claude.dataSource == "Loading..."
        return claudeOffline && !store.codex.hasQuota && !store.gemini.hasQuota
    }

    private var hasUpdateAvailable: Bool {
        if case .updateAvailable = store.updateState { return true }
        return false
    }

    var body: some View {
        ZStack {
            GlassBackdrop(colors: backdropColors, isAnimated: store.isPopoverOpen, isOpaque: false)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: store.selectedTab)

            VStack(spacing: 13) {
                headerSection
                segmentedTabBar

                ViewThatFits(in: .vertical) {
                    GlassGroup { selectedContent }.fixedSize(horizontal: false, vertical: true)
                    ScrollView { GlassGroup { selectedContent } }
                }
                .id(store.selectedTab)
                .transition(
                    reduceMotion
                        ? .identity
                        : .asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity)
                )
                .frame(maxHeight: 500)
                .animation(reduceMotion ? nil : Motion.tabSpring, value: store.selectedTab)

                if case .updateAvailable(let info) = store.updateState {
                    Button {
                        NSWorkspace.shared.open(info.dmgURL ?? info.releaseURL)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(AITheme.codexAccent)
                                .frame(width: 6, height: 6)
                            Text(L10n.updateAvailableBanner(version: info.latestVersion, isThai: isThai))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(AITheme.textPrimary)
                            Spacer()
                            Text(L10n.downloadShort(isThai: isThai))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(AITheme.codexAccent)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(AITheme.codexAccent.opacity(0.11), in: Capsule())
                        .overlay(Capsule().strokeBorder(AITheme.codexAccent.opacity(0.32), lineWidth: 0.6))
                    }
                    .buttonStyle(.plain)
                }

                footerBar
            }
            .padding(16)

            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(AITheme.codexAccent)
                        Text(toast)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AITheme.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(AITheme.cardBg, in: Capsule())
                    .overlay(Capsule().strokeBorder(AITheme.codexAccent.opacity(0.40), lineWidth: 0.7))
                    .padding(.bottom, 54)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .frame(width: 416)
        .fixedSize(horizontal: false, vertical: true)
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .sheet(item: $store.requestedSheet) { sheet in
            switch sheet {
            case .duetEditor:
                manualDuetSheet
            case .settings:
                SettingsSheetView(
                    store: store,
                    onOpenDiagnostics: {
                        store.requestedSheet = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                            store.requestedSheet = .diagnostics
                        }
                    },
                    onDismiss: {
                        store.requestedSheet = nil
                    }
                )
            case .diagnostics:
                DiagnosticsSheetView(store: store) {
                    store.requestedSheet = nil
                }
            }
        }
    }

    // MARK: - Header & Tabs

    private var headerSection: some View {
        HStack(spacing: 10) {
            AppMark()

            VStack(alignment: .leading, spacing: 1) {
                Text("AI Usage")
                    .font(.system(size: 17, weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(AITheme.textPrimary)
                Text(currentSourceSummary)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Menu {
                Button {
                    withAnimation(Motion.cardSpring) {
                        store.alertsEnabled.toggle()
                    }
                } label: {
                    HStack {
                        Text(L10n.bellMenuToggleLabel(warn: store.warnThreshold, crit: store.critThreshold, isThai: isThai))
                        if store.alertsEnabled {
                            Image(systemName: "checkmark")
                        }
                    }
                }
                Divider()
                Section(L10n.bellTestSectionLabel(isThai: isThai)) {
                    if store.enabledProviders.contains(.claude) {
                        Button("Test Alert: Claude (\(store.critThreshold)%)") {
                            QuotaAlertManager.shared.sendTestNotification(
                                for: .claude,
                                usedPercent: store.critThreshold,
                                isThai: isThai,
                                warnThreshold: store.warnThreshold,
                                critThreshold: store.critThreshold
                            )
                        }
                    }
                    if store.enabledProviders.contains(.codex) {
                        Button("Test Alert: Codex (\(store.warnThreshold + 3)%)") {
                            QuotaAlertManager.shared.sendTestNotification(
                                for: .codex,
                                usedPercent: min(99, store.warnThreshold + 3),
                                isThai: isThai,
                                warnThreshold: store.warnThreshold,
                                critThreshold: store.critThreshold
                            )
                        }
                    }
                    if store.enabledProviders.contains(.gemini) {
                        Button("Test Alert: Gemini (\(store.warnThreshold + 5)%)") {
                            QuotaAlertManager.shared.sendTestNotification(
                                for: .gemini,
                                usedPercent: min(99, store.warnThreshold + 5),
                                isThai: isThai,
                                warnThreshold: store.warnThreshold,
                                critThreshold: store.critThreshold
                            )
                        }
                    }
                }
            } label: {
                Image(systemName: store.alertsEnabled ? "bell.badge.fill" : "bell.slash")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(store.alertsEnabled ? AITheme.claudeAccent : AITheme.textSecondary)
                    .frame(width: 26, height: 26)
                    .controlPill(tint: store.alertsEnabled ? AITheme.claudeAccent : .clear)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(store.alertsEnabled
                ? L10n.bellMenuToggleLabel(warn: store.warnThreshold, crit: store.critThreshold, isThai: isThai)
                : L10n.bellMutedHelp(isThai: isThai))

            Button {
                store.requestedSheet = .settings
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AITheme.textPrimary)
                        .frame(width: 26, height: 26)
                        .controlPill(tint: hasUpdateAvailable ? AITheme.codexAccent : .clear)
                    if hasUpdateAvailable {
                        Circle()
                            .fill(AITheme.codexAccent)
                            .frame(width: 6, height: 6)
                            .offset(x: 1, y: -1)
                    }
                }
            }
            .buttonStyle(.plain)
            .help(L10n.settingsHelp(isThai: isThai))

            Button {
                Task { await store.refreshAll(force: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AITheme.textPrimary)
                    .frame(width: 26, height: 26)
                    .controlPill()
                    .opacity(store.isRefreshing ? 0.45 : 1)
                    .accessibilityLabel(L10n.refreshHelp(isThai: isThai))
            }
            .buttonStyle(.plain)
            .help(L10n.refreshHelp(isThai: isThai))
        }
    }

    private var claudeStatus: String {
        let state = store.claude
        guard let time = state.lastUpdated else {
            return store.isRefreshing ? (isThai ? "กำลังซิงก์" : "Syncing…") : (isThai ? "เชื่อมต่ออีกครั้ง" : "Reconnect")
        }
        let source = state.dataSource.hasPrefix("Live ") ? state.dataSource : (isThai ? "แคช" : "Cached")
        return source + "  ·  " + time.formatted(date: .omitted, time: .shortened)
    }

    private func sourceLabel(_ source: String, updated: Date?) -> String {
        guard source == "Cached", let updated else { return source }
        return (isThai ? "แคช" : "Cached") + "  ·  " + updated.formatted(date: .omitted, time: .shortened)
    }

    @ViewBuilder private func claudeLoginAction(_ problem: ClaudeLoginProblem) -> some View {
        if problem == .signedOut {
            Button(L10n.copyCommandButton(isThai: isThai)) {
                store.copyCommandToClipboard(L10n.claudeSignInCommand)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        } else if store.isRenewingClaudeLogin {
            ProgressView().controlSize(.small)
        } else {
            Button(L10n.renewClaudeLoginButton(isThai: isThai)) {
                Task { await store.renewClaudeLogin(isUserInitiated: true) }
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func missingQuotaNote(service: String, detail: String?) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 3) {
                Text(isThai ? "ยังไม่มีข้อมูลโควตา \(service)" : "No \(service) quota data yet")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(AITheme.warning)
                if let detail {
                    Text(detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(AITheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var currentSourceSummary: String {
        switch store.selectedTab {
        case .overview:
            return isThai ? "ภาพรวมโควตา  ·  5 ชั่วโมงและรายสัปดาห์" : "Usage overview  ·  Session & weekly"
        case .claude:
            return claudeStatus
        case .codexDots:
            let plan = store.codex.planType.isEmpty ? "Codex" : store.codex.planType
            return "\(plan) • \(sourceLabel(store.codex.dataSource, updated: store.codex.lastUpdated))"
        case .gemini:
            return "\(sourceLabel(store.gemini.dataSource, updated: store.gemini.lastUpdated)) • \(store.gemini.todayPrompts) prompts today"
        }
    }

    @ViewBuilder private var selectedContent: some View {
        switch store.selectedTab {
        case .overview: overviewTabContent
        case .claude: claudeTabContent
        case .codexDots: codexDotsTabContent
        case .gemini: geminiTabContent
        }
    }

    private func tabLabel(_ tab: AIProviderTab) -> String {
        switch tab {
        case .overview: return isThai ? "ภาพรวม" : "Overview"
        case .codexDots: return "Codex"
        case .claude, .gemini: return tab.title
        }
    }

    private var segmentedTabBar: some View {
        HStack(spacing: 2) {
            ForEach(visibleTabs) { tab in
                let isSelected = store.selectedTab == tab
                Button { selectTab(tab) } label: {
                    Text(tabLabel(tab))
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? AITheme.textPrimary : AITheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(accent(for: tab).opacity(0.30))
                                    .overlay(Capsule().strokeBorder(accent(for: tab).opacity(0.55), lineWidth: 0.8))
                                    .matchedGeometryEffect(id: "selectedTab", in: tabNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .glassSurface(in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isThai ? "บริการ" : "Provider")
    }

    private var overviewTabContent: some View {
        let advisory = store.paceAdvisory
        let advisoryColor: Color = {
            switch advisory.severity {
            case "critical": return AITheme.critical
            case "warning": return AITheme.warning
            default: return AITheme.codexAccent
            }
        }()

        return VStack(spacing: 10) {
            // Smart Pace Advisor Card
            Panel {
                HStack(spacing: 10) {
                    Image(systemName: advisory.severity == "ok" ? "checkmark.circle" : "exclamationmark.circle")
                        .font(.title3)
                        .foregroundStyle(advisoryColor)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(advisory.title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(AITheme.textPrimary)
                        Text(advisory.detail)
                            .font(.system(size: 10.5))
                            .foregroundStyle(AITheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    if let problem = advisory.claudeLoginProblem {
                        claudeLoginAction(problem)
                    } else if let target = advisory.suggestedTab, isTabVisible(target) {
                        Button(L10n.openTabButton(isThai: isThai)) {
                            selectTab(target)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(advisoryColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(advisoryColor.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(advisoryColor.opacity(0.32), lineWidth: 0.55))
                    } else if isAllDisconnected {
                        Button(L10n.setupGuideButton(isThai: isThai)) {
                            store.requestedSheet = .diagnostics
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AITheme.geminiAccent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(AITheme.geminiAccent.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(AITheme.geminiAccent.opacity(0.32), lineWidth: 0.55))
                    }
                }
            }

            if store.offersLaunchAtLogin {
                Panel {
                    HStack(spacing: 8) {
                        Text(L10n.loginItemOffer(isThai: isThai))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AITheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button(L10n.loginItemOfferDismiss(isThai: isThai)) { store.dismissLoginItemOffer() }
                            .buttonStyle(.borderless)
                        Button(L10n.loginItemOfferAccept(isThai: isThai)) { store.toggleLaunchAtLogin() }
                            .buttonStyle(.bordered)
                    }
                    .controlSize(.small)
                }
            }

            // Compact Provider Command Strips (respecting visible providers)
            if store.enabledProviders.contains(.claude) {
                providerStrip(
                    tab: .claude,
                    name: "Claude Pro",
                    subtitle: claudeStatus,
                    fiveHour: store.claude.fiveHour,
                    weekly: store.claude.sevenDay,
                    accent: AITheme.claudeAccent
                )
            }

            if store.enabledProviders.contains(.codex) {
                providerStrip(
                    tab: .codexDots,
                    name: "Codex & Dots",
                    subtitle: store.codex.dataSource == "Cached"
                        ? sourceLabel("Cached", updated: store.codex.lastUpdated)
                        : store.codex.planType,
                    fiveHour: store.codex.fiveHour,
                    weekly: store.codex.sevenDay,
                    accent: AITheme.codexAccent
                )
            }

            if store.enabledProviders.contains(.gemini) {
                providerStrip(
                    tab: .gemini,
                    name: "Gemini",
                    subtitle: store.gemini.hasLiveQuota
                        ? "Antigravity"
                        : (store.gemini.hasQuota ? sourceLabel("Cached", updated: store.gemini.lastUpdated) : "—"),
                    fiveHour: store.gemini.geminiFiveHour,
                    weekly: store.gemini.geminiWeekly,
                    accent: AITheme.geminiAccent
                )
            }

            if store.enabledProviders.contains(.claude) {
                Button { selectTab(.claude) } label: {
                    HStack {
                        Text("Claude Duet").font(.callout)
                        Spacer()
                        if let credit = store.claude.duet {
                            Text(String(format: isThai ? "เหลือ $%.2f" : "$%.2f left", credit.remainingUSD))
                                .monospacedDigit().fontWeight(.medium)
                        } else {
                            Text(isThai ? "ซิงก์เครดิต" : "Sync credit")
                        }
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowButtonStyle())
            }
        }
    }

    private func providerStrip(
        tab: AIProviderTab,
        name: String,
        subtitle: String,
        fiveHour: UsageWindow,
        weekly: UsageWindow,
        accent: Color
    ) -> some View {
        let fhVal = store.displayPercent(for: fiveHour)
        let wkVal = store.displayPercent(for: weekly)
        let suffix = store.percentStyle == .used ? (isThai ? "ใช้แล้ว" : "used") : (isThai ? "เหลือ" : "left")
        let missing = (tab == .claude && store.claude.lastUpdated == nil)
            || (tab == .codexDots && !store.codex.hasQuota)
            || (tab == .gemini && !store.gemini.hasQuota)
        let fhColor = AITheme.statusColor(for: fiveHour.usedPercent, base: accent)
        let wkColor = AITheme.statusColor(for: weekly.usedPercent, base: accent)

        return Button {
            selectTab(tab)
        } label: {
            Panel(tint: accent) {
                VStack(spacing: 7) {
                    HStack(spacing: 8) {
                        if let logo = MenuBarBadgeRenderer.brandImage(for: tab) {
                            Image(nsImage: logo)
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                                .foregroundStyle(accent)
                                .accessibilityHidden(true)
                        }
                        Text(name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AITheme.textPrimary)
                        Spacer()
                        Text(subtitle)
                            .font(.system(size: 10))
                            .foregroundStyle(AITheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(AITheme.textSecondary.opacity(0.7))
                    }

                    if missing {
                        Text(isThai ? "แตะเพื่อดูสถานะการเชื่อมต่อ" : "View connection details")
                            .font(.caption).foregroundStyle(AITheme.warning)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                    HStack(alignment: .top, spacing: 18) {
                        QuotaLine(
                            label: isThai ? "5 ชั่วโมง" : "5 hours",
                            reset: fiveHour.resetsAt,
                            percentValue: fhVal,
                            suffix: suffix,
                            fillFraction: store.percentStyle == .used ? fiveHour.clampedUsedPercent / 100.0 : fiveHour.remainingPercent / 100.0,
                            color: fhColor,
                            paceMarker: fiveHour.paceMarker(style: store.percentStyle),
                            runOutText: fiveHour.runOutDate().map { L10n.runsOutAbout($0, isThai: isThai) }
                        )
                        QuotaLine(
                            label: isThai ? "สัปดาห์" : "Weekly",
                            reset: weekly.resetsAt,
                            percentValue: wkVal,
                            suffix: suffix,
                            fillFraction: store.percentStyle == .used ? weekly.clampedUsedPercent / 100.0 : weekly.remainingPercent / 100.0,
                            color: wkColor,
                            paceMarker: weekly.paceMarker(style: store.percentStyle),
                            runOutText: weekly.runOutDate().map { L10n.runsOutAbout($0, isThai: isThai) }
                        )
                    }
                    }
                }
            }
        }
        .buttonStyle(RowButtonStyle())
        .help(L10n.paceMarkerHelp(isThai: isThai))
    }

    // MARK: - Claude Tab (with Claude Duet Credit Hero)

    private var claudeTabContent: some View {
        VStack(spacing: 10) {
            if !store.claude.isFresh(), let problem = store.claude.loginProblem {
                Panel {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L10n.claudeLoginTitle(problem, isRenewing: store.isRenewingClaudeLogin, isThai: isThai))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(AITheme.warning)
                            Text(L10n.claudeLoginDetail(problem, isRenewing: store.isRenewingClaudeLogin, isThai: isThai))
                                .font(.system(size: 10.5))
                                .foregroundStyle(AITheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        claudeLoginAction(problem)
                    }
                }
            } else if !store.claude.isFresh() {
                Button(L10n.openDiagnosticsButton(isThai: isThai)) { store.requestedSheet = .diagnostics }
                    .buttonStyle(.borderedProminent)
            }
            if store.claude.lastUpdated != nil {
            HStack(spacing: 10) {
                QuotaSummary(
                    title: "5h Session",
                    window: store.claude.fiveHour,
                    baseAccent: AITheme.claudeAccent,
                    percentStyle: store.percentStyle,
                    isThai: isThai
                )
                QuotaSummary(
                    title: "This Week",
                    window: store.claude.sevenDay,
                    baseAccent: AITheme.claudeAccent,
                    percentStyle: store.percentStyle,
                    isThai: isThai
                )
            }

            }
            claudeDuetHeroCard

            if !store.claude.breakdown.isEmpty {
                claudeBreakdownCard
            }

            InteractivePromptChartCard(
                title: "Claude 7-Day Prompts",
                todayCount: store.claude.todayPrompts,
                counts: store.claude.dailyCounts,
                accent: AITheme.claudeAccent
            )
        }
    }

    private var claudeDuetHeroCard: some View {
        let duet = store.claude.duet
        let usedUSD = duet?.usedUSD ?? 0
        let limitUSD = duet?.limitUSD ?? 500
        let progress = duet?.usedPercent ?? 0

        return Panel {
            ZStack {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(AITheme.duetStart)
                        Text("Claude Duet Credit")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(AITheme.textPrimary)

                        Text("PROMO")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(AITheme.duetStart)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AITheme.duetStart.opacity(0.15), in: Capsule())
                            .overlay(Capsule().strokeBorder(AITheme.duetStart.opacity(0.32), lineWidth: 0.55))

                        Spacer()

                        Button {
                            manualUsedText = duet.map { String(format: "%.2f", $0.usedUSD) } ?? ""
                            manualLimitText = duet.map { String(format: "%.0f", $0.limitUSD) } ?? "500"
                            manualResetText = duet?.resetsAtText ?? "Resets Thu 8:00 AM"
                            store.requestedSheet = .duetEditor
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(AITheme.textSecondary)
                                .frame(width: 22, height: 22)
                                .background(Color.primary.opacity(0.08), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .help(L10n.duetEditHelp(isThai: isThai))

                        Button {
                            store.openDuetWebSync()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 9.5, weight: .bold))
                                Text("Sync")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.14), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.22), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help(L10n.duetSyncHelp(isThai: isThai))
                    }

                    if let duet {
                        HStack(alignment: .firstTextBaseline) {
                            Text(String(format: "$%.2f", usedUSD))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundStyle(AITheme.textPrimary)
                                .contentTransition(.numericText())
                            Text(String(format: "/ $%.0f USD used", limitUSD))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(AITheme.textSecondary)
                            Spacer()
                            Text(String(format: "$%.2f left", duet.remainingUSD))
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.duetStart)
                        }

                        QuotaBar(
                            progress: progress / 100.0,
                            color: AITheme.duetStart
                        )

                        HStack {
                            Text("\(duet.resetsAtText) • Until \(duet.expiresText)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(AITheme.textSecondary)
                            Spacer()
                            Button {
                                if let url = URL(string: "https://claude.ai/settings/usage") {
                                    NSWorkspace.shared.open(url)
                                }
                            } label: {
                                Text("\(duet.source) • Web ↗")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(AITheme.duetStart.opacity(0.95))
                            }
                            .buttonStyle(.plain)
                            .help(L10n.claudeUsageWebHelp(isThai: isThai))
                        }
                    } else {
                        HStack(alignment: .bottom, spacing: 8) {
                            Text(L10n.duetEmptyHint(isThai: isThai))
                                .font(.system(size: 11))
                                .foregroundStyle(AITheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            Button {
                                if let url = URL(string: "https://claude.ai/settings/usage") {
                                    NSWorkspace.shared.open(url)
                                }
                            } label: {
                                Text("Usage Web ↗")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(AITheme.duetStart)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(AITheme.duetStart.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var claudeBreakdownCard: some View {
        let rows = store.claude.breakdown.filter { $0.percent > 0 || $0.key == "claude_code" || $0.key == "chat" }
        return Panel {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Weekly Breakdown")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                    Spacer()
                    Text("% of 7d usage")
                        .font(.system(size: 10))
                        .foregroundStyle(AITheme.textSecondary.opacity(0.8))
                }

                GeometryReader { geo in
                    let total = max(1.0, rows.reduce(0.0) { $0 + $1.percent })
                    HStack(spacing: 2) {
                        ForEach(rows) { row in
                            if row.percent > 0 {
                                Capsule()
                                    .fill(breakdownColor(for: row.key))
                                    .frame(width: max(8, geo.size.width * (row.percent / total)))
                            }
                        }
                    }
                }
                .frame(height: 6)

                HStack(spacing: 12) {
                    ForEach(rows) { row in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(breakdownColor(for: row.key))
                                .frame(width: 6, height: 6)
                            Text("\(row.displayName) \(Int(row.percent.rounded()))%")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(AITheme.textPrimary)
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    private func breakdownColor(for key: String) -> Color {
        switch key {
        case "claude_code": return AITheme.claudeAccent
        case "chat": return AITheme.geminiAccent
        case "cowork": return AITheme.codexAccent
        default: return AITheme.textSecondary
        }
    }

    // MARK: - Codex & Dots Tab

    private var codexDotsTabContent: some View {
        VStack(spacing: 10) {
            if store.codex.hasQuota {
                HStack(spacing: 10) {
                    QuotaSummary(
                        title: "5h Shared",
                        window: store.codex.fiveHour,
                        baseAccent: AITheme.codexAccent,
                        percentStyle: store.percentStyle,
                    isThai: isThai
                    )
                    QuotaSummary(
                        title: "Weekly Shared",
                        window: store.codex.sevenDay,
                        baseAccent: AITheme.codexAccent,
                        percentStyle: store.percentStyle,
                    isThai: isThai
                    )
                }
            } else {
                missingQuotaNote(service: "Codex", detail: store.codex.error)
            }

            dotsHeroCard

            Panel {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Account")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary)
                        Text(store.codex.email.isEmpty ? "Not signed in" : store.codex.email)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(AITheme.textPrimary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        if let url = URL(string: "https://chatgpt.com/codex/settings/usage") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Text("Web ↗")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(AITheme.dotsStart)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(AITheme.dotsStart.opacity(0.12), in: Capsule())
                            .overlay(Capsule().strokeBorder(AITheme.dotsStart.opacity(0.28), lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.codexUsageWebHelp(isThai: isThai))
                    statPill(label: "Today", value: "\(store.codex.dots.todaySessions)")
                    statPill(label: "Sessions", value: "\(store.codex.dots.totalSessions)")
                }
            }
        }
    }

    private var dotsHeroCard: some View {
        let dots = store.codex.dots
        let delegatedRemaining = min(
            store.codex.fiveHour.remainingPercent,
            store.codex.sevenDay.remainingPercent
        )

        return Panel {
            VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("ChatGPT Dots")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AITheme.textPrimary)

                                let badgeColor = dots.directWorkCovered ? AITheme.codexAccent : AITheme.critical
                                Text(dots.directWorkCovered ? "DIRECT FREE" : "LIMITED")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(badgeColor)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(badgeColor.opacity(0.15), in: Capsule())
                                    .overlay(Capsule().strokeBorder(badgeColor.opacity(0.32), lineWidth: 0.55))
                            }
                            Text(L10n.dotsStatusBadge(directCovered: dots.directWorkCovered, isThai: isThai))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(AITheme.dotsStart)
                        }

                        Spacer()
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Delegated Pool (Codex / Work)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(AITheme.textSecondary)
                            Spacer()
                            Text(store.codex.hasQuota ? "\(Int(delegatedRemaining.rounded()))% capacity left" : "—")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textPrimary)
                        }

                        QuotaBar(
                            progress: store.codex.hasQuota ? delegatedRemaining / 100.0 : 0,
                            color: AITheme.dotsStart
                        )
                    }

                    HStack(spacing: 6) {
                        if dots.astraAvailable {
                            miniBadge(icon: "bolt.fill", text: "GPT-6 Astra Ready", color: AITheme.dotsStart)
                        }
                        miniBadge(icon: "creditcard.fill", text: "Credits: $\(dots.creditsBalance)", color: AITheme.textSecondary)
                        miniBadge(icon: "arrow.counterclockwise", text: "Resets: \(dots.bankedResets)", color: AITheme.textSecondary)
                        Spacer()
                    }
                }
        }
    }

    // MARK: - Gemini Tab

    private var geminiTabContent: some View {
        let thirdPartyRemaining = min(
            store.gemini.thirdPartyFiveHour.remainingPercent,
            store.gemini.thirdPartyWeekly.remainingPercent
        )

        return VStack(spacing: 10) {
            if store.gemini.hasQuota {
                HStack(spacing: 10) {
                    QuotaSummary(
                        title: "Gemini 5h",
                        window: store.gemini.geminiFiveHour,
                        baseAccent: AITheme.geminiAccent,
                        percentStyle: store.percentStyle,
                    isThai: isThai
                    )
                    QuotaSummary(
                        title: "Gemini Weekly",
                        window: store.gemini.geminiWeekly,
                        baseAccent: AITheme.geminiAccent,
                        percentStyle: store.percentStyle,
                    isThai: isThai
                    )
                }
            } else {
                missingQuotaNote(service: "Gemini", detail: isThai ? "เปิดหน้าตรวจสอบการเชื่อมต่อเพื่อดูสถานะ agy CLI" : "Open diagnostics to check the agy CLI.")
            }

            Panel {
                VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Antigravity 3P (Claude & GPT)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AITheme.textPrimary)
                            Spacer()
                            let liveColor = store.gemini.hasLiveQuota ? AITheme.geminiAccent : AITheme.textSecondary
                            Text(store.gemini.hasLiveQuota ? "LIVE" : (store.gemini.hasQuota ? "CACHED" : "LOCAL"))
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(liveColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(liveColor.opacity(0.15), in: Capsule())
                                .overlay(Capsule().strokeBorder(liveColor.opacity(0.32), lineWidth: 0.55))
                        }

                        HStack {
                            Text(store.gemini.hasQuota ? "5h: \(Int(store.gemini.thirdPartyFiveHour.remainingPercent.rounded()))% left" : "5h: —")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textSecondary)
                            Text("•")
                                .foregroundStyle(AITheme.textSecondary)
                            Text(store.gemini.hasQuota ? "Weekly: \(Int(store.gemini.thirdPartyWeekly.remainingPercent.rounded()))% left" : "Weekly: —")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textSecondary)
                            Spacer()
                        }

                        QuotaBar(
                            progress: store.gemini.hasQuota ? thirdPartyRemaining / 100.0 : 0,
                            color: AITheme.geminiAccent
                        )

                        HStack(spacing: 8) {
                            statPill(label: "Today", value: "\(store.gemini.todayPrompts)")
                            statPill(label: "Total", value: "\(store.gemini.totalPrompts)")
                            statPill(label: "Chats", value: "\(store.gemini.totalConversations)")
                            Spacer()
                        }
                    }
            }

            InteractivePromptChartCard(
                title: "Gemini CLI 7-Day Prompts",
                todayCount: store.gemini.todayPrompts,
                counts: store.gemini.dailyCounts,
                accent: AITheme.geminiAccent
            )
        }
    }

    // MARK: - Shared Helpers & Footer

    private func statPill(label: String, value: String) -> some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(AITheme.textPrimary)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(AITheme.textSecondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func miniBadge(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
            Text(text)
                .font(.system(size: 9.5, weight: .semibold))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }

    private var footerBar: some View {
        VStack(spacing: 8) {
            Rectangle()
                .fill(AITheme.hairline)
                .frame(height: 0.5)

            HStack(spacing: 6) {
                Menu {
                    Section("Menu Bar Display") {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Button {
                                store.menuBarMode = mode
                            } label: {
                                HStack {
                                    Text(mode.shortTitle)
                                    if store.menuBarMode == mode {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }
                    Divider()
                    Button {
                        store.toggleLaunchAtLogin()
                    } label: {
                        HStack {
                            Text("Launch at Login")
                            if store.launchAtLogin {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "menubar.rectangle")
                        Text("Bar: \(store.menuBarMode.shortTitle)")
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary)
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 4.5)
                    .controlPill()
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button {
                    withAnimation(Motion.cardSpring) {
                        store.percentStyle = (store.percentStyle == .used) ? .remaining : .used
                    }
                } label: {
                    Text(store.percentStyle.shortTitle)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AITheme.textPrimary)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 4.5)
                        .controlPill()
                }
                .buttonStyle(.plain)
                .help(L10n.percentStyleHelp(isThai: isThai))

                Button {
                    store.copyQuotaSummaryToClipboard()
                } label: {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(AITheme.textSecondary)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 4.5)
                        .controlPill()
                }
                .buttonStyle(.plain)
                .help(L10n.copySummaryHelp(isThai: isThai))

                Spacer()

                if let updated = [store.claude.lastUpdated, store.codex.lastUpdated, store.gemini.lastUpdated].compactMap({ $0 }).max() {
                    Text(updated, style: .time)
                        .font(.system(size: 10, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(AITheme.textSecondary.opacity(0.65))
                }

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(AITheme.textSecondary.opacity(0.85))
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4.5)
                .controlPill()
            }
        }
    }

    private var manualDuetSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.manualDuetTitle(isThai: isThai))
                .font(.system(size: 14, weight: .bold))
            Text(L10n.manualDuetSubtitle(isThai: isThai))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Used (USD)").font(.system(size: 11, weight: .medium))
                    TextField("75.82", text: $manualUsedText)
                        .textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly Limit (USD)").font(.system(size: 11, weight: .medium))
                    TextField("500", text: $manualLimitText)
                        .textFieldStyle(.roundedBorder)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Reset schedule").font(.system(size: 11, weight: .medium))
                TextField("Resets Thu 8:00 AM", text: $manualResetText)
                    .textFieldStyle(.roundedBorder)
            }

            HStack {
                Spacer()
                Button(L10n.cancel(isThai: isThai)) { store.requestedSheet = nil }
                Button(L10n.save(isThai: isThai)) {
                    let used = Double(manualUsedText.replacingOccurrences(of: ",", with: "")) ?? 0
                    let limit = Double(manualLimitText.replacingOccurrences(of: ",", with: "")) ?? 500
                    store.saveManualDuet(usedUSD: used, limitUSD: limit, resetsAtText: manualResetText)
                    store.requestedSheet = nil
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(width: 340)
    }
}

private struct QuotaLine: View {
    let label: String
    let reset: Date?
    let percentValue: Int
    let suffix: String
    let fillFraction: Double
    let color: Color
    let paceMarker: Double?
    let runOutText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(label).font(.callout).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text("\(percentValue)%")
                    .font(.system(size: 16, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(color == AITheme.critical ? color : AITheme.textPrimary)
                Text(suffix).font(.caption).foregroundStyle(.secondary)
            }
            QuotaBar(progress: fillFraction, color: color, paceMarker: paceMarker)
            if let reset {
                Label(reset.formatted(.dateTime.weekday(.abbreviated).hour().minute()), systemImage: "arrow.clockwise")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let runOutText {
                Label(runOutText, systemImage: "hourglass")
                    .font(.caption).foregroundStyle(AITheme.warning)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
