import Foundation
import WebKit

enum DateParsing {
    private static let lock = NSLock()

    static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseISO(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return isoWithFractional.date(from: raw) ?? isoStandard.date(from: raw)
    }

    static func buildSevenDayCounts(from timestamps: [Date], now: Date = Date()) -> [DailyPromptCount] {
        let cal = Calendar.current
        let dayFmt = DateFormatter()
        dayFmt.dateFormat = "yyyy-MM-dd"
        let shortFmt = DateFormatter()
        shortFmt.dateFormat = "EEE"

        var bucket: [String: Int] = [:]
        for ts in timestamps {
            let key = dayFmt.string(from: ts)
            bucket[key, default: 0] += 1
        }

        return (0..<7).reversed().compactMap { offset in
            guard let day = cal.date(byAdding: .day, value: -offset, to: now) else { return nil }
            let key = dayFmt.string(from: day)
            return DailyPromptCount(
                id: key,
                label: shortFmt.string(from: day),
                count: bucket[key] ?? 0
            )
        }
    }
}

enum ProcessRunner {
    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }

    static func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]? = nil,
        currentDirectoryURL: URL? = nil,
        timeoutSeconds: Double = 8.0
    ) -> (status: Int32, data: Data)? {
        let proc = Process()
        proc.executableURL = executableURL
        proc.arguments = arguments
        if let environment {
            proc.environment = environment
        }
        if let currentDirectoryURL {
            proc.currentDirectoryURL = currentDirectoryURL
        }
        proc.standardInput = FileHandle.nullDevice

        let outPipe = Pipe()
        proc.standardOutput = outPipe
        // stderr is never used; an unread pipe would block chatty children once its buffer fills.
        proc.standardError = FileHandle.nullDevice

        do {
            try proc.run()
        } catch {
            return nil
        }

        let box = DataBox()
        let ioGroup = DispatchGroup()
        ioGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            box.data = outPipe.fileHandleForReading.readDataToEndOfFile()
            ioGroup.leave()
        }

        let waitSem = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            proc.waitUntilExit()
            waitSem.signal()
        }

        if waitSem.wait(timeout: .now() + timeoutSeconds) == .timedOut {
            proc.terminate()
            _ = waitSem.wait(timeout: .now() + 1.0)
            _ = ioGroup.wait(timeout: .now() + 0.5)
            return nil
        }

        _ = ioGroup.wait(timeout: .now() + 1.0)
        return (proc.terminationStatus, box.data)
    }
}

