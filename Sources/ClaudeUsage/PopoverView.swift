import AppKit
import SwiftUI

struct PopoverView: View {
    @ObservedObject var store: UsageStore
    @Namespace private var tabNamespace

    @State private var slideForward = true
    @State private var manualUsedText = ""
    @State private var manualLimitText = "500"
    @State private var manualResetText = "Resets Thu 8:00 AM"

    private var isThai: Bool { store.resolvedIsThai }

    private var visibleTabs: [AIProviderTab] {
        store.visibleTabs
    }

    private func selectTab(_ tab: AIProviderTab) {
        let curIdx = visibleTabs.firstIndex(of: store.selectedTab) ?? 0
        let newIdx = visibleTabs.firstIndex(of: tab) ?? 0
        slideForward = newIdx >= curIdx
        withAnimation(Motion.tabSpring) {
            store.selectedTab = tab
        }
    }

    private var directionalTabTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity
                .combined(with: .scale(scale: 0.985))
                .combined(with: .move(edge: slideForward ? .trailing : .leading)),
            removal: .opacity
                .combined(with: .scale(scale: 0.985))
                .combined(with: .move(edge: slideForward ? .leading : .trailing))
        )
    }

    private func isTabVisible(_ tab: AIProviderTab) -> Bool {
        visibleTabs.contains(tab)
    }

    private var isAllDisconnected: Bool {
        let claudeOffline = store.claude.dataSource == "Offline" || store.claude.dataSource == "Loading..."
        return claudeOffline && store.codex.email.isEmpty && !store.gemini.hasLiveQuota
    }

    private var hasUpdateAvailable: Bool {
        if case .updateAvailable = store.updateState { return true }
        return false
    }

    var body: some View {
        ZStack {
            VisualEffectBackground()
            AmbientProviderGlow(tab: store.selectedTab, isAnimating: store.isPopoverOpen)

            VStack(spacing: 13) {
                headerSection
                segmentedTabBar

                ScrollView(.vertical, showsIndicators: false) {
                    ZStack {
                        switch store.selectedTab {
                        case .overview:
                            overviewTabContent
                                .transition(directionalTabTransition)
                        case .claude:
                            claudeTabContent
                                .transition(directionalTabTransition)
                        case .codexDots:
                            codexDotsTabContent
                                .transition(directionalTabTransition)
                        case .gemini:
                            geminiTabContent
                                .transition(directionalTabTransition)
                        }
                    }
                    .animation(Motion.tabSpring, value: store.selectedTab)
                    .clipped()
                }
                .frame(maxHeight: 486)
                .clipped()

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
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(AITheme.codexAccent.opacity(0.40), lineWidth: 0.7))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                    .padding(.bottom, 54)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .allowsHitTesting(false)
            }
        }
        .frame(width: 416)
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
            ClaudeHeaderLineEmblem(isRefreshing: store.isRefreshing, isAnimating: store.isPopoverOpen)

            VStack(alignment: .leading, spacing: 1) {
                Text("AI Usage")
                    .font(.system(size: 17, weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(AITheme.textPrimary)
                Text(currentSourceSummary)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary)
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
                    .glassCapsule(tint: store.alertsEnabled ? AITheme.claudeAccent : .clear)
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
                        .glassCapsule(tint: hasUpdateAvailable ? AITheme.codexAccent : .clear)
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
                    .glassCapsule()
                    .rotationEffect(.degrees(store.isRefreshing ? 360 : 0))
                    .animation(
                        store.isRefreshing
                            ? .linear(duration: 0.9).repeatForever(autoreverses: false)
                            : .default,
                        value: store.isRefreshing
                    )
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

    private var currentSourceSummary: String {
        switch store.selectedTab {
        case .overview:
            return isThai ? "ภาพรวมโควตา  ·  5 ชั่วโมงและรายสัปดาห์" : "Usage overview  ·  Session & weekly"
        case .claude:
            return claudeStatus
        case .codexDots:
            let plan = store.codex.planType.isEmpty ? "Codex" : store.codex.planType
            return "\(plan) • \(store.codex.dataSource)"
        case .gemini:
            return "\(store.gemini.dataSource) • \(store.gemini.todayPrompts) prompts today"
        }
    }

    private var segmentedTabBar: some View {
        HStack(spacing: 4) {
            ForEach(visibleTabs) { tab in
                let isSelected = store.selectedTab == tab
                Button {
                    selectTab(tab)
                } label: {
                    VStack(spacing: 3) {
                        HStack(spacing: 5) {
                            if let brandImg = MenuBarBadgeRenderer.brandImage(for: tab) {
                                Image(nsImage: brandImg)
                                    .renderingMode(.template)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 11, height: 11)
                                    .foregroundStyle(dotIndicatorColor(for: tab))
                            } else {
                                Image(systemName: tab.symbolName)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(isSelected ? AITheme.claudeAccent : AITheme.textSecondary)
                            }
                            Text(tab.title)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? AITheme.textPrimary : AITheme.textSecondary)
                                .lineLimit(1)
                        }

                        if let ratio = tabQuotaRatio(for: tab) {
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.10))
                                    .frame(width: 24, height: 2)
                                Capsule()
                                    .fill(dotIndicatorColor(for: tab))
                                    .frame(width: max(2, 24 * ratio), height: 2)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .contentShape(Capsule())
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.13))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.28), Color.white.opacity(0.06)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.6
                                        )
                                )
                                .shadow(color: Color.black.opacity(0.16), radius: 4, y: 1.5)
                                .matchedGeometryEffect(id: "ActiveTabPill", in: tabNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(Color.white.opacity(0.045))
            }
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.55
                )
        )
    }

    private func tabQuotaRatio(for tab: AIProviderTab) -> Double? {
        switch tab {
        case .overview:
            return nil
        case .claude:
            let pct = max(store.claude.fiveHour.clampedUsedPercent, store.claude.sevenDay.clampedUsedPercent)
            return min(max(pct / 100.0, 0), 1)
        case .codexDots:
            let pct = max(store.codex.fiveHour.clampedUsedPercent, store.codex.sevenDay.clampedUsedPercent)
            return min(max(pct / 100.0, 0), 1)
        case .gemini:
            let pct = max(store.gemini.geminiFiveHour.clampedUsedPercent, store.gemini.geminiWeekly.clampedUsedPercent)
            return min(max(pct / 100.0, 0), 1)
        }
    }

    private func dotIndicatorColor(for tab: AIProviderTab) -> Color {
        switch tab {
        case .overview:
            return AITheme.claudeAccent
        case .claude:
            return AITheme.statusColor(for: store.claude.sevenDay.usedPercent, base: AITheme.claudeAccent)
        case .codexDots:
            return AITheme.statusColor(for: store.codex.fiveHour.usedPercent, base: AITheme.dotsStart)
        case .gemini:
            return AITheme.statusColor(for: store.gemini.geminiWeekly.usedPercent, base: AITheme.geminiAccent)
        }
    }

    // MARK: - Unified "All" Overview Tab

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
            GlassCard(
                borderGradient: LinearGradient(
                    colors: [advisoryColor.opacity(0.28), AITheme.hairline],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                backgroundGradient: LinearGradient(
                    colors: [advisoryColor.opacity(0.07), AITheme.cardBg],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            ) {
                HStack(spacing: 10) {
                    SonarPulseDot(
                        color: advisoryColor,
                        isAnimating: store.isPopoverOpen,
                        isUrgent: advisory.severity != "ok"
                    )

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

                    if let target = advisory.suggestedTab, isTabVisible(target) {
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
            .staggeredCard(index: 0, trigger: store.selectedTab)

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
                .staggeredCard(index: 1, trigger: store.selectedTab)
            }

            if store.enabledProviders.contains(.codex) {
                providerStrip(
                    tab: .codexDots,
                    name: "Codex & Dots",
                    subtitle: store.codex.planType,
                    fiveHour: store.codex.fiveHour,
                    weekly: store.codex.sevenDay,
                    accent: AITheme.dotsStart
                )
                .staggeredCard(index: 2, trigger: store.selectedTab)
            }

            if store.enabledProviders.contains(.gemini) {
                providerStrip(
                    tab: .gemini,
                    name: "Gemini",
                    subtitle: store.gemini.hasLiveQuota ? "Antigravity" : "—",
                    fiveHour: store.gemini.geminiFiveHour,
                    weekly: store.gemini.geminiWeekly,
                    accent: AITheme.geminiAccent
                )
                .staggeredCard(index: 3, trigger: store.selectedTab)
            }

            // Promo & Agent Glance Row (Claude Duet + ChatGPT Dots)
            if store.enabledProviders.contains(.claude) || store.enabledProviders.contains(.codex) {
                HStack(spacing: 10) {
                    if store.enabledProviders.contains(.claude) {
                        Button {
                            selectTab(.claude)
                        } label: {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text("Claude Duet")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(AITheme.textPrimary)
                                        Spacer()
                                        Text("PROMO")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(AITheme.duetStart)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(AITheme.duetStart.opacity(0.15), in: Capsule())
                                            .overlay(Capsule().strokeBorder(AITheme.duetStart.opacity(0.32), lineWidth: 0.55))
                                    }
                                    if let duet = store.claude.duet {
                                        Text(String(format: "$%.2f left", duet.remainingUSD))
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(AITheme.duetStart)
                                        Text(String(format: "$%.2f / $%.0f used", duet.usedUSD, duet.limitUSD))
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(AITheme.textSecondary)
                                    } else {
                                        Text("Tap to Sync")
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(AITheme.duetStart)
                                        Text("$500/wk pool")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(AITheme.textSecondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .buttonStyle(TactileGlassButtonStyle())
                    }

                    if store.enabledProviders.contains(.codex) {
                        Button {
                            selectTab(.codexDots)
                        } label: {
                            GlassCard {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Text("ChatGPT Dots")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(AITheme.textPrimary)
                                        Spacer()
                                        let badgeColor = store.codex.dots.directWorkCovered ? AITheme.codexAccent : AITheme.critical
                                        Text(store.codex.dots.directWorkCovered ? "FREE" : "CAP")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundStyle(badgeColor)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(badgeColor.opacity(0.15), in: Capsule())
                                            .overlay(Capsule().strokeBorder(badgeColor.opacity(0.32), lineWidth: 0.55))
                                    }
                                    Text(store.codex.dots.directWorkCovered ? "Direct Free" : "Limited")
                                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AITheme.dotsStart)
                                    Text(store.codex.dots.astraAvailable ? "GPT-6 Astra Ready" : "Delegated 5h/7d")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(AITheme.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .buttonStyle(TactileGlassButtonStyle())
                    }
                }
                .staggeredCard(index: 4, trigger: store.selectedTab)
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
        let missing = tab == .claude && store.claude.lastUpdated == nil
        let fhColor = AITheme.statusColor(for: fiveHour.usedPercent, base: accent)
        let wkColor = AITheme.statusColor(for: weekly.usedPercent, base: accent)

        return Button {
            selectTab(tab)
        } label: {
            GlassCard(
                borderGradient: LinearGradient(colors: [accent.opacity(0.44), AITheme.hairline], startPoint: .topLeading, endPoint: .bottomTrailing),
                backgroundGradient: LinearGradient(colors: [accent.opacity(0.12), AITheme.cardBg], startPoint: .leading, endPoint: .trailing)
            ) {
                VStack(spacing: 7) {
                    HStack(spacing: 8) {
                        if let logo = MenuBarBadgeRenderer.brandImage(for: tab) {
                            Image(nsImage: logo)
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                                .foregroundStyle(accent)
                                .padding(4)
                                .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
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
                        Text(isThai ? "แตะเพื่อเชื่อมต่อ Claude.ai" : "Select to reconnect Claude.ai")
                            .font(.caption).foregroundStyle(AITheme.warning)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                    HStack(spacing: 18) {
                        AnimatedMiniMeter(
                            label: isThai ? "5 ชั่วโมง" : "5 hours",
                            reset: fiveHour.resetsAt,
                            percentValue: fhVal,
                            suffix: suffix,
                            fillFraction: store.percentStyle == .used ? fiveHour.clampedUsedPercent / 100.0 : fiveHour.remainingPercent / 100.0,
                            color: fhColor
                        )
                        AnimatedMiniMeter(
                            label: isThai ? "สัปดาห์" : "Weekly",
                            reset: weekly.resetsAt,
                            percentValue: wkVal,
                            suffix: suffix,
                            fillFraction: store.percentStyle == .used ? weekly.clampedUsedPercent / 100.0 : weekly.remainingPercent / 100.0,
                            color: wkColor
                        )
                    }
                    }
                }
            }
        }
        .buttonStyle(TactileGlassButtonStyle())
    }

    // MARK: - Claude Tab (with Claude Duet Credit Hero)

    private var claudeTabContent: some View {
        VStack(spacing: 10) {
            if !store.claude.dataSource.hasPrefix("Live ") {
                Button(isThai ? "เชื่อมต่อ Claude.ai เพื่อซิงก์โควตา" : "Connect Claude.ai to sync usage") { store.openDuetWebSync() }
                    .buttonStyle(.borderedProminent)
            }
            if store.claude.lastUpdated != nil {
            HStack(spacing: 10) {
                AnimatedArcGauge(
                    title: "5h Session",
                    window: store.claude.fiveHour,
                    baseAccent: AITheme.claudeAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
                AnimatedArcGauge(
                    title: "This Week",
                    window: store.claude.sevenDay,
                    baseAccent: AITheme.claudeAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
            }
            .staggeredCard(index: 0, trigger: store.selectedTab)

            }
            claudeDuetHeroCard
                .staggeredCard(index: 1, trigger: store.selectedTab)

            if !store.claude.breakdown.isEmpty {
                claudeBreakdownCard
                    .staggeredCard(index: 2, trigger: store.selectedTab)
            }

            InteractivePromptChartCard(
                title: "Claude 7-Day Prompts",
                todayCount: store.claude.todayPrompts,
                counts: store.claude.dailyCounts,
                accent: AITheme.claudeAccent
            )
            .staggeredCard(index: 3, trigger: store.selectedTab)
        }
    }

    private var claudeDuetHeroCard: some View {
        let duet = store.claude.duet
        let usedUSD = duet?.usedUSD ?? 0
        let limitUSD = duet?.limitUSD ?? 500
        let progress = duet?.usedPercent ?? 0

        return GlassCard(
            borderGradient: LinearGradient(
                colors: [Color.white.opacity(0.24), AITheme.duetStart.opacity(0.26), AITheme.duetEnd.opacity(0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            backgroundGradient: LinearGradient(
                colors: [
                    AITheme.duetStart.opacity(0.09),
                    AITheme.duetEnd.opacity(0.05),
                    AITheme.cardBg
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            ZStack {
                DuetHarmonicWaveArt(isAnimating: store.isPopoverOpen)
                    .frame(height: 82)
                    .opacity(0.22)
                    .clipped()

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
                                .background(Color.white.opacity(0.08), in: Circle())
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
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.14), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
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
                                .foregroundStyle(Color(red: 0.58, green: 0.77, blue: 1.0))
                        }

                        ShimmerProgressBar(
                            progress: progress / 100.0,
                            gradient: LinearGradient(
                                colors: [AITheme.duetStart, AITheme.duetEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            glowColor: AITheme.duetStart,
                            isAnimating: store.isPopoverOpen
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
        return GlassCard {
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
        case "chat": return AITheme.duetStart
        case "cowork": return AITheme.codexAccent
        default: return AITheme.textSecondary
        }
    }

    // MARK: - Codex & Dots Tab

    private var codexDotsTabContent: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                AnimatedArcGauge(
                    title: "5h Shared",
                    window: store.codex.fiveHour,
                    baseAccent: AITheme.codexAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
                AnimatedArcGauge(
                    title: "Weekly Shared",
                    window: store.codex.sevenDay,
                    baseAccent: AITheme.codexAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
            }
            .staggeredCard(index: 0, trigger: store.selectedTab)

            dotsHeroCard
                .staggeredCard(index: 1, trigger: store.selectedTab)

            GlassCard {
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
            .staggeredCard(index: 2, trigger: store.selectedTab)
        }
    }

    private var dotsHeroCard: some View {
        let dots = store.codex.dots
        let delegatedRemaining = min(
            store.codex.fiveHour.remainingPercent,
            store.codex.sevenDay.remainingPercent
        )

        return GlassCard(
            borderGradient: LinearGradient(
                colors: [Color.white.opacity(0.24), AITheme.dotsStart.opacity(0.26), AITheme.dotsEnd.opacity(0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            backgroundGradient: LinearGradient(
                colors: [
                    AITheme.dotsStart.opacity(0.09),
                    AITheme.dotsEnd.opacity(0.04),
                    AITheme.cardBg
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        ) {
            VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        OrbitingDotsEmblem(isAnimating: store.isPopoverOpen)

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
                            Text("\(Int(delegatedRemaining.rounded()))% capacity left")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textPrimary)
                        }

                        ShimmerProgressBar(
                            progress: delegatedRemaining / 100.0,
                            gradient: LinearGradient(
                                colors: [AITheme.dotsStart, AITheme.dotsEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            glowColor: AITheme.dotsStart,
                            isAnimating: store.isPopoverOpen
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
            HStack(spacing: 10) {
                AnimatedArcGauge(
                    title: "Gemini 5h",
                    window: store.gemini.geminiFiveHour,
                    baseAccent: AITheme.geminiAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
                AnimatedArcGauge(
                    title: "Gemini Weekly",
                    window: store.gemini.geminiWeekly,
                    baseAccent: AITheme.geminiAccent,
                    percentStyle: store.percentStyle,
                    isAnimating: store.isPopoverOpen
                )
            }
            .staggeredCard(index: 0, trigger: store.selectedTab)

            GlassCard(
                borderGradient: LinearGradient(
                    colors: [Color.white.opacity(0.24), AITheme.geminiAccent.opacity(0.26), AITheme.duetEnd.opacity(0.10)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                backgroundGradient: LinearGradient(
                    colors: [
                        AITheme.geminiAccent.opacity(0.09),
                        AITheme.duetEnd.opacity(0.04),
                        AITheme.cardBg
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            ) {
                VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Antigravity 3P (Claude & GPT)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AITheme.textPrimary)
                            Spacer()
                            let liveColor = store.gemini.hasLiveQuota ? AITheme.geminiAccent : AITheme.textSecondary
                            Text(store.gemini.hasLiveQuota ? "LIVE" : "LOCAL")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(liveColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(liveColor.opacity(0.15), in: Capsule())
                                .overlay(Capsule().strokeBorder(liveColor.opacity(0.32), lineWidth: 0.55))
                            GeminiPrismLineArt(isAnimating: store.isPopoverOpen)
                        }

                        HStack {
                            Text("5h: \(Int(store.gemini.thirdPartyFiveHour.remainingPercent.rounded()))% left")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textSecondary)
                            Text("•")
                                .foregroundStyle(AITheme.textSecondary)
                            Text("Weekly: \(Int(store.gemini.thirdPartyWeekly.remainingPercent.rounded()))% left")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(AITheme.textSecondary)
                            Spacer()
                        }

                        ShimmerProgressBar(
                            progress: thirdPartyRemaining / 100.0,
                            gradient: LinearGradient(
                                colors: [AITheme.geminiAccent, AITheme.duetEnd],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            glowColor: AITheme.geminiAccent,
                            isAnimating: store.isPopoverOpen
                        )

                        HStack(spacing: 8) {
                            statPill(label: "Today", value: "\(store.gemini.todayPrompts)")
                            statPill(label: "Total", value: "\(store.gemini.totalPrompts)")
                            statPill(label: "Chats", value: "\(store.gemini.totalConversations)")
                            Spacer()
                        }
                    }
            }
            .staggeredCard(index: 1, trigger: store.selectedTab)

            InteractivePromptChartCard(
                title: "Gemini CLI 7-Day Prompts",
                todayCount: store.gemini.todayPrompts,
                counts: store.gemini.dailyCounts,
                accent: AITheme.geminiAccent
            )
            .staggeredCard(index: 2, trigger: store.selectedTab)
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
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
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
        .background(Color.white.opacity(0.06), in: Capsule())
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
                    .glassCapsule()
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
                        .glassCapsule()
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
                        .glassCapsule()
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
                .glassCapsule()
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

private struct AnimatedMiniMeter: View {
    let label: String
    let reset: Date?
    let percentValue: Int
    let suffix: String
    let fillFraction: Double
    let color: Color

    @State private var animatedFraction: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(AITheme.textSecondary)
                Spacer()
                Text("\(percentValue)% \(suffix)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .contentTransition(.numericText())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(color)
                        .frame(width: max(0, geo.size.width * min(max(animatedFraction, 0), 1)))
                        .shadow(color: color.opacity(0.28), radius: 2.5)
                }
            }
            .frame(height: 5)
            if let reset {
                Label(reset.formatted(.dateTime.weekday(.abbreviated).hour().minute()), systemImage: "arrow.clockwise")
                    .font(.system(size: 10, weight: .medium)).foregroundStyle(AITheme.textSecondary)
            }
        }
        .onAppear {
            withAnimation(Motion.gaugeSpring) {
                animatedFraction = fillFraction
            }
        }
        .onChange(of: fillFraction) { _, newValue in
            withAnimation(Motion.gaugeSpring) {
                animatedFraction = newValue
            }
        }
    }
}
