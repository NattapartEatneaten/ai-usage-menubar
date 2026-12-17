<p align="center">
  <img src="assets/app-icon.png" width="92" alt="AI Usage App Icon" />
</p>

# AI Usage (macOS Menu Bar App)

> **Download Page / หน้าดาวน์โหลดแบบกดง่าย:** https://nattaparteatneaten.github.io/ai-usage-menubar/

### 1-Line Quick Install (macOS Terminal)
```bash
curl -fsSL https://raw.githubusercontent.com/NattapartEatneaten/ai-usage-menubar/main/install.sh | bash
```
*(Downloads the latest release, installs to `/Applications/AI Usage.app`, clears macOS Gatekeeper quarantine automatically, and launches the app.)*

Native SwiftUI & AppKit macOS Menu Bar utility (`v2.9.0` — **Liquid Motion Edition**) with a refined dark frosted Liquid Glass interface for tracking real-time AI subscription quotas across **Claude**, **Codex / ChatGPT Dots**, and **Gemini / Antigravity**.

![AI Usage Showcase](assets/preview-showcase.png)

---

## Demo & Screenshots / ตัวอย่างการใช้งาน

<p align="center">
  <img src="assets/demo.gif" alt="AI Usage Live Demo" width="380" />
</p>

- **Full HD Video (1080×1350 MP4 for social sharing):** [assets/demo.mp4](assets/demo.mp4)

| All Command Deck | Claude & Duet | Codex & Dots | Gemini / Antigravity |
| :---: | :---: | :---: | :---: |
| ![All](assets/screenshot-all.png) | ![Claude](assets/screenshot-claude.png) | ![Codex & Dots](assets/screenshot-codex.png) | ![Gemini](assets/screenshot-gemini.png) |

---

## Highlights / จุดเด่น
- **Unified "All" Command Deck:** View 5-hour & weekly quotas across all three providers plus **Claude Duet** and **ChatGPT Dots** at a glance, with a **Smart Pace Advisor** recommending where to route heavy tasks.
- **Official Vector Menu Bar Logos:** Renders crisp official Claude, OpenAI, and Gemini SVG logos alongside live percentages (`Used %` or `Left %`) in the macOS Menu Bar.
- **Claude + Duet Credit:** Queries Claude OAuth usage (`5h`, `7d`, `seven_day_breakdown`) with 429 caching/throttle, plus a **Claude Duet Credit** (`$500/week`) card with automatic `WKWebView` sync from `claude.ai/settings/usage` and manual quick edit.
- **Codex & ChatGPT Dots:** Tracks `chatgpt.com/backend-api/wham/usage` shared `5h`/`7d` windows, `GPT-6 Astra` availability, credits balance, banked resets, and **Dots Direct Free** status.
- **Gemini / Antigravity:** Runs `agy usage --json` in the background to display live `Gemini 5h` / `Weekly` and `3P (Claude & GPT)` quotas alongside 7-day prompt activity.
- **Liquid Motion Engine (`v2.9.0`)**: Pointer-tracking radial glass spotlight & specular rim highlight on hover cards, living Lissajous ambient mesh backdrop, directional slide tab transitions, luminous comet-tip arc gauges with urgent pulse, left-to-right spring wave charts, sonar advisory pulse dot, and tactile spring press physics (`0.0%` idle CPU when closed + `Accessibility Reduce Motion` support).
- **Menu Bar Pro, Hotkeys & Setup Diagnostics (`v2.8.0`)**: Dynamic Menu Bar styles (`Mono` / `Color` / `Color + Bar` micro-progress bars + Light/Dark Menu Bar auto-contrast), native Right-Click context menu, Global Hotkey (`⌥⇧U`), keyboard shortcuts (`⌘1–⌘4`, `⌘R`, `⌘,`, `⌘⇧C`), one-click Quota Summary copy, and a built-in **Connection Diagnostics** health sheet.
- **Minimal Glass UI & Settings Sheet (`v2.7.0`)**: Refined `.hudWindow` dark frosted vibrancy, `0.6pt` hairline specular card rims, capsule tab switcher, luminous pace-dot arc gauges, slim `6pt` shimmer progress meters, hover-scrub 7-day charts, **Auto / English / Thai** language switcher, **Settings Sheet** (custom Warning/Critical thresholds, `1m–10m` auto-refresh, hide unused AI providers), built-in **GitHub Releases Update Checker**, branded macOS quota alerts, Launch at Login, and `0.0%` idle CPU when closed.

---

## Download & Install / วิธีดาวน์โหลดและติดตั้ง

1. Download **`AI-Usage-v2.9.0-macOS.dmg`** (or `.zip`) from the [Releases](../../releases) page.
2. Open the `.dmg` and drag **`AI Usage.app`** into **`Applications`**.
3. **macOS Gatekeeper Note:** Because this community release is ad-hoc signed (without a paid Apple Developer ID notarization), if macOS warns that the app cannot be opened, run this once in Terminal:
   ```bash
   xattr -cr "/Applications/AI Usage.app"
   ```
4. Launch **AI Usage** from Applications — it lives cleanly in your top macOS Menu Bar.

---

## Supported Providers & How They Connect / การเชื่อมต่อบัญชี

| Provider | How it reads usage |
| :--- | :--- |
| **Claude** | Reads existing **Claude Code CLI** Keychain token (`Claude Code-credentials`) and falls back to Claude Desktop local cache. Click **Sync** inside the Duet card to sync `$500/wk` **Claude Duet Credit** from `claude.ai/settings/usage`. |
| **Codex & Dots** | Reads existing **Codex CLI** token (`~/.codex/auth.json`) and local session index (`~/.codex/session_index.jsonl`). |
| **Gemini / Antigravity** | Runs `agy usage --json` from **Antigravity CLI** and reads `~/.gemini/antigravity-cli/history.jsonl`. |

---

## Privacy / ความเป็นส่วนตัว
- **100% Local:** All API requests go directly from your Mac to Anthropic, OpenAI, or your local CLI tools. Zero telemetry, zero analytics, zero third-party servers.

---

## Build & Package from Source

Requires **macOS 14.0+** and **Swift 5.10+** (Xcode / Command Line Tools).

```bash
# Build, install, and launch into /Applications/AI Usage.app
chmod +x scripts/build-app.sh
./scripts/build-app.sh

# Package Universal .dmg, .zip, and SHA256SUMS.txt into dist/
chmod +x scripts/package-release.sh
./scripts/package-release.sh 2.9.0 13
```

## License
[MIT License](LICENSE)