enum ClaudeService {
    static func fetchState(
        cachedDuet: ClaudeDuetCredit?,
        cachedLive: ClaudeLiveSnapshot?,
        allowOAuth: Bool,
        isUserInitiated: Bool = false
    ) async -> ClaudeUsageState {
        let localPrep = await Task.detached(priority: .utility) { () -> (today: Int, daily: [DailyPromptCount], login: ClaudeLogin?, cliVer: String) in
            let (today, daily) = readLocalHistory()
            let login = allowOAuth ? readKeychainLogin(isUserInitiated: isUserInitiated) : nil
            let cliVer = (login != nil && login?.problem() == nil) ? (detectClaudeCLIVersion() ?? "2.1.0") : "2.1.0"
            return (today, daily, login, cliVer)
        }.value

        var state = ClaudeUsageState(
            duet: cachedDuet,
            todayPrompts: localPrep.today,
            dailyCounts: localPrep.daily
        )

        if let problem = localPrep.login?.problem() {
            state.loginProblem = problem
        } else if let login = localPrep.login {
            if let live = await fetchOAuthUsage(token: login.accessToken, cliVersion: localPrep.cliVer) {
                state.fiveHour = live.fiveHour
                state.sevenDay = live.sevenDay
                state.breakdown = live.breakdown
                state.duet = live.duet ?? cachedDuet
                state.dataSource = "Live OAuth"
                state.lastUpdated = Date()
                state.error = nil

                // If OAuth didn't carry Duet promo credit, try silent WebView cookie fetch if logged into claude.ai
                if live.duet == nil, let webDuet = await fetchWebUsage()?.duet {
                    state.duet = webDuet
                }
                return state
            }
        }

        if let web = await fetchWebUsage() {
            state.duet = web.duet ?? cachedDuet
            if let live = web.usage {
                state.fiveHour = live.fiveHour
                state.sevenDay = live.sevenDay
                state.breakdown = live.breakdown
                state.dataSource = "Live Claude.ai"
                state.lastUpdated = Date()
                state.loginProblem = nil
                return state
            }
        }

        // Preserve fresh live OAuth snapshot (within 30m) when throttled or HTTP 429 rate-limited
        let desktop = readDesktopHistoryFallback()
        if let cachedLive, cachedLive.lastUpdated >= (desktop?.date ?? .distantPast),
           (cachedLive.fiveHour.resetsAt ?? .distantFuture) > Date(), Date().timeIntervalSince(cachedLive.lastUpdated) < 1800 {
            state.fiveHour = cachedLive.fiveHour
            state.sevenDay = cachedLive.sevenDay
            state.breakdown = cachedLive.breakdown
            state.dataSource = "Cached"
            state.lastUpdated = cachedLive.lastUpdated
            state.error = nil
            return state
        }

        // Fallback to local Claude Desktop plan-usage-history.json
        if let localSample = desktop, Date().timeIntervalSince(localSample.date) < 1800 {
            state.fiveHour = localSample.fiveHour
            state.sevenDay = localSample.sevenDay
            state.dataSource = "Claude Desktop Cache"
            state.lastUpdated = localSample.date
            state.error = nil
        } else if state.dataSource == "Loading..." {
            state.dataSource = "Offline"
            state.error = "Unable to load live Claude usage"
        }

        return state
    }

    /// Set after macOS refuses the read, so background refreshes do not keep raising a password dialog.
    nonisolated(unsafe) private static var keychainReadRefused = false

    /// Reads through /usr/bin/security, the tool Claude Code stores the item with, so it is already
    /// trusted. Calling SecItemCopyMatching from this app instead asks for the login password after
    /// every app update (ad-hoc signatures change per build) and after Claude Code renews its token.
    private static func readKeychainLogin(isUserInitiated: Bool) -> ClaudeLogin? {
        guard isUserInitiated || !keychainReadRefused else { return nil }
        let result = ProcessRunner.run(
            executableURL: URL(fileURLWithPath: "/usr/bin/security"),
            arguments: ["find-generic-password", "-s", "Claude Code-credentials", "-w"],
            timeoutSeconds: isUserInitiated ? 60.0 : 5.0
        )
        let itemNotFoundStatus: Int32 = 44
        keychainReadRefused = result?.status != 0 && result?.status != itemNotFoundStatus
        if result?.status == itemNotFoundStatus { return ClaudeLogin(accessToken: "") }
        guard let result, result.status == 0 else { return nil }
        return parseLogin(result.data)
    }

