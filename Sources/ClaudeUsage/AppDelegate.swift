import AppKit
import Combine
import SwiftUI
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var eventMonitor: Any?
    private var localKeyMonitor: Any?
    private var appearanceObserver: NSKeyValueObservation?
    private var cancellables = Set<AnyCancellable>()
    private let store = UsageStore()
    private var renderedDarkMode: Bool?
    private let hotKeyManager = GlobalHotKeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        UNUserNotificationCenter.current().delegate = self

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = ""
            button.imagePosition = .imageOnly
            button.image = renderMenuBarImage()
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(statusButtonClicked(_:))
            button.target = self
            appearanceObserver = button.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self, self.store.menuBarStyle != .monochrome,
                          self.renderedDarkMode != self.isDarkMenuBar else { return }
                    self.updateMenuBarTitle()
                }
            }
        }
        self.statusItem = item

        let pop = NSPopover()
        pop.contentSize = NSSize(width: 416, height: 584)
        pop.behavior = .transient
        pop.animates = true
        pop.delegate = self
        let host = NSHostingController(rootView: PopoverView(store: store))
        host.sizingOptions = [.preferredContentSize]
        pop.contentViewController = host
        self.popover = pop

        Publishers.CombineLatest4(store.$claude, store.$codex, store.$gemini, store.$menuBarMode)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _, _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)

        store.$percentStyle
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)

        store.$menuBarLimit
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    await self?.store.refreshAfterWake()
                }
            }
            .store(in: &cancellables)

        store.$enabledProviders
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)

        Publishers.CombineLatest3(store.$menuBarStyle, store.$warnThreshold, store.$critThreshold)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _, _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)

        store.$globalHotKeyEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                self?.hotKeyManager.setEnabled(enabled) { [weak self] in
                    self?.togglePopover(nil)
                }
            }
            .store(in: &cancellables)
    }

    private var isDarkMenuBar: Bool {
        statusItem?.button?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    private func renderMenuBarImage() -> NSImage {
        let cUsed = max(store.claude.fiveHour.clampedUsedPercent, store.claude.sevenDay.clampedUsedPercent)
        let xUsed = max(store.codex.fiveHour.clampedUsedPercent, store.codex.sevenDay.clampedUsedPercent)
        let gUsed = max(store.gemini.geminiFiveHour.clampedUsedPercent, store.gemini.geminiWeekly.clampedUsedPercent)
        let isDark = isDarkMenuBar
        renderedDarkMode = isDark

        return MenuBarBadgeRenderer.render(
            claudeText: store.menuBarText(for: .claude),
            codexText: store.menuBarText(for: .codex),
            geminiText: store.menuBarText(for: .gemini),
            claudeUsed: cUsed,
            codexUsed: xUsed,
            geminiUsed: gUsed,
            mode: store.menuBarMode,
            enabledProviders: store.enabledProviders,
            style: store.menuBarStyle,
            warnThreshold: store.warnThreshold,
            critThreshold: store.critThreshold,
            isDarkMenuBar: isDark
        )
    }

    private func updateMenuBarTitle() {
        guard let button = statusItem?.button else { return }
        button.title = ""
        button.imagePosition = .imageOnly
        button.image = renderMenuBarImage()
        button.toolTip = store.quotaSummaryText
    }

    @objc private func statusButtonClicked(_ sender: AnyObject?) {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showStatusContextMenu()
            return
        }
        togglePopover(sender)
    }

    private func showStatusContextMenu() {
        if popover?.isShown == true {
            closePopover()
        }
        let isThai = store.resolvedIsThai
        let menu = NSMenu()

        let refreshItem = NSMenuItem(title: L10n.ctxRefreshNow(isThai: isThai), action: #selector(ctxRefreshAction), keyEquivalent: "")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let copyItem = NSMenuItem(title: L10n.ctxCopySummary(isThai: isThai), action: #selector(ctxCopySummaryAction), keyEquivalent: "")
        copyItem.target = self
        menu.addItem(copyItem)

        menu.addItem(.separator())

        let styleParent = NSMenuItem(title: L10n.ctxMenuBarStyle(isThai: isThai), action: nil, keyEquivalent: "")
        let styleSub = NSMenu()
        for style in MenuBarStyle.allCases {
            let item = NSMenuItem(title: style.shortTitle, action: #selector(ctxSelectBarStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.state = (store.menuBarStyle == style) ? .on : .off
            styleSub.addItem(item)
        }
        styleParent.submenu = styleSub
        menu.addItem(styleParent)

        let modeParent = NSMenuItem(title: L10n.ctxBarProviders(isThai: isThai), action: nil, keyEquivalent: "")
        let modeSub = NSMenu()
        for mode in MenuBarDisplayMode.allCases {
            let item = NSMenuItem(title: mode.shortTitle, action: #selector(ctxSelectBarMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (store.menuBarMode == mode) ? .on : .off
            modeSub.addItem(item)
        }
        modeParent.submenu = modeSub
        menu.addItem(modeParent)

        let usedItem = NSMenuItem(title: L10n.ctxUsedMode(isThai: isThai), action: #selector(ctxSetUsedPercent), keyEquivalent: "")
        usedItem.target = self
        usedItem.state = (store.percentStyle == .used) ? .on : .off
        menu.addItem(usedItem)

        let leftItem = NSMenuItem(title: L10n.ctxLeftMode(isThai: isThai), action: #selector(ctxSetLeftPercent), keyEquivalent: "")
        leftItem.target = self
        leftItem.state = (store.percentStyle == .remaining) ? .on : .off
        menu.addItem(leftItem)

        menu.addItem(.separator())

        let diagItem = NSMenuItem(title: L10n.ctxDiagnostics(isThai: isThai), action: #selector(ctxOpenDiagnostics), keyEquivalent: "")
        diagItem.target = self
        menu.addItem(diagItem)

        let settingsItem = NSMenuItem(title: L10n.ctxSettings(isThai: isThai), action: #selector(ctxOpenSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.ctxQuit(isThai: isThai), action: #selector(ctxQuitApp), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func ctxRefreshAction() {
        Task { await store.refreshAll(force: true) }
    }

    @objc private func ctxCopySummaryAction() {
        store.copyQuotaSummaryToClipboard()
    }

    @objc private func ctxSelectBarStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let style = MenuBarStyle(rawValue: raw) {
            store.menuBarStyle = style
        }
    }

    @objc private func ctxSelectBarMode(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = MenuBarDisplayMode(rawValue: raw) {
            store.menuBarMode = mode
        }
    }

    @objc private func ctxSetUsedPercent() {
        store.percentStyle = .used
    }

    @objc private func ctxSetLeftPercent() {
        store.percentStyle = .remaining
    }

    @objc private func ctxOpenDiagnostics() {
        openPopoverAndSheet(.diagnostics)
    }

    @objc private func ctxOpenSettings() {
        openPopoverAndSheet(.settings)
    }

    @objc private func ctxQuitApp() {
        NSApplication.shared.terminate(nil)
    }

    private func openPopoverAndSheet(_ sheet: PopoverSheetRequest) {
        if popover?.isShown != true, let button = statusItem?.button {
            store.isPopoverOpen = true
            popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            startEventMonitor()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.store.requestedSheet = sheet
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            closePopover()
        } else {
            store.isPopoverOpen = true
            store.syncLaunchAtLogin()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            startEventMonitor()
            Task {
                await store.refreshAll(force: false)
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        store.isPopoverOpen = false
        stopEventMonitor()
    }

    private func closePopover() {
        store.isPopoverOpen = false
        popover?.performClose(nil)
        stopEventMonitor()
    }

    private func startEventMonitor() {
        stopEventMonitor()
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                if self?.popover?.isShown == true {
                    self?.closePopover()
                }
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.popover?.isShown == true else { return event }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            if event.keyCode == 53 { // Escape
                if self.store.requestedSheet != nil {
                    self.store.requestedSheet = nil
                    return nil
                }
                self.closePopover()
                return nil
            }

            if flags == .command {
                switch event.charactersIgnoringModifiers?.lowercased() {
                case "1", "2", "3", "4":
                    guard self.store.requestedSheet == nil,
                          let raw = event.charactersIgnoringModifiers,
                          let num = Int(raw) else { return event }
                    let tabs = self.store.visibleTabs
                    let idx = num - 1
                    if idx >= 0 && idx < tabs.count {
                        withAnimation(Motion.tabSpring) {
                            self.store.selectedTab = tabs[idx]
                        }
                        return nil
                    }
                case "r":
                    Task { await self.store.refreshAll(force: true) }
                    return nil
                case ",":
                    self.store.requestedSheet = .settings
                    return nil
                default:
                    break
                }
            } else if flags == [.command, .shift],
                      event.charactersIgnoringModifiers?.lowercased() == "c" {
                self.store.copyQuotaSummaryToClipboard()
                return nil
            }

            return event
        }
    }

    private func stopEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        if let keyMonitor = localKeyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            localKeyMonitor = nil
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let tabRaw = response.notification.request.content.userInfo["providerTab"] as? String
        Task { @MainActor [weak self] in
            guard let self else { return }
            if let tabRaw, let tab = AIProviderTab(rawValue: tabRaw) {
                withAnimation(Motion.tabSpring) {
                    self.store.selectedTab = tab
                }
            }
            if self.popover?.isShown != true, let button = self.statusItem?.button {
                self.store.isPopoverOpen = true
                self.popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                NSApp.activate(ignoringOtherApps: true)
                self.startEventMonitor()
            }
        }
        completionHandler()
    }
}
