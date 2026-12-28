import Foundation

enum L10n {
    // MARK: - Pace Advisory (Overview Card)

    static func advisoryConnectTitle(isThai: Bool) -> String {
        isThai ? "เชื่อมต่อบัญชี AI เพื่อเริ่มติดตามโควตา" : "Connect an AI account to track quotas"
    }

    static func advisoryConnectDetail(isThai: Bool) -> String {
        isThai
            ? "ล็อกอิน Claude CLI, Codex CLI หรือ Antigravity CLI แล้วกดปุ่ม Refresh ด้านบนขวา"
            : "Sign in via Claude CLI, Codex CLI, or Antigravity CLI, then click Refresh."
    }

    static func advisoryHealthyTitle(enabledCount: Int, isThai: Bool) -> String {
        if isThai {
            return enabledCount == 3
                ? "โควตาทั้ง 3 ค่ายอยู่ในเกณฑ์ปลอดภัย"
                : "โควตาที่เปิดใช้งานอยู่ในเกณฑ์ปลอดภัย"
        }
        return enabledCount == 3
            ? "All 3 AI quotas look healthy"
            : "Active AI quotas look healthy"
    }

    static func advisoryHealthyDetail(parts: [(String, Int)], isThai: Bool) -> String {
        parts.map { name, left in
            isThai ? "\(name) เหลือ \(left)%" : "\(name) \(left)% left"
        }.joined(separator: " • ")
    }

    static func advisoryClaudeCritTitle(usedPercent: Int, isThai: Bool) -> String {
        isThai
            ? "Claude ใกล้เต็มรอบแล้ว (\(usedPercent)% used)"
            : "Claude near cap (\(usedPercent)% used)"
    }

    static func advisoryClaudeCritDetail(
        bestBackupTab: AIProviderTab?,
        bestBackupHeadroom: Int?,
        duetRemainingUSD: Double?,
        isThai: Bool
    ) -> String {
        var base: String
        if let bestBackupTab, let bestBackupHeadroom {
            let name = bestBackupTab == .gemini ? "Gemini" : "Codex / Dots"
            base = isThai
                ? "แนะนำสลับงานหนักไปที่ \(name) (\(bestBackupHeadroom)% เหลือ)"
                : "Switch heavy work to \(name) (\(bestBackupHeadroom)% left)"
        } else {
            base = isThai
                ? "โควตา Claude ใกล้ถึงเพดานรอบนี้แล้ว"
                : "Claude quota is approaching its window limit"
        }

        if let duetRemainingUSD {
            base += isThai
                ? String(format: " หรือใช้ Duet ($%.0f เหลือ)", duetRemainingUSD)
                : String(format: " or Duet ($%.0f left)", duetRemainingUSD)
        }
        return base
    }

    static func advisoryCodexWarnTitle(usedPercent: Int, isThai: Bool) -> String {
        isThai
            ? "Codex แชร์พูลใกล้เต็ม (\(usedPercent)% used)"
            : "Codex shared pool high (\(usedPercent)% used)"
    }

    static func advisoryCodexWarnDetail(hasGeminiBackup: Bool, isThai: Bool) -> String {
        if isThai {
            return hasGeminiBackup
                ? "งานคุยทั่วไปใน ChatGPT Dots ยังไม่หักโควตา — หรือสลับไปที่ Gemini ได้เลย"
                : "งานคุยทั่วไปใน ChatGPT Dots ยังไม่หักโควตาหลัก"
        }
        return hasGeminiBackup
            ? "Regular ChatGPT Dots chats stay uncovered — or switch to Gemini."
            : "Regular ChatGPT Dots chats do not consume your Codex cap."
    }

    static func advisoryGeminiWarnTitle(usedPercent: Int, isThai: Bool) -> String {
        isThai
            ? "Gemini Quota ใกล้เต็ม (\(usedPercent)% used)"
            : "Gemini quota running high (\(usedPercent)% used)"
    }