    static func parseLogin(_ data: Data) -> ClaudeLogin? {
        guard let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let fields = (dict["claudeAiOauth"] as? [String: Any]) ?? dict
        // Claude Code keeps the entry with an empty token after a sign-in ends.
        guard let token = fields["accessToken"] as? String else { return nil }
        func date(_ key: String) -> Date? {
            (fields[key] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        }
        return ClaudeLogin(
            accessToken: token,
            expiresAt: date("expiresAt"),
            renewableUntil: date("refreshTokenExpiresAt")
        )
    }

    /// Oldest Claude Code release checked to answer `-p "/usage"` itself. An older one might send
    /// the text to the model instead, which would spend the user's quota.
    private static let firstVersionWithLocalUsageCommand = "2.1.353"

    static func canRenewLogin(cliVersion: String) -> Bool {
        !UpdateChecker.isNewer(firstVersionWithLocalUsageCommand, than: cliVersion)
    }

    /// Asks Claude Code to show its own usage, which makes it renew its expired login without calling
    /// a model. This app never uses the refresh token itself: rotating it could sign Claude Code out.
    /// Returns what is still wrong with the login, or nil once it works again.
    static func renewLogin() async -> ClaudeLoginProblem? {
        await Task.detached(priority: .utility) {
            guard let path = claudeCLIPath(),
                  let version = detectClaudeCLIVersion(), canRenewLogin(cliVersion: version) else { return .expired }
            let home = NSHomeDirectory()
            _ = ProcessRunner.run(
                executableURL: URL(fileURLWithPath: path),
                arguments: ["-p", "/usage", "--output-format", "json", "--no-session-persistence",
                            "--strict-mcp-config", "--setting-sources", ""],
                environment: [
                    "HOME": home,
                    "USER": NSUserName(),
                    "PATH": "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
                ],
                currentDirectoryURL: FileManager.default.temporaryDirectory,
                timeoutSeconds: 90.0
            )
            // The command also exits normally when signed out, so only the saved login tells.
            guard let login = readKeychainLogin(isUserInitiated: false) else { return .expired }
            return login.problem()
        }.value
    }

    private static func claudeCLIPath() -> String? {
        let home = NSHomeDirectory()
        let candidates = [
            "\(home)/.local/bin/claude",
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude"
        ]
        return candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) })
    }

    private static func detectClaudeCLIVersion() -> String? {
        guard let path = claudeCLIPath(),
              let res = ProcessRunner.run(
                executableURL: URL(fileURLWithPath: path),
                arguments: ["--version"],
                timeoutSeconds: 5.0
              ), res.status == 0 else {
            return nil
        }
        let out = String(data: res.data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return out.split(separator: " ").first.map(String.init)
    }

    struct OAuthFetchResult {
        var fiveHour: UsageWindow
        var sevenDay: UsageWindow
        var breakdown: [BreakdownRow]
        var duet: ClaudeDuetCredit?
    }

    private static func fetchOAuthUsage(token: String, cliVersion: String) async -> OAuthFetchResult? {
        guard let url = URL(string: "https://api.anthropic.com/api/oauth/usage?cedar_ember=1") else {
            return nil
        }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.setValue("claude-code/\(cliVersion)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        return parseUsage(json)
    }

    /// Returns nil when the window is absent or malformed. An explicit `null` window or
    /// utilization means nothing has been used yet; values above 100 are kept (display clamps them).
    private static func usedPercent(in json: [String: Any], window key: String) -> Double? {
        if json[key] is NSNull { return 0 }
        guard let dict = json[key] as? [String: Any] else { return nil }
        if let value = (dict["utilization_precise"] as? Double) ?? (dict["utilization"] as? Double) {
            return value.isFinite && value >= 0 ? value : nil
        }
        return dict["utilization"] is NSNull ? 0 : nil
    }

    static func parseUsage(_ json: [String: Any]) -> OAuthFetchResult? {
        let fiveDict = json["five_hour"] as? [String: Any]
        let sevenDict = json["seven_day"] as? [String: Any]

        guard let fivePct = usedPercent(in: json, window: "five_hour"),
              let sevenPct = usedPercent(in: json, window: "seven_day") else { return nil }

        let fiveHour = UsageWindow(
            usedPercent: fivePct,
            resetsAt: DateParsing.parseISO(fiveDict?["resets_at"] as? String),
            windowSeconds: 5 * 3600
        )
        let sevenDay = UsageWindow(
            usedPercent: sevenPct,
            resetsAt: DateParsing.parseISO(sevenDict?["resets_at"] as? String),
            windowSeconds: 7 * 86400
        )

        var breakdown: [BreakdownRow] = []
        if let bd = json["seven_day_breakdown"] as? [String: Any],
           let rows = bd["rows"] as? [[String: Any]] {
            breakdown = rows.compactMap { row in
                guard let key = row["key"] as? String,
                      let name = row["display_name"] as? String else { return nil }
                let pct = (row["percent"] as? Double) ?? Double(row["percent"] as? Int ?? 0)
                let pctLimit = (row["percent_of_limit"] as? Double) ?? Double(row["percent_of_limit"] as? Int ?? 0)
                return BreakdownRow(key: key, displayName: name, percent: pct, percentOfLimit: pctLimit)
            }
        }

        let duet = extractDuetFromJSON(json, source: "Live API")
        return OAuthFetchResult(fiveHour: fiveHour, sevenDay: sevenDay, breakdown: breakdown, duet: duet)
    }

    static func extractDuetFromJSON(_ json: [String: Any], source: String) -> ClaudeDuetCredit? {
        // Check known promo/duet keys returned by Claude internal endpoints
        let candidateKeys = ["duet", "promo_credits", "omelette_promotional"]
        for key in candidateKeys {
            if let dict = json[key] as? [String: Any] {
                if let parsed = parseCreditDict(dict, source: source) {
                    return parsed
                }
            }
        }

        if let cedar = json["cedar_ember"] as? [String: Any],
           let grants = cedar["grants"] as? [[String: Any]], !grants.isEmpty {
            for grant in grants {
                if let parsed = parseCreditDict(grant, source: source) {
                    return parsed
                }
            }
        }

        // `extra_usage` is paid monthly overage, not the Duet promo, so it is deliberately ignored here.
        return nil
    }

    private static func parseCreditDict(_ dict: [String: Any], source: String) -> ClaudeDuetCredit? {
        let used = (dict["used_usd"] as? Double)
            ?? (dict["used_credits"] as? Double)
            ?? ((dict["used_cents"] as? Double).map { $0 / 100.0 })
            ?? ((dict["used_minor"] as? Double).map { $0 / 100.0 })
        let limit = (dict["limit_usd"] as? Double)
            ?? (dict["monthly_limit"] as? Double)
            ?? (dict["weekly_limit"] as? Double)
            ?? ((dict["limit_cents"] as? Double).map { $0 / 100.0 })
            ?? ((dict["limit_minor"] as? Double).map { $0 / 100.0 })

        guard let used, let limit, limit > 0 else { return nil }
        let resetRaw = dict["resets_at"] as? String
        let resetText: String
        if let resetDate = DateParsing.parseISO(resetRaw) {
            let fmt = DateFormatter()
            fmt.dateFormat = "EEE h:mm a"
            resetText = "Resets \(fmt.string(from: resetDate))"
        } else {
            resetText = "Resets Thu 8:00 AM"
        }
        return ClaudeDuetCredit(
            usedUSD: used,
            limitUSD: limit,
            resetsAtText: resetText,
            expiresText: "Jan 8, 2027",
            source: source,
            lastSynced: Date()
        )
    }

    @MainActor
    private static func getClaudeWebCookies() async -> [HTTPCookie] {
        await withCheckedContinuation { continuation in
            WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
                let filtered = cookies.filter { ["claude.ai", ".claude.ai"].contains($0.domain) }
                continuation.resume(returning: filtered)
            }
        }
    }

    private static func fetchWebUsage() async -> (usage: OAuthFetchResult?, duet: ClaudeDuetCredit?)? {
        let cookies = await getClaudeWebCookies()
        guard !cookies.isEmpty else { return nil }

        let config = URLSessionConfiguration.ephemeral
        let storage = HTTPCookieStorage()
        cookies.forEach { storage.setCookie($0) }
        config.httpCookieStorage = storage
        let session = URLSession(configuration: config)
        defer { session.finishTasksAndInvalidate() }

        guard let orgsURL = URL(string: "https://claude.ai/api/organizations") else { return nil }
        var orgReq = URLRequest(url: orgsURL, timeoutInterval: 10)
        orgReq.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")

        guard let (orgData, orgResp) = try? await session.data(for: orgReq),
              let httpOrg = orgResp as? HTTPURLResponse,
              (200..<300).contains(httpOrg.statusCode),
              let orgs = try? JSONSerialization.jsonObject(with: orgData) as? [[String: Any]],
              let orgId = (orgs.count == 1 ? orgs.first?["uuid"] as? String :
                cookies.first(where: { $0.name == "lastActiveOrg" })?.value),
              UUID(uuidString: orgId) != nil,
              orgs.contains(where: { $0["uuid"] as? String == orgId }) else {
            return nil
        }

        guard let usageURL = URL(string: "https://claude.ai/api/organizations/\(orgId)/usage?cedar_ember=1") else {
            return nil
        }
        var usageReq = URLRequest(url: usageURL, timeoutInterval: 10)
        usageReq.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        guard let (usageData, usageResp) = try? await session.data(for: usageReq),
              let httpUsage = usageResp as? HTTPURLResponse,
              (200..<300).contains(httpUsage.statusCode),
              let json = try? JSONSerialization.jsonObject(with: usageData) as? [String: Any] else {
            return nil
        }

        return (parseUsage(json), extractDuetFromJSON(json, source: "Claude.ai Sync"))
    }

    private static func readDesktopHistoryFallback() -> (fiveHour: UsageWindow, sevenDay: UsageWindow, date: Date)? {
        let path = NSHomeDirectory() + "/Library/Application Support/Claude/plan-usage-history.json"
        guard let data = FileManager.default.contents(atPath: path),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let samples = root["samples"] as? [[String: Any]],
              let last = samples.last,
              let u = last["u"] as? [String: Any] else {
            return nil
        }
        guard let fh = u["fh"] as? Double, let sd = u["sd"] as? Double,
              let tMs = last["t"] as? Double, tMs > 0 else { return nil }
        let date = Date(timeIntervalSince1970: tMs / 1000)
        return (
            UsageWindow(usedPercent: fh, resetsAt: nil, windowSeconds: 5 * 3600),
            UsageWindow(usedPercent: sd, resetsAt: nil, windowSeconds: 7 * 86400),
            date
        )
    }

    private static func readLocalHistory() -> (today: Int, daily: [DailyPromptCount]) {
        let path = NSHomeDirectory() + "/.claude/history.jsonl"
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            return (0, DateParsing.buildSevenDayCounts(from: []))
        }
        let cal = Calendar.current
        let now = Date()
        var timestamps: [Date] = []
        var todayCount = 0

        for line in content.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tsMs = (obj["timestamp"] as? Double) ?? (obj["timestamp"] as? Int).map(Double.init) else {
                continue
            }
            let d = Date(timeIntervalSince1970: tsMs / 1000.0)
            timestamps.append(d)
            if cal.isDate(d, inSameDayAs: now) {
                todayCount += 1
            }
        }
        return (todayCount, DateParsing.buildSevenDayCounts(from: timestamps, now: now))
    }
}

