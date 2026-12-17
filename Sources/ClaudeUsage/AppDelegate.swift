import AppKit
import Combine
import SwiftUI
import UserNotifications

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var eventMonitor: Any?
    private var cancellables = Set<AnyCancellable>()
    private let store = UsageStore()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        UNUserNotificationCenter.current().delegate = self

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.title = ""
            button.imagePosition = .imageOnly
            button.image = renderMenuBarImage()
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        self.statusItem = item

        let pop = NSPopover()
        pop.contentSize = NSSize(width: 416, height: 624)
        pop.behavior = .transient
        pop.animates = true
        pop.appearance = NSAppearance(named: .darkAqua)
        pop.delegate = self
        pop.contentViewController = NSHostingController(rootView: PopoverView(store: store))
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

        store.$enabledProviders
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMenuBarTitle()
            }
            .store(in: &cancellables)
    }

    private func renderMenuBarImage() -> NSImage {
        let cPct = store.displayPercent(for: store.claude.fiveHour)
        let xPct = store.displayPercent(for: store.codex.fiveHour)
        let gPct = store.displayPercent(for: store.gemini.geminiFiveHour)
        return MenuBarBadgeRenderer.render(
            claudePercent: cPct,
            codexPercent: xPct,
            geminiPercent: gPct,
            mode: store.menuBarMode,
            enabledProviders: store.enabledProviders
        )
    }

    private func updateMenuBarTitle() {
        guard let button = statusItem?.button else { return }
        button.title = ""
        button.imagePosition = .imageOnly
        button.image = renderMenuBarImage()
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let popover, let button = statusItem?.button else { return }
        if popover.isShown {
            closePopover()
        } else {
            store.isPopoverOpen = true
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
    }

    private func stopEventMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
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