    static func advisoryGeminiWarnDetail(backupName: String?, isThai: Bool) -> String {
        guard let backupName else {
            return isThai
                ? "โควตา Gemini ใกล้เต็มรอบแล้ว พิจารณารอรอบรีเซ็ต"
                : "Gemini quota is nearing its cap before the next reset."
        }
        return isThai
            ? "สลับงานไปที่ \(backupName) ชั่วคราวก่อนรีเซ็ต"
            : "Temporarily switch workloads to \(backupName) before reset."
    }

    // MARK: - Notifications

    static func alertTitle(provider: QuotaProviderKind, usedPercent: Int, isCritical: Bool, isThai: Bool) -> String {
        if isThai {
            return isCritical
                ? "\(provider.displayName) • ใกล้เต็มแล้ว \(usedPercent)%"
                : "\(provider.displayName) • ใช้ไปแล้ว \(usedPercent)%"
        }
        return isCritical
            ? "\(provider.displayName) • Critical \(usedPercent)% used"
            : "\(provider.displayName) • \(usedPercent)% used"
    }

    static func alertSubtitle(windowLabel: String, leftPercent: Int, resetText: String, isThai: Bool) -> String {
        isThai
            ? "\(windowLabel) (เหลือ \(leftPercent)%) • \(resetText)"
            : "\(windowLabel) (\(leftPercent)% left) • \(resetText)"
    }

    static func alertDefaultBody(isThai: Bool) -> String {
        isThai
            ? "กดเพื่อเปิดดูรายละเอียดและสลับแท็บใน AI Usage"
            : "Click to inspect details and switch providers in AI Usage."
    }

    static func alertResetTitle(provider: QuotaProviderKind, isThai: Bool) -> String {
        isThai
            ? "\(provider.displayName) • รีเซ็ตโควตาแล้ว"
            : "\(provider.displayName) • Quota Reset"
    }

    static func alertResetSubtitle(windowLabel: String, leftPercent: Int, isThai: Bool) -> String {
        isThai
            ? "\(windowLabel) • กลับมาใช้งานได้ \(leftPercent)% เต็มรอบใหม่"
            : "\(windowLabel) • \(leftPercent)% available for new window"
    }

    static func alertResetBody(provider: QuotaProviderKind, usedPercent: Int, isThai: Bool) -> String {
        isThai
            ? "กลับมาใช้งาน \(provider.displayName) ได้เต็มรอบใหม่แล้ว (ใช้ไป \(usedPercent)%)"
            : "\(provider.displayName) quota has reset and is ready (\(usedPercent)% used)."
    }

    static func alertTestBody(provider: QuotaProviderKind, isThai: Bool) -> String {
        switch provider {
        case .claude:
            return isThai
                ? "แนะนำสลับไปใช้ Codex / Gemini หรือ Claude Duet (ไม่หักโควตาหลัก)"
                : "Switch to Codex / Gemini or use Claude Duet promo pool."
        case .codex:
            return isThai
                ? "แชททั่วไปใน ChatGPT Dots ยังไม่หักโควตา — หรือสลับไป Claude / Gemini"
                : "Direct ChatGPT Dots chats stay uncovered — or switch to Claude / Gemini."
        case .gemini:
            return isThai
                ? "สลับงานหนักไปที่ Claude หรือ Codex ชั่วคราวก่อนรอบรีเซ็ต"
                : "Shift heavy coding tasks to Claude or Codex before reset."
        }
    }

    static func alertBackupHintClaude(
        codexLeft: Int?,
        geminiLeft: Int?,
        duetRemainingUSD: Double?,
        isThai: Bool
    ) -> String {
        var parts: [String] = []
        if let codexLeft {
            parts.append(isThai ? "Codex เหลือ \(codexLeft)%" : "Codex \(codexLeft)% left")
        }
        if let geminiLeft {
            parts.append(isThai ? "Gemini เหลือ \(geminiLeft)%" : "Gemini \(geminiLeft)% left")
        }
        if let duetRemainingUSD, duetRemainingUSD > 1 {
            parts.append(String(format: isThai ? "Duet เหลือ $%.0f" : "Duet $%.0f left", duetRemainingUSD))
        }
        if parts.isEmpty {
            return isThai ? "กดเพื่อเปิดแท็บ Claude ใน AI Usage" : "Click to open Claude tab in AI Usage."
        }
        return (isThai ? "สลับงานไปที่ " : "Switch to ") + parts.joined(separator: " • ")
    }