enum CodexDotsService {
    static func fetchState() async -> CodexUsageState {
        let (todaySessions, totalSessions) = readLocalSessions()
        var state = CodexUsageState()
        state.dots.todaySessions = todaySessions
        state.dots.totalSessions = totalSessions

        let authPath = NSHomeDirectory() + "/.codex/auth.json"
        guard let authData = FileManager.default.contents(atPath: authPath),
              let authJSON = try? JSONSerialization.jsonObject(with: authData) as? [String: Any] else {
            state.dataSource = "Not signed in"
            state.error = "Sign in to Codex (~/.codex/auth.json missing)"
            return state
        }

        let tokens = authJSON["tokens"] as? [String: Any]
        let accessToken = (tokens?["access_token"] as? String) ?? (authJSON["access_token"] as? String)
        let accountId = (tokens?["account_id"] as? String) ?? (authJSON["account_id"] as? String)

        guard let accessToken, !accessToken.isEmpty else {
            state.dataSource = "No token"
            state.error = "Missing Codex access token"
            return state
        }

        guard let url = URL(string: "https://chatgpt.com/backend-api/wham/usage") else {
            return state
        }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        if let accountId, !accountId.isEmpty {
            req.setValue(accountId, forHTTPHeaderField: "ChatGPT-Account-Id")
        }
        req.setValue("AIUsage/2.0", forHTTPHeaderField: "User-Agent")

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200..<300).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            state.dataSource = CodexUsageState.fetchFailedSource
            state.error = "Failed to fetch ChatGPT WHAM usage"
            return state
        }

        state.email = (json["email"] as? String) ?? ""
        state.planType = ((json["plan_type"] as? String) ?? "").capitalized

        if let rateLimit = json["rate_limit"] as? [String: Any] {
            if let primary = rateLimit["primary_window"] as? [String: Any] {
                let used = (primary["used_percent"] as? Double) ?? Double(primary["used_percent"] as? Int ?? 0)
                let winSec = (primary["limit_window_seconds"] as? Double) ?? Double(primary["limit_window_seconds"] as? Int ?? 18000)
                let resetAtEpoch = (primary["reset_at"] as? Double) ?? Double(primary["reset_at"] as? Int ?? 0)
                state.fiveHour = UsageWindow(
                    usedPercent: used,
                    resetsAt: resetAtEpoch > 0 ? Date(timeIntervalSince1970: resetAtEpoch) : nil,
                    windowSeconds: winSec
                )
            }
            if let secondary = rateLimit["secondary_window"] as? [String: Any] {
                let used = (secondary["used_percent"] as? Double) ?? Double(secondary["used_percent"] as? Int ?? 0)
                let winSec = (secondary["limit_window_seconds"] as? Double) ?? Double(secondary["limit_window_seconds"] as? Int ?? 604800)
                let resetAtEpoch = (secondary["reset_at"] as? Double) ?? Double(secondary["reset_at"] as? Int ?? 0)
                state.sevenDay = UsageWindow(
                    usedPercent: used,
                    resetsAt: resetAtEpoch > 0 ? Date(timeIntervalSince1970: resetAtEpoch) : nil,
                    windowSeconds: winSec
                )
            }
        }

        let modelUsage = json["model_usage"] as? [String: Any]
        let astra = modelUsage?["gpt-6-astra"] as? [String: Any]
        let astraReady = (astra?["available"] as? Bool) ?? false

        let credits = json["credits"] as? [String: Any]
        let balance = (credits?["balance"] as? String) ?? "0"

        let resetCredits = json["rate_limit_reset_credits"] as? [String: Any]
        let banked = (resetCredits?["available_count"] as? Int) ?? 0

        let rateReachedType = json["rate_limit_reached_type"] as? String
        let directCovered = (rateReachedType == nil)

        state.dots = DotsStatusState(
            directWorkCovered: directCovered,
            statusBadge: directCovered ? "Covered • No 5h/7d cap" : "Rate Limit Reached",
            astraAvailable: astraReady,
            creditsBalance: balance,
            bankedResets: banked,
            todaySessions: todaySessions,
            totalSessions: totalSessions,
            delegatedNote: "Direct Dot work is free • Delegated tasks share 5h & 7d pool"
        )
        state.dataSource = "Live ChatGPT"
        state.lastUpdated = Date()
        state.error = nil
        return state
    }

    private static func readLocalSessions() -> (today: Int, total: Int) {
        let path = NSHomeDirectory() + "/.codex/session_index.jsonl"
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            return (0, 0)
        }
        let cal = Calendar.current
        let now = Date()
        var total = 0
        var today = 0

        for line in content.split(separator: "\n") {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                continue
            }
            total += 1
            if let updatedStr = obj["updated_at"] as? String,
               let date = DateParsing.parseISO(updatedStr),
               cal.isDate(date, inSameDayAs: now) {
                today += 1
            }
        }
        return (today, total)
    }
}

