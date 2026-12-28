import XCTest
@testable import ClaudeUsage

final class RegressionTests: XCTestCase {
    private func json(_ raw: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
    }

    // MARK: Claude usage parsing

    func testKeepsUsageAboveOneHundredPercent() throws {
        let result = ClaudeService.parseUsage(try json(#"{"five_hour":{"utilization":101},"seven_day":{"utilization":30}}"#))
        XCTAssertEqual(result?.fiveHour.clampedUsedPercent, 100)
        XCTAssertEqual(result?.sevenDay.usedPercent, 30)
    }

    func testNullWindowMeansUnusedButMissingWindowIsRejected() throws {
        let unused = ClaudeService.parseUsage(try json(#"{"five_hour":null,"seven_day":{"utilization":30}}"#))
        XCTAssertEqual(unused?.fiveHour.usedPercent, 0)
        XCTAssertNil(ClaudeService.parseUsage(try json(#"{"seven_day":{"utilization":30}}"#)))
        XCTAssertNil(ClaudeService.parseUsage(try json(#"{"error":"nope"}"#)))
    }

    func testExtraUsageIsNotReportedAsDuet() throws {
        let result = ClaudeService.parseUsage(try json(#"{"five_hour":{"utilization":1},"seven_day":{"utilization":2},"extra_usage":{"is_enabled":true,"monthly_limit":2000,"used_credits":550}}"#))
        XCTAssertNotNil(result)
        XCTAssertNil(result?.duet)
    }

    // MARK: Claude login

    func testReadsLoginExpiry() throws {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        func login(_ expiresAt: String) -> ClaudeLogin? {
            ClaudeService.parseLogin(Data(#"{"claudeAiOauth":{"accessToken":"test-token"\#(expiresAt)}}"#.utf8))
        }
        XCTAssertEqual(login(#","expiresAt":1797999999000"#)?.problem(now: now), .expired)
        XCTAssertEqual(login(#","expiresAt":1797999999000,"refreshTokenExpiresAt":1798999999000"#)?.problem(now: now), .expired)
        XCTAssertEqual(login(#","expiresAt":1797999999000,"refreshTokenExpiresAt":1797999999000"#)?.problem(now: now), .signedOut)
        XCTAssertNotNil(login(#","expiresAt":1798003600000"#))
        XCTAssertNil(login(#","expiresAt":1798003600000"#)?.problem(now: now))
        XCTAssertNil(login("")?.problem(now: now))
        let ended = ClaudeService.parseLogin(Data(#"{"claudeAiOauth":{"accessToken":"","expiresAt":0,"loginEnded":"time_limit"}}"#.utf8))
        XCTAssertEqual(ended?.problem(now: now), .signedOut)
        XCTAssertNil(ClaudeService.parseLogin(Data("not json".utf8)))
    }

    func testOnlyAsksCheckedClaudeCodeVersionsToRenew() {
        XCTAssertFalse(ClaudeService.canRenewLogin(cliVersion: "2.1.352"))
        XCTAssertTrue(ClaudeService.canRenewLogin(cliVersion: "2.1.353"))
        XCTAssertTrue(ClaudeService.canRenewLogin(cliVersion: "2.2.0"))
        XCTAssertFalse(ClaudeService.canRenewLogin(cliVersion: ""))
    }

    // MARK: Menu bar

    @MainActor
    func testMenuBarShowsWeeklyLimitWhenItIsTheOneRunningOut() {
        func text(_ fiveHour: Double, _ weekly: Double, _ style: PercentDisplayStyle = .used, hasReading: Bool = true) -> String {
            UsageStore.menuBarText(
                fiveHour: UsageWindow(usedPercent: fiveHour, resetsAt: nil, windowSeconds: 18000),
                weekly: UsageWindow(usedPercent: weekly, resetsAt: nil, windowSeconds: 604800),
                hasReading: hasReading, style: style, warnThreshold: 85
            )
        }
        XCTAssertEqual(text(10, 60), "10%")
        XCTAssertEqual(text(0, 99), "W 99%")
        XCTAssertEqual(text(0, 99, .remaining), "W 1%")
        XCTAssertEqual(text(100, 90), "100%")
        XCTAssertEqual(text(0, 0, hasReading: false), "—")
    }

    func testTwoDigitMinorVersionIsNewer() {
        XCTAssertTrue(UpdateChecker.isNewer("2.10.0", than: "2.9.3"))
        XCTAssertFalse(UpdateChecker.isNewer("2.9.3", than: "2.10.0"))
    }

    @MainActor
    func testMenuBarFollowsTheChosenLimit() {
        let fiveHour = UsageWindow(usedPercent: 10, resetsAt: nil, windowSeconds: 18000)
        let weekly = UsageWindow(usedPercent: 96, resetsAt: nil, windowSeconds: 604800)
        func text(_ limit: MenuBarLimit) -> String {
            UsageStore.menuBarText(fiveHour: fiveHour, weekly: weekly, hasReading: true, limit: limit, style: .used, warnThreshold: 85)
        }
        XCTAssertEqual(text(.automatic), "W 96%")
        XCTAssertEqual(text(.fiveHour), "10%")
        XCTAssertEqual(text(.weekly), "W 96%")
    }

    // MARK: Pace

    func testForecastsRunningOutBeforeTheReset() throws {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        func window(_ used: Double, hoursLeft: Double) -> UsageWindow {
            UsageWindow(usedPercent: used, resetsAt: now.addingTimeInterval(hoursLeft * 3600), windowSeconds: 18000)
        }
        // 60% in the first hour: 40 minutes left at that speed.
        let runOut = try XCTUnwrap(window(60, hoursLeft: 4).runOutDate(now: now))
        XCTAssertEqual(runOut.timeIntervalSince(now), 2400, accuracy: 1)
        XCTAssertNil(window(60, hoursLeft: 1).runOutDate(now: now), "even pace lasts until the reset")
        XCTAssertNil(window(8, hoursLeft: 4.9).runOutDate(now: now), "too early to tell")
        XCTAssertNil(window(2, hoursLeft: 4).runOutDate(now: now), "too little use to tell")
        XCTAssertNil(window(100, hoursLeft: 4).runOutDate(now: now))
        XCTAssertNil(window(60, hoursLeft: -1).runOutDate(now: now))
    }

    // MARK: Freshness and fallback

    func testRecentCachedClaudeIsFresh() {
        let now = Date()
        var state = ClaudeUsageState(dataSource: "Cached", lastUpdated: now.addingTimeInterval(-180))
        XCTAssertTrue(state.isFresh(now: now))
        state.lastUpdated = now.addingTimeInterval(-1200)
        XCTAssertFalse(state.isFresh(now: now))
        XCTAssertFalse(ClaudeUsageState().isFresh(now: now))
    }

    func testCodexFailureIsLabelledCachedThenExpires() {
        let now = Date()
        var live = CodexUsageState(dataSource: "Live ChatGPT", lastUpdated: now.addingTimeInterval(-600))
        live.fiveHour.usedPercent = 40
        let failed = CodexUsageState(dataSource: CodexUsageState.fetchFailedSource, error: "failed")

        let kept = failed.fallingBack(to: live, now: now)
        XCTAssertEqual(kept.dataSource, "Cached")
        XCTAssertEqual(kept.error, "failed")
        XCTAssertEqual(kept.fiveHour.usedPercent, 40)
        // A second failure must keep the original timestamp, so the reading still ages out.
        XCTAssertEqual(failed.fallingBack(to: kept, now: now).lastUpdated, live.lastUpdated)
        XCTAssertFalse(failed.fallingBack(to: kept, now: now.addingTimeInterval(1800)).hasQuota)
    }

    func testGeminiFailureIsNotLive() {
        let now = Date()
        var live = GeminiUsageState(hasLiveQuota: true, dataSource: "Live Antigravity", lastUpdated: now)
        live.geminiWeekly.usedPercent = 29
        let kept = GeminiUsageState().fallingBack(to: live, now: now)
        XCTAssertFalse(kept.hasLiveQuota)
        XCTAssertTrue(kept.hasQuota)
        XCTAssertEqual(kept.geminiWeekly.usedPercent, 29)
        XCTAssertFalse(GeminiUsageState().fallingBack(to: live, now: now.addingTimeInterval(1900)).hasQuota)
    }

    // MARK: Alerts

    private func alert(_ used: Double, _ level: Int, reset: Date? = nil, previousReset: Date? = nil, warn: Int = 85) -> (event: QuotaAlertManager.AlertEvent?, level: Int) {
        QuotaAlertManager.nextAlert(used: used, previousLevel: level, resetsAt: reset, previousResetsAt: previousReset,
                                    windowSeconds: 18000, warnThreshold: warn, critThreshold: 95)
    }

    func testAlertsAgainAfterResetFirstSeenAboveTenPercent() {
        let first = Date(timeIntervalSince1970: 1_798_010_210)
        let next = first.addingTimeInterval(18135)
        var state = alert(90, 0, reset: first)
        XCTAssertEqual(state.event, .warn)
        state = alert(15, state.level, reset: next, previousReset: first)
        XCTAssertEqual(state.event, .reset)
        state = alert(90, state.level, reset: next, previousReset: next)
        XCTAssertEqual(state.event, .warn)
    }

    func testAlertsWhenNewCycleIsAlreadyHigh() {
        let first = Date()
        XCTAssertEqual(alert(88, 1, reset: first.addingTimeInterval(18000), previousReset: first).event, .warn)
    }

    func testDoesNotRepeatWithinOneCycle() {
        let reset = Date()
        XCTAssertNil(alert(90, 1, reset: reset.addingTimeInterval(1), previousReset: reset).event)
        XCTAssertNil(alert(84, 1).event)
        XCTAssertEqual(alert(84, 1).level, 1)
        XCTAssertEqual(alert(96, 1).event, .critical)
        XCTAssertNil(alert(92, 2).event)
    }

    func testRaisingThresholdDoesNotAnnounceReset() {
        let state = alert(80, 1, warn: 94)
        XCTAssertNil(state.event)
        XCTAssertEqual(state.level, 0)
    }

    // MARK: Duet credit

    func testDuetResetsWeeklyAndExpires() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Bangkok"))
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
        }
        var credit = ClaudeDuetCredit(usedUSD: 500, resetsAtText: "Resets Thu 8:00 AM", lastSynced: try date(2026, 12, 22, 14))
        XCTAssertEqual(credit.current(now: try date(2026, 12, 24, 7, 59), calendar: calendar)?.remainingUSD, 0)
        XCTAssertEqual(credit.current(now: try date(2026, 12, 24, 8), calendar: calendar)?.remainingUSD, 500)
        XCTAssertNotNil(credit.current(now: try date(2027, 1, 8, 23), calendar: calendar))
        XCTAssertNil(credit.current(now: try date(2027, 1, 9, 0), calendar: calendar))

        credit.resetsAtText = "Resets in 3 hr"
        XCTAssertEqual(credit.current(now: try date(2026, 12, 30, 8), calendar: calendar)?.usedUSD, 500)
    }

    // MARK: Processes

    func testLargeStderrDoesNotBlock() {
        let result = ProcessRunner.run(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "head -c 200000 /dev/zero >&2; echo ok"],
            timeoutSeconds: 5
        )
        XCTAssertEqual(result?.status, 0)
        XCTAssertEqual(result.map { String(decoding: $0.data, as: UTF8.self) }, "ok\n")
    }
}