    static func alertBackupHintCodex(backupName: String, backupLeft: Int, isThai: Bool) -> String {
        if isThai {
            return "งานคุยทั่วไปใน Dots ยังไม่หักโควตา • หรือสลับไป \(backupName) (เหลือ \(backupLeft)%)"
        }
        return "Direct Dots chats stay free • or switch to \(backupName) (\(backupLeft)% left)"
    }

    static func alertBackupHintGemini(backupName: String, backupLeft: Int, isThai: Bool) -> String {
        if isThai {
            return "แนะนำสลับงานไป \(backupName) (เหลือ \(backupLeft)%) ชั่วคราวก่อนรีเซ็ต"
        }
        return "Switch workloads to \(backupName) (\(backupLeft)% left) until reset."
    }

    // MARK: - Popover UI & Tooltips

    static func openTabButton(isThai: Bool) -> String {
        isThai ? "ดูแท็บ ›" : "Open ›"
    }

    static func duetEmptyHint(isThai: Bool) -> String {
        isThai
            ? "ไม่หักโควตา 5h / รายสัปดาห์ — กด Sync เพื่อดึงยอด $500/สัปดาห์ จากหน้า Claude Settings"
            : "Excluded from 5h / weekly caps — click Sync to pull your $500/wk pool from Claude Settings."
    }

    static func duetEditHelp(isThai: Bool) -> String {
        isThai ? "กรอกยอด Claude Duet เอง" : "Enter Claude Duet credit manually"
    }

    static func duetSyncHelp(isThai: Bool) -> String {
        isThai ? "เปิด claude.ai/settings/usage เพื่อซิงก์ยอด Duet อัตโนมัติ" : "Open claude.ai/settings/usage to auto-sync Duet"
    }

    static func claudeUsageWebHelp(isThai: Bool) -> String {
        isThai ? "เปิดหน้า claude.ai/settings/usage" : "Open claude.ai/settings/usage"
    }

    static func codexUsageWebHelp(isThai: Bool) -> String {
        isThai ? "เปิดหน้า chatgpt.com/codex/settings/usage" : "Open chatgpt.com/codex/settings/usage"
    }

    static func percentStyleHelp(isThai: Bool) -> String {
        isThai ? "สลับแสดงผล % ที่ใช้ไป (Used %) กับ % คงเหลือ (Left %)" : "Toggle between Used % and Left % display"
    }

    static func dotsStatusBadge(directCovered: Bool, isThai: Bool) -> String {
        if directCovered {
            return isThai ? "Covered • ไม่หัก 5h/7d" : "Covered • No 5h/7d cap"
        }
        return isThai ? "เต็มโควตาชั่วคราว" : "Rate Limit Reached"
    }

    static func bellMenuToggleLabel(warn: Int, crit: Int, isThai: Bool) -> String {
        isThai ? "แจ้งเตือนโควตา (\(warn)% / \(crit)%)" : "Quota Alerts (\(warn)% / \(crit)%)"
    }

    static func bellMutedHelp(isThai: Bool) -> String {
        isThai ? "ปิดแจ้งเตือนโควตาอยู่" : "Quota alerts muted"
    }

    static func bellTestSectionLabel(isThai: Bool) -> String {
        isThai ? "ทดสอบแจ้งเตือนแยกค่าย" : "Test Notification Banner"
    }

    static func settingsHelp(isThai: Bool) -> String {
        isThai ? "ตั้งค่าภาษา เกณฑ์แจ้งเตือน ค่ายที่แสดง และอัปเดต" : "Settings: language, thresholds, providers & updates"
    }