enum GeminiService {
    static func fetchState() async -> GeminiUsageState {
        let local = await Task.detached { readLocalStats() }.value
        var state = local
        if let quota = await Task.detached(priority: .utility, operation: { fetchLiveAgyUsage() }).value {
            state.geminiFiveHour = quota.geminiFiveHour
            state.geminiWeekly = quota.geminiWeekly
            state.thirdPartyFiveHour = quota.thirdPartyFiveHour
            state.thirdPartyWeekly = quota.thirdPartyWeekly
            state.hasLiveQuota = true
            state.dataSource = "Live Antigravity"
            state.lastUpdated = Date()
        }
        return state
    }

    private struct AgyQuotaResult {
        var geminiFiveHour: UsageWindow
        var geminiWeekly: UsageWindow
        var thirdPartyFiveHour: UsageWindow
        var thirdPartyWeekly: UsageWindow
    }

    private static func fetchLiveAgyUsage() -> AgyQuotaResult? {
        let home = NSHomeDirectory()
        let candidates = [
            "\(home)/.local/bin/agy.real",
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy"
        ]
        guard let exe = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return nil
        }

        var env = ProcessInfo.processInfo.environment
        env["HOME"] = home
        env["PATH"] = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        env.removeValue(forKey: "SSL_CERT_FILE")

