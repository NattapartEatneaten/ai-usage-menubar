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
        XCTAssertEqual(login(#","expiresAt":1797999999000"#)?.isExpired(now: now), true)
        XCTAssertEqual(login(#","expiresAt":1798003600000"#)?.isExpired(now: now), false)
        XCTAssertEqual(login("")?.isExpired(now: now), false)
        XCTAssertNil(ClaudeService.parseLogin(Data(#"{"claudeAiOauth":{"accessToken":""}}"#.utf8)))
        XCTAssertNil(ClaudeService.parseLogin(Data("not json".utf8)))
    }

    func testOnlyAsksCheckedClaudeCodeVersionsToRenew() {
        XCTAssertFalse(ClaudeService.canRenewLogin(cliVersion: "2.1.352"))
        XCTAssertTrue(ClaudeService.canRenewLogin(cliVersion: "2.1.353"))
        XCTAssertTrue(ClaudeService.canRenewLogin(cliVersion: "2.2.0"))
        XCTAssertFalse(ClaudeService.canRenewLogin(cliVersion: ""))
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