    static func refreshHelp(isThai: Bool) -> String {
        isThai ? "รีเฟรชข้อมูลโควตาทั้งหมด" : "Refresh all usage metrics"
    }

    // MARK: - Manual Duet Sheet

    static func manualDuetTitle(isThai: Bool) -> String {
        isThai ? "อัปเดตยอด Claude Duet Credit" : "Update Claude Duet Credit"
    }

    static func manualDuetSubtitle(isThai: Bool) -> String {
        isThai
            ? "กรอกยอดที่ใช้ไปจากหน้า Settings > Usage ใน Claude (หรือใช้ปุ่ม Sync เพื่อดึงอัตโนมัติ)"
            : "Enter used amount from Claude Settings > Usage, or use Sync to fetch automatically."
    }

    static func cancel(isThai: Bool) -> String {
        isThai ? "ยกเลิก" : "Cancel"
    }

    static func save(isThai: Bool) -> String {
        isThai ? "บันทึก" : "Save"
    }

    // MARK: - Duet Web Sync Window

    static func duetSyncLoadingText(isThai: Bool) -> String {
        isThai
            ? "กำลังโหลด claude.ai/settings/usage — หากยังไม่ล็อกอิน กรุณาเข้าสู่ระบบ ระบบจะดึงยอด Claude Duet ให้อัตโนมัติ"
            : "Loading claude.ai/settings/usage — sign in if needed to auto-sync your Claude Duet balance."
    }

    static func duetSyncGrabButton(isThai: Bool) -> String {
        isThai ? "ดึงยอด Duet ตอนนี้" : "Grab Duet Now"
    }

    static func duetSyncSuccess(used: Double, limit: Double, isThai: Bool) -> String {
        isThai
            ? String(format: "ดึงยอดสำเร็จ: $%.2f / $%.0f USD used", used, limit)
            : String(format: "Synced: $%.2f / $%.0f USD used", used, limit)
    }

    static func duetSyncNotFound(isThai: Bool) -> String {
        isThai
            ? "ยังไม่พบข้อความ Claude Duet credit บนหน้านี้ กรุณาล็อกอินหรือรอหน้าโหลดให้เสร็จ"
            : "Claude Duet credit not found on page yet. Please sign in or wait for page load."
    }

    static let claudeSignInCommand = "claude auth login"

    static func claudeLoginTitle(_ problem: ClaudeLoginProblem, isRenewing: Bool, isThai: Bool) -> String {
        if problem == .signedOut {
            return isThai ? "ต้องล็อกอิน Claude Code ใหม่" : "Sign in to Claude Code again"
        }
        if isRenewing {
            return isThai ? "กำลังต่ออายุล็อกอิน Claude Code" : "Renewing Claude Code login"
        }
        return isThai ? "ล็อกอิน Claude Code หมดอายุ" : "Claude Code login expired"
    }

    static func claudeLoginDetail(_ problem: ClaudeLoginProblem, isRenewing: Bool, isThai: Bool) -> String {
        if problem == .signedOut {
            return isThai
                ? "เปิด Terminal แล้วรัน \(claudeSignInCommand) จากนั้นกดรีเฟรช"
                : "Run \(claudeSignInCommand) in Terminal, then refresh."
        }
        if isRenewing {
            return isThai ? "ใช้เวลาไม่เกินหนึ่งนาทีครึ่ง ไม่หักโควตา" : "This can take up to 90 seconds and uses no quota."
        }
        return isThai
            ? "กดต่ออายุ ถ้าไม่สำเร็จ ให้เปิด Terminal แล้วรัน claude เพื่อล็อกอินใหม่"
            : "Press Renew. If that fails, run claude in Terminal and sign in again."
    }

    static func copyCommandButton(isThai: Bool) -> String {
        isThai ? "คัดลอกคำสั่ง" : "Copy Command"
    }

    static func renewClaudeLoginButton(isThai: Bool) -> String {
        isThai ? "ต่ออายุ" : "Renew"
    }

