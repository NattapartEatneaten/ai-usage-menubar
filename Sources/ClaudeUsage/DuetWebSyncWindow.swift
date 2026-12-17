import AppKit
import Foundation
import WebKit

@MainActor
final class DuetWebSyncWindowController: NSObject, WKNavigationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var webView: WKWebView?
    private var statusLabel: NSTextField?
    private var grabButton: NSButton?
    private var pollTimer: Timer?
    private var hasSynced = false
    private let isThaiProvider: () -> Bool
    private let onSynced: (ClaudeDuetCredit) -> Void

    init(isThaiProvider: @escaping () -> Bool, onSynced: @escaping (ClaudeDuetCredit) -> Void) {
        self.isThaiProvider = isThaiProvider
        self.onSynced = onSynced
        super.init()
    }

    func show() {
        hasSynced = false
        let isThai = isThaiProvider()
        if let existing = window {
            statusLabel?.stringValue = L10n.duetSyncLoadingText(isThai: isThai)
            grabButton?.title = L10n.duetSyncGrabButton(isThai: isThai)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            webView?.reload()
            startPolling()
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 920, height: 700),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.title = "Sync Claude Duet Credit — claude.ai/settings/usage"
        win.center()
        win.isReleasedWhenClosed = false
        win.delegate = self

        let container = NSView(frame: win.contentView?.bounds ?? .zero)
        container.autoresizingMask = [.width, .height]

        let bar = NSView(frame: NSRect(x: 0, y: container.bounds.height - 44, width: container.bounds.width, height: 44))
        bar.autoresizingMask = [.width, .minYMargin]
        bar.wantsLayer = true
        bar.layer?.backgroundColor = NSColor(calibratedWhite: 0.11, alpha: 1.0).cgColor

        let label = NSTextField(labelWithString: L10n.duetSyncLoadingText(isThai: isThai))
        label.textColor = .white
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.frame = NSRect(x: 14, y: 12, width: 680, height: 20)
        label.autoresizingMask = [.width]
        bar.addSubview(label)
        self.statusLabel = label

        let grabBtn = NSButton(title: L10n.duetSyncGrabButton(isThai: isThai), target: self, action: #selector(manualGrabTapped))
        grabBtn.bezelStyle = .rounded
        grabBtn.frame = NSRect(x: container.bounds.width - 156, y: 8, width: 142, height: 28)
        grabBtn.autoresizingMask = [.minXMargin]
        bar.addSubview(grabBtn)
        self.grabButton = grabBtn

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: container.bounds.width, height: container.bounds.height - 44), configuration: config)
        wv.autoresizingMask = [.width, .height]
        wv.navigationDelegate = self

        container.addSubview(wv)
        container.addSubview(bar)
        win.contentView = container

        self.window = win
        self.webView = wv

        if let url = URL(string: "https://claude.ai/settings/usage") {
            wv.load(URLRequest(url: url))
        }

        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        startPolling()
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.attemptExtractDuet()
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        attemptExtractDuet()
    }

    @objc private func manualGrabTapped() {
        attemptExtractDuet(showFailureStatus: true)
    }

    private func attemptExtractDuet(showFailureStatus: Bool = false) {
        guard !hasSynced, let webView else { return }

        let js = """
        (() => {
          const text = document.body ? document.body.innerText : "";
          if (!text) return null;
          const duetIdx = text.indexOf("Claude Duet credit");
          if (duetIdx === -1) return null;
          const slice = text.slice(duetIdx, duetIdx + 500);
          const usdMatch = slice.match(/\\$(\\d+(?:,\\d{3})*(?:\\.\\d+)?)\\s*\\/\\s*\\$(\\d+(?:,\\d{3})*(?:\\.\\d+)?)\\s*USD\\s*used/i);
          if (!usdMatch) return null;
          const resetMatch = slice.match(/Resets\\s+([^\\n]+)/i);
          const untilMatch = slice.match(/until\\s+([A-Za-z]+\\s+\\d+,\\s*\\d{4})/i);
          return {
            used: parseFloat(usdMatch[1].replace(/,/g, '')),
            limit: parseFloat(usdMatch[2].replace(/,/g, '')),
            resets: resetMatch ? ("Resets " + resetMatch[1].trim()) : "Resets Thu 8:00 AM",
            expires: untilMatch ? untilMatch[1].trim() : "Jan 8, 2027"
          };
        })();
        """

        webView.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self else { return }
            if let dict = result as? [String: Any],
               let used = dict["used"] as? Double,
               let limit = dict["limit"] as? Double {
                let resets = (dict["resets"] as? String) ?? "Resets Thu 8:00 AM"
                let expires = (dict["expires"] as? String) ?? "Jan 8, 2027"
                self.hasSynced = true
                self.pollTimer?.invalidate()
                self.statusLabel?.stringValue = L10n.duetSyncSuccess(used: used, limit: limit, isThai: self.isThaiProvider())

                let credit = ClaudeDuetCredit(
                    usedUSD: used,
                    limitUSD: limit,
                    resetsAtText: resets,
                    expiresText: expires,
                    source: "Claude.ai Sync",
                    lastSynced: Date()
                )
                self.onSynced(credit)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    self.window?.close()
                }
            } else if showFailureStatus {
                self.statusLabel?.stringValue = L10n.duetSyncNotFound(isThai: self.isThaiProvider())
            }
        }
    }
}
