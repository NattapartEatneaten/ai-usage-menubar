import AppKit
import SwiftUI

struct SettingsSheetView: View {
    @ObservedObject var store: UsageStore
    let onOpenDiagnostics: () -> Void
    let onDismiss: () -> Void

    private let warnOptions = [60, 70, 75, 80, 85, 90]
    private let critOptions = [85, 90, 95, 98]
    private let refreshOptions: [(seconds: Int, label: String)] = [
        (60, "1m"),
        (180, "3m"),
        (300, "5m"),
        (600, "10m")
    ]

    private var isThai: Bool { store.resolvedIsThai }

    var body: some View {
        ZStack {
            GlassBackdrop(colors: [AITheme.duetStart, AITheme.geminiAccent, AITheme.claudeAccent])

            VStack(spacing: 12) {
                headerRow

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        generalSection
                        providersSection
                        alertsSection
                        updatesSection
                    }
                    .padding(.bottom, 4)
                }
            }
            .padding(16)
        }
        .frame(width: 376, height: 530)
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(spacing: 8) {
            AppMark()

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(L10n.settingsTitle(isThai: isThai))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(AITheme.textPrimary)
                    Text("v\(UpdateChecker.currentVersion)")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(AITheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.08), in: Capsule())
                }
            }

            Spacer()

            Button(L10n.done(isThai: isThai)) {
                onDismiss()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(AITheme.textPrimary)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .controlPill(tint: AITheme.geminiAccent)
        }
    }

    // MARK: - General & Language

    private var generalSection: some View {
        Panel {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle(L10n.sectionGeneral(isThai: isThai), icon: "globe")

                HStack {
                    Text(L10n.languageLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                    Spacer()
                    Picker("", selection: $store.appLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 174)
                }

                Divider().overlay(AITheme.hairline)

                HStack {
                    Text(L10n.refreshIntervalLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                    Spacer()
                    Picker("", selection: $store.refreshIntervalSeconds) {
                        ForEach(refreshOptions, id: \.seconds) { item in
                            Text(item.label).tag(item.seconds)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 174)
                }

                Divider().overlay(AITheme.hairline)

                HStack {
                    Text(L10n.menuBarStyleLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                    Spacer()
                    Picker("", selection: $store.menuBarStyle) {
                        ForEach(MenuBarStyle.allCases) { style in
                            Text(style.shortTitle).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 190)
                }

                Divider().overlay(AITheme.hairline)

                HStack {
                    Text(L10n.menuBarLimitLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                    Spacer()
                    Picker(L10n.menuBarLimitLabel(isThai: isThai), selection: $store.menuBarLimit) {
                        ForEach(MenuBarLimit.allCases) { limit in
                            Text(L10n.menuBarLimitName(limit, isThai: isThai)).tag(limit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 190)
                }

                Divider().overlay(AITheme.hairline)

                Toggle(isOn: $store.globalHotKeyEnabled) {
                    Text(L10n.globalHotKeyLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                Divider().overlay(AITheme.hairline)

                Toggle(isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { newValue in
                        if newValue != store.launchAtLogin {
                            store.toggleLaunchAtLogin()
                        }
                    }
                )) {
                    Text(L10n.launchAtLoginLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
        }
    }

    // MARK: - Visible Providers

    private var providersSection: some View {
        Panel {
            VStack(alignment: .leading, spacing: 9) {
                sectionTitle(L10n.sectionProviders(isThai: isThai), icon: "square.stack.3d.up")

                providerToggleRow(provider: .claude, title: "Claude & Duet", accent: AITheme.claudeAccent)
                providerToggleRow(provider: .codex, title: "Codex & ChatGPT Dots", accent: AITheme.dotsStart)
                providerToggleRow(provider: .gemini, title: "Gemini & Antigravity", accent: AITheme.geminiAccent)

                Text(L10n.providersMinimumHint(isThai: isThai))
                    .font(.system(size: 9.5))
                    .foregroundStyle(AITheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider().overlay(AITheme.hairline)

                Button {
                    onOpenDiagnostics()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "stethoscope")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(L10n.diagnosticsLinkLabel(isThai: isThai))
                            .font(.system(size: 11, weight: .semibold))
                        Spacer()
                    }
                    .foregroundStyle(AITheme.geminiAccent)
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func providerToggleRow(provider: QuotaProviderKind, title: String, accent: Color) -> some View {
        let isEnabled = store.enabledProviders.contains(provider)
        let isLastActive = isEnabled && store.enabledProviders.count <= 1

        return HStack(spacing: 8) {
            if let brandImg = MenuBarBadgeRenderer.brandImage(for: provider.tab) {
                Image(nsImage: brandImg)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 13, height: 13)
                    .foregroundStyle(accent)
            }

            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(isEnabled ? AITheme.textPrimary : AITheme.textSecondary)

            Spacer()

            Toggle("", isOn: Binding(
                get: { store.enabledProviders.contains(provider) },
                set: { store.setProvider(provider, enabled: $0) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(isLastActive)
        }
    }

    // MARK: - Alert Thresholds

    private var alertsSection: some View {
        Panel {
            VStack(alignment: .leading, spacing: 9) {
                sectionTitle(L10n.sectionAlerts(isThai: isThai), icon: "bell.badge")

                Toggle(isOn: $store.alertsEnabled) {
                    Text(L10n.enableAlertsLabel(isThai: isThai))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(AITheme.textPrimary)
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                if store.alertsEnabled {
                    Divider().overlay(AITheme.hairline)

                    HStack {
                        Text(L10n.warnThresholdLabel(isThai: isThai))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { store.warnThreshold },
                            set: { store.updateWarnThreshold($0) }
                        )) {
                            ForEach(warnOptions, id: \.self) { val in
                                Text("\(val)%").tag(val)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 82)
                    }

                    HStack {
                        Text(L10n.critThresholdLabel(isThai: isThai))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { store.critThreshold },
                            set: { store.updateCritThreshold($0) }
                        )) {
                            ForEach(critOptions, id: \.self) { val in
                                Text("\(val)%").tag(val)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 82)
                    }

                    Toggle(isOn: $store.notifyOnReset) {
                        Text(L10n.notifyResetLabel(isThai: isThai))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(AITheme.textSecondary)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: - Updates & About

    private var updatesSection: some View {
        Panel {
            VStack(alignment: .leading, spacing: 9) {
                sectionTitle(L10n.sectionUpdates(isThai: isThai), icon: "arrow.down.circle")

                HStack(spacing: 8) {
                    updateStatusView
                    Spacer()

                    Button {
                        Task { await store.checkForUpdates(silent: false) }
                    } label: {
                        HStack(spacing: 5) {
                            if case .checking = store.updateState {
                                ProgressView()
                                    .controlSize(.small)
                                    .scaleEffect(0.72)
                            }
                            Text(L10n.checkUpdatesButton(isThai: isThai))
                                .font(.system(size: 10.5, weight: .semibold))
                        }
                        .foregroundStyle(AITheme.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .controlPill()
                    }
                    .buttonStyle(.plain)
                    .disabled({
                        if case .checking = store.updateState { return true }
                        return false
                    }())
                }

                if case .updateAvailable(let info) = store.updateState {
                    Button {
                        NSWorkspace.shared.open(info.dmgURL ?? info.releaseURL)
                    } label: {
                        HStack {
                            Text(L10n.updateDownloadButton(version: info.latestVersion, isThai: isThai))
                                .font(.system(size: 11, weight: .semibold))
                            Spacer()
                            Image(systemName: "arrow.down.doc")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(AITheme.codexAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(AITheme.codexAccent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(AITheme.codexAccent.opacity(0.35), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Divider().overlay(AITheme.hairline)

                Text(L10n.shortcutLegend(isThai: isThai))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(AITheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch store.updateState {
        case .idle:
            Text("AI Usage v\(UpdateChecker.currentVersion)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AITheme.textSecondary)
        case .checking:
            Text(L10n.checkingUpdates(isThai: isThai))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AITheme.textSecondary)
        case .upToDate(let current):
            HStack(spacing: 5) {
                Circle().fill(AITheme.codexAccent).frame(width: 6, height: 6)
                Text(L10n.upToDateStatus(version: current, isThai: isThai))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(AITheme.codexAccent)
            }
        case .updateAvailable(let info):
            HStack(spacing: 5) {
                Circle().fill(AITheme.warning).frame(width: 6, height: 6)
                Text(L10n.updateAvailableStatus(version: info.latestVersion, isThai: isThai))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AITheme.warning)
            }
        case .failed(let msg):
            Text(msg)
                .font(.system(size: 10))
                .foregroundStyle(AITheme.critical)
                .lineLimit(2)
        }
    }

    private func sectionTitle(_ text: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(AITheme.geminiAccent)
            Text(text)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(AITheme.textPrimary)
        }
    }
}