    // MARK: - Settings Sheet & Updates

    static func settingsTitle(isThai: Bool) -> String {
        isThai ? "ตั้งค่า AI Usage" : "AI Usage Settings"
    }

    static func done(isThai: Bool) -> String {
        isThai ? "เสร็จสิ้น" : "Done"
    }

    static func sectionGeneral(isThai: Bool) -> String {
        isThai ? "ทั่วไป & ภาษา" : "General & Language"
    }

    static func languageLabel(isThai: Bool) -> String {
        isThai ? "ภาษา (Language)" : "Language"
    }

    static func refreshIntervalLabel(isThai: Bool) -> String {
        isThai ? "รอบรีเฟรชอัตโนมัติ" : "Auto-Refresh"
    }

    static func loginItemOffer(isThai: Bool) -> String {
        isThai ? "ให้ AI Usage เปิดเองทุกครั้งที่เปิด Mac ไหม" : "Open AI Usage whenever you start your Mac?"
    }

    static func loginItemOfferAccept(isThai: Bool) -> String {
        isThai ? "เปิดใช้" : "Turn On"
    }

    static func loginItemOfferDismiss(isThai: Bool) -> String {
        isThai ? "ไม่ต้อง" : "No Thanks"
    }

    static func launchAtLoginFailed(isThai: Bool) -> String {
        isThai ? "ตั้งค่าเปิดอัตโนมัติไม่สำเร็จ" : "Could not change Launch at Login"
    }

    static func openDiagnosticsButton(isThai: Bool) -> String {
        isThai ? "ตรวจสอบการเชื่อมต่อ" : "Check Connection"
    }

    static func menuBarLimitLabel(isThai: Bool) -> String {
        isThai ? "ตัวเลขบนแถบเมนู" : "Menu Bar Shows"
    }

    static func menuBarLimitName(_ limit: MenuBarLimit, isThai: Bool) -> String {
        switch limit {
        case .automatic: return isThai ? "อัตโนมัติ" : "Auto"
        case .fiveHour: return isThai ? "5 ชั่วโมง" : "5 hours"
        case .weekly: return isThai ? "สัปดาห์" : "Weekly"
        }
    }

