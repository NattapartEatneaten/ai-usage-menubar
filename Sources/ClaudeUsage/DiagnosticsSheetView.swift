import AppKit
import SwiftUI

enum ProviderHealthStatus {
    case connected
    case degraded
    case offline

    var color: Color {
        switch self {
        case .connected: return AITheme.codexAccent
        case .degraded: return AITheme.warning
        case .offline: return AITheme.critical
        }
    }

    func label(isThai: Bool) -> String {
        switch self {
        case .connected: return L10n.statusConnected(isThai: isThai)
        case .degraded: return L10n.statusCacheOnly(isThai: isThai)
        case .offline: return L10n.statusNotConnected(isThai: isThai)
        }
    }
}

struct DiagnosticsSheetView: View {
    @ObservedObject var store: UsageStore
    let onDismiss: () -> Void

    private var isThai: Bool { store.resolvedIsThai }

    var body: some View {
        ZStack {
            GlassBackdrop(colors: [AITheme.duetStart, AITheme.geminiAccent, AITheme.claudeAccent])

            VStack(spacing: 12) {
                headerRow

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        claudeCard
                        codexCard
                        geminiCard
                    }
                    .padding(.bottom, 4)
                }

                footerRow
            }
            .padding(16)
        }
        .frame(width: 376, height: 520)
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            AppMark()

            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.diagnosticsTitle(isThai: isThai))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(AITheme.textPrimary)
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

    private var footerRow: some View {
        HStack {
            Button {
                Task { await store.refreshAll(force: true) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(L10n.recheckAll(isThai: isThai))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(AITheme.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .controlPill(tint: AITheme.codexAccent)
            }
            .buttonStyle(.plain)
            .disabled(store.isRefreshing)

            Spacer()

            if let toast = store.toastMessage {
                Text(toast)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AITheme.codexAccent)
                    .lineLimit(1)
            }
        }
    }

    // MARK: - Provider Diagnostic Cards

    private var claudeCard: some View {
        let fm = FileManager.default
        let hasHistory = fm.fileExists(atPath: NSHomeDirectory() + "/.claude/history.jsonl")
        let src = store.claude.dataSource
        let status: ProviderHealthStatus = {
            if store.claude.isFresh() { return .connected }
            if src.contains("Cache") || hasHistory { return .degraded }
            return .offline
        }()
        let detailText: String = {
            var bits = ["Source: \(src)"]
            bits.append(hasHistory ? "~/.claude/history.jsonl OK" : "history.jsonl missing")
            if let duet = store.claude.duet {
                bits.append(String(format: "Duet $%.0f left", duet.remainingUSD))
            }
            if let renewal = store.lastLoginRenewal {
                let when = renewal.date.formatted(date: .abbreviated, time: .shortened)
                bits.append(renewal.succeeded ? "Login renewed \(when)" : "Login renewal failed \(when)")
            }
            return bits.joined(separator: " • ")
        }()

        return providerDiagnosticCard(
            provider: .claude,
            title: "Claude & Duet",
            accent: AITheme.claudeAccent,
            status: status,
            statusSummary: detailText,
            hint: L10n.diagClaudeHint(isThai: isThai),
            loginCommand: L10n.claudeSignInCommand,
            webURL: URL(string: "https://claude.ai/settings/usage")
        )
    }

    private var codexCard: some View {
        let fm = FileManager.default
        let hasAuth = fm.fileExists(atPath: NSHomeDirectory() + "/.codex/auth.json")
        let hasIndex = fm.fileExists(atPath: NSHomeDirectory() + "/.codex/session_index.jsonl")
        let status: ProviderHealthStatus = {
            if store.codex.dataSource == "Live ChatGPT" { return .connected }
            if hasAuth || hasIndex { return .degraded }
            return .offline
        }()
        let detailText: String = {
            var bits: [String] = []
            bits.append(hasAuth ? "auth.json OK" : "~/.codex/auth.json missing")
            if !store.codex.email.isEmpty {
                bits.append(store.codex.email)
            }
            bits.append(hasIndex ? "\(store.codex.dots.totalSessions) sessions" : "no sessions")
            return bits.joined(separator: " • ")
        }()

        return providerDiagnosticCard(
            provider: .codex,
            title: "Codex & ChatGPT Dots",
            accent: AITheme.dotsStart,
            status: status,
            statusSummary: detailText,
            hint: L10n.diagCodexHint(isThai: isThai),
            loginCommand: "codex login",
            webURL: URL(string: "https://chatgpt.com/codex/settings/usage")
        )
    }

    private var geminiCard: some View {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        let agyPaths = [
            "\(home)/.local/bin/agy.real",
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy"
        ]
        let hasAgy = agyPaths.contains { fm.fileExists(atPath: $0) }
        let hasHistory = fm.fileExists(atPath: "\(home)/.gemini/antigravity-cli/history.jsonl")
        let status: ProviderHealthStatus = {
            if store.gemini.hasLiveQuota { return .connected }
            if hasAgy || hasHistory { return .degraded }
            return .offline
        }()
        let detailText: String = {
            var bits: [String] = []
            bits.append(hasAgy ? "agy CLI OK" : "agy CLI not found")
            bits.append(store.gemini.hasLiveQuota ? "Live quota OK" : "No live quota")
            bits.append(hasHistory ? "\(store.gemini.totalConversations) chats" : "no history")
            return bits.joined(separator: " • ")
        }()

        return providerDiagnosticCard(
            provider: .gemini,
            title: "Gemini & Antigravity",
            accent: AITheme.geminiAccent,
            status: status,
            statusSummary: detailText,
            hint: L10n.diagGeminiHint(isThai: isThai),
            loginCommand: "agy login",
            webURL: nil
        )
    }

    private func providerDiagnosticCard(
        provider: QuotaProviderKind,
        title: String,
        accent: Color,
        status: ProviderHealthStatus,
        statusSummary: String,
        hint: String,
        loginCommand: String,
        webURL: URL?
    ) -> some View {
        Panel {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if let brandImg = MenuBarBadgeRenderer.brandImage(for: provider.tab) {
                        Image(nsImage: brandImg)
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 14, height: 14)
                            .foregroundStyle(accent)
                    }

                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AITheme.textPrimary)

                    Spacer()

                    HStack(spacing: 5) {
                        Circle()
                            .fill(status.color)
                            .frame(width: 6, height: 6)
                        Text(status.label(isThai: isThai))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(status.color)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(status.color.opacity(0.14), in: Capsule())
                }

                Text(statusSummary)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(AITheme.textPrimary.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)

                Text(hint)
                    .font(.system(size: 10))
                    .foregroundStyle(AITheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button {
                        store.copyCommandToClipboard(loginCommand)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "terminal")
                                .font(.system(size: 9.5, weight: .semibold))
                            Text("\(L10n.copyLoginCommand(isThai: isThai)): \(loginCommand)")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundStyle(AITheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .controlPill(tint: accent)
                    }
                    .buttonStyle(.plain)

                    if let webURL {
                        Button {
                            NSWorkspace.shared.open(webURL)
                        } label: {
                            Text(L10n.openWeb(isThai: isThai))
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .controlPill()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