        guard let res = ProcessRunner.run(
            executableURL: URL(fileURLWithPath: exe),
            arguments: ["usage", "--json"],
            environment: env,
            timeoutSeconds: 12.0
        ), res.status == 0,
              let raw = String(data: res.data, encoding: .utf8),
              let braceIdx = raw.firstIndex(of: "{"),
              let jsonData = String(raw[braceIdx...]).data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let command = root["command"] as? [String: Any],
              let cmdData = command["data"] as? [String: Any],
              let groups = cmdData["groups"] as? [[String: Any]] else {
            return nil
        }

        var g5h = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
        var g7d = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)
        var tp5h = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 5 * 3600)
        var tp7d = UsageWindow(usedPercent: 0, resetsAt: nil, windowSeconds: 7 * 86400)

        for group in groups {
            guard let buckets = group["buckets"] as? [[String: Any]] else { continue }
            for bucket in buckets {
                guard let id = bucket["id"] as? String else { continue }
                let remFrac = (bucket["remaining_fraction"] as? Double)
                    ?? Double(bucket["remaining_fraction"] as? Int ?? 1)
                let usedPct = min(max((1.0 - remFrac) * 100.0, 0), 100)
                let resetDate = DateParsing.parseISO(bucket["reset_time"] as? String)

                switch id {
                case "gemini-5h":
                    g5h = UsageWindow(usedPercent: usedPct, resetsAt: resetDate, windowSeconds: 5 * 3600)
                case "gemini-weekly":
                    g7d = UsageWindow(usedPercent: usedPct, resetsAt: resetDate, windowSeconds: 7 * 86400)
                case "3p-5h":
                    tp5h = UsageWindow(usedPercent: usedPct, resetsAt: resetDate, windowSeconds: 5 * 3600)
                case "3p-weekly":
                    tp7d = UsageWindow(usedPercent: usedPct, resetsAt: resetDate, windowSeconds: 7 * 86400)
                default:
                    break
                }
            }
        }

        return AgyQuotaResult(
            geminiFiveHour: g5h,
            geminiWeekly: g7d,
            thirdPartyFiveHour: tp5h,
            thirdPartyWeekly: tp7d
        )
    }

    private static func readLocalStats() -> GeminiUsageState {
        let home = NSHomeDirectory()
        let historyPath = home + "/.gemini/antigravity-cli/history.jsonl"
        let convDir = home + "/.gemini/antigravity-cli/conversations"

        var totalPrompts = 0
        var todayPrompts = 0
        var timestamps: [Date] = []
        let cal = Calendar.current
        let now = Date()

        if let content = try? String(contentsOfFile: historyPath, encoding: .utf8) {
            for line in content.split(separator: "\n") {
                guard let data = line.data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let tsMs = (obj["timestamp"] as? Double) ?? (obj["timestamp"] as? Int).map(Double.init) else {
                    continue
                }
                totalPrompts += 1
                let date = Date(timeIntervalSince1970: tsMs / 1000.0)
                timestamps.append(date)
                if cal.isDate(date, inSameDayAs: now) {
                    todayPrompts += 1
                }
            }
        }

        let convCount = (try? FileManager.default.contentsOfDirectory(atPath: convDir))?
            .filter { $0.hasSuffix(".db") }
            .count ?? 0

        return GeminiUsageState(
            todayPrompts: todayPrompts,
            totalPrompts: totalPrompts,
            totalConversations: convCount,
            dailyCounts: DateParsing.buildSevenDayCounts(from: timestamps, now: now),
            lastActive: timestamps.max()
        )
    }
}