    /// Clock time for today, with the weekday for later dates.
    private static func shortTime(_ date: Date) -> String {
        Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    static func paceMarkerHelp(isThai: Bool) -> String {
        isThai
            ? "ขีดบนแถบคือเวลาที่ผ่านไปในรอบนี้ เทียบกับโควตาเพื่อดูว่าใช้เร็วไปไหม"
            : "The mark on each bar shows how much of the window has passed."
    }

    static func runsOutAbout(_ date: Date, isThai: Bool) -> String {
        isThai ? "หมดราว \(shortTime(date))" : "Runs out ~\(shortTime(date))"
    }

    static func paceRunOutTitle(provider: String, isWeekly: Bool, date: Date, isThai: Bool) -> String {
        if isThai {
            return "\(provider) \(isWeekly ? "รายสัปดาห์" : "รอบ 5 ชั่วโมง")อาจหมดราว \(shortTime(date))"
        }
        return "\(provider) \(isWeekly ? "weekly" : "5-hour") limit may run out ~\(shortTime(date))"
    }

    static func paceRunOutDetail(reset: Date, isThai: Bool) -> String {
        isThai
            ? "ถ้าใช้ต่อเร็วเท่านี้ จะหมดก่อนรีเซ็ต \(shortTime(reset))"
            : "At your current pace, before the \(shortTime(reset)) reset."
    }

    static func launchAtLoginLabel(isThai: Bool) -> String {
        isThai ? "เปิดอัตโนมัติเมื่อเปิด Mac" : "Launch at Login"
    }

    static func sectionProviders(isThai: Bool) -> String {
        isThai ? "ค่าย AI ที่แสดงผล" : "Visible Providers"
    }

    static func providersMinimumHint(isThai: Bool) -> String {
        isThai
            ? "ปิดค่ายที่ไม่ได้ใช้เพื่อซ่อนจากแท็บ, Menu Bar และการแจ้งเตือน (ต้องเปิดอย่างน้อย 1 ค่าย)"
            : "Hide unused providers from tabs, Menu Bar, and alerts (keep at least 1 active)."
    }

    static func sectionAlerts(isThai: Bool) -> String {
        isThai ? "เกณฑ์การแจ้งเตือน" : "Alert Thresholds"
    }

    static func enableAlertsLabel(isThai: Bool) -> String {
        isThai ? "เปิดแจ้งเตือนโควตาบน macOS" : "Enable Quota Notifications"
    }

    static func warnThresholdLabel(isThai: Bool) -> String {
        isThai ? "เตือนระดับ Warning" : "Warning Threshold"
    }

    static func critThresholdLabel(isThai: Bool) -> String {
        isThai ? "เตือนระดับ Critical" : "Critical Threshold"
    }

    static func notifyResetLabel(isThai: Bool) -> String {
        isThai ? "แจ้งเตือนเมื่อโควตารีเซ็ต" : "Notify on Quota Reset"
    }

    static func sectionUpdates(isThai: Bool) -> String {
        isThai ? "อัปเดต & เกี่ยวกับแอป" : "Updates & About"
    }

    static func checkUpdatesButton(isThai: Bool) -> String {
        isThai ? "เช็กอัปเดต" : "Check for Updates"
    }

    static func checkingUpdates(isThai: Bool) -> String {
        isThai ? "กำลังเช็กเวอร์ชันล่าสุด..." : "Checking GitHub Releases..."
    }

    static func upToDateStatus(version: String, isThai: Bool) -> String {
        isThai ? "เป็นเวอร์ชันล่าสุดแล้ว (v\(version))" : "Up to date (v\(version))"
    }

    static func updateAvailableStatus(version: String, isThai: Bool) -> String {
        isThai ? "มีเวอร์ชันใหม่ v\(version)" : "Update available: v\(version)"
    }

    static func updateDownloadButton(version: String, isThai: Bool) -> String {
        isThai ? "ดาวน์โหลด v\(version) ↗" : "Download v\(version) ↗"
    }

    static func updateAvailableBanner(version: String, isThai: Bool) -> String {
        isThai ? "อัปเดตใหม่ v\(version) พร้อมดาวน์โหลด" : "Update v\(version) available"
    }

    static func downloadShort(isThai: Bool) -> String {
        isThai ? "โหลด ↗" : "Download ↗"
    }

    // MARK: - Menu Bar Pro, Hotkeys & Context Menu

    static func menuBarStyleLabel(isThai: Bool) -> String {
        isThai ? "รูปแบบ Menu Bar" : "Menu Bar Style"
    }

    static func globalHotKeyLabel(isThai: Bool) -> String {
        isThai ? "คีย์ลัดเปิดแอป (⌥⇧U)" : "Global Hotkey (⌥⇧U)"
    }

    static func copySummaryHelp(isThai: Bool) -> String {
        isThai ? "คัดลอกสรุปโควตา (⌘⇧C)" : "Copy quota summary (⌘⇧C)"
    }

    static func copiedSummaryToast(isThai: Bool) -> String {
        isThai ? "คัดลอกสรุปโควตาแล้ว" : "Copied quota summary"
    }

    static func copiedCommandToast(command: String, isThai: Bool) -> String {
        isThai ? "คัดลอกคำสั่งแล้ว: \(command)" : "Copied command: \(command)"
    }

    static func ctxRefreshNow(isThai: Bool) -> String {
        isThai ? "รีเฟรชโควตาตอนนี้ (⌘R)" : "Refresh Now (⌘R)"
    }

    static func ctxCopySummary(isThai: Bool) -> String {
        isThai ? "คัดลอกสรุปโควตา (⌘⇧C)" : "Copy Quota Summary (⌘⇧C)"
    }

    static func ctxMenuBarStyle(isThai: Bool) -> String {
        isThai ? "รูปแบบ Menu Bar" : "Menu Bar Style"
    }

    static func ctxBarProviders(isThai: Bool) -> String {
        isThai ? "ค่ายที่แสดงบนบาร์" : "Bar Providers"
    }

    static func ctxUsedMode(isThai: Bool) -> String {
        isThai ? "แสดง % ที่ใช้ไป (Used %)" : "Show Used %"
    }

    static func ctxLeftMode(isThai: Bool) -> String {
        isThai ? "แสดง % คงเหลือ (Left %)" : "Show Left %"
    }

    static func ctxDiagnostics(isThai: Bool) -> String {
        isThai ? "ตรวจสถานะการเชื่อมต่อ..." : "Setup & Diagnostics..."
    }

    static func ctxSettings(isThai: Bool) -> String {
        isThai ? "ตั้งค่า (⌘,)..." : "Settings (⌘,)..."
    }

    static func ctxQuit(isThai: Bool) -> String {
        isThai ? "ออกจาก AI Usage" : "Quit AI Usage"
    }

    // MARK: - Diagnostics & Setup Guide

    static func diagnosticsTitle(isThai: Bool) -> String {
        isThai ? "ตรวจสถานะการเชื่อมต่อ" : "Connection Diagnostics"
    }

    static func diagnosticsLinkLabel(isThai: Bool) -> String {
        isThai ? "ตรวจสถานะการเชื่อมต่อ ›" : "Connection Diagnostics ›"
    }

    static func setupGuideButton(isThai: Bool) -> String {
        isThai ? "คู่มือเชื่อมต่อ ›" : "Setup Guide ›"
    }

    static func statusConnected(isThai: Bool) -> String {
        isThai ? "เชื่อมต่อแล้ว" : "Connected"
    }

    static func statusCacheOnly(isThai: Bool) -> String {
        isThai ? "ใช้แคชในเครื่อง" : "Local Cache"
    }

    static func statusNotConnected(isThai: Bool) -> String {
        isThai ? "ยังไม่เชื่อมต่อ" : "Not Connected"
    }

    static func recheckAll(isThai: Bool) -> String {
        isThai ? "ตรวจสอบใหม่" : "Re-check All"
    }

    static func copyLoginCommand(isThai: Bool) -> String {
        isThai ? "คัดลอกคำสั่งล็อกอิน" : "Copy Login Cmd"
    }

    static func openWeb(isThai: Bool) -> String {
        isThai ? "เปิดเว็บ ↗" : "Open Web ↗"
    }

    static func diagClaudeHint(isThai: Bool) -> String {
        isThai
            ? "ใช้ล็อกอินของ Claude Code CLI และให้ CLI ต่ออายุให้เมื่อหมดอายุ หรือใช้แคช Claude Desktop กดซิงก์ในแท็บ Claude สำหรับ Duet"
            : "Uses the Claude Code CLI login, which the CLI renews when it expires, or the Claude Desktop cache. Use Sync inside Claude tab for Duet."
    }

    static func diagCodexHint(isThai: Bool) -> String {
        isThai
            ? "อ่านเซสชันจาก ~/.codex/auth.json และ session_index.jsonl ในเครื่อง"
            : "Reads local Codex auth from ~/.codex/auth.json and session_index.jsonl."
    }

    static func diagGeminiHint(isThai: Bool) -> String {
        isThai
            ? "รันคำสั่ง agy usage --json ของ Antigravity CLI และอ่านประวัติในเครื่อง"
            : "Runs Antigravity CLI (agy usage --json) and reads local CLI history."
    }

    static func shortcutLegend(isThai: Bool) -> String {
        isThai
            ? "คีย์ลัด: ⌘1-4 สลับแท็บ • ⌘R รีเฟรช • ⌘, ตั้งค่า • ⌥⇧U เปิด/ปิดแอป"
            : "Shortcuts: ⌘1-4 Tabs • ⌘R Refresh • ⌘, Settings • ⌥⇧U Toggle"
    }
}
