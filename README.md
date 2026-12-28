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

Native SwiftUI & AppKit macOS Menu Bar utility (`v2.12.0`) with a Liquid Glass interface for tracking real-time AI subscription quotas across **Claude**, **Codex / ChatGPT Dots**, and **Gemini / Antigravity**.

![AI Usage Showcase](assets/preview-showcase.png)

---

## Demo & Screenshots / ตัวอย่างการใช้งาน

*Shown with sample data. The app follows your macOS Light or Dark appearance.*

<p align="center">
  <img src="assets/demo.gif" alt="AI Usage Live Demo" width="380" />
</p>

- **Full HD Video (1080×1350 MP4 for social sharing):** [assets/demo.mp4](assets/demo.mp4)

| Overview | Claude & Duet | Codex & Dots | Gemini / Antigravity |
| :---: | :---: | :---: | :---: |
| ![Overview](assets/screenshot-overview.jpg) | ![Claude](assets/screenshot-claude.jpg) | ![Codex & Dots](assets/screenshot-codex.jpg) | ![Gemini](assets/screenshot-gemini.jpg) |

---

## Highlights / จุดเด่น
- **Unified Overview:** View 5-hour & weekly quotas across all three providers plus **Claude Duet** and **ChatGPT Dots** at a glance, with a **Smart Pace Advisor** recommending where to route heavy tasks.
- **Official Vector Menu Bar Logos:** Renders crisp official Claude, OpenAI, and Gemini SVG logos alongside live percentages (`Used %` or `Left %`) in the macOS Menu Bar.
- **Claude + Duet Credit:** Queries Claude OAuth usage (`5h`, `7d`, `seven_day_breakdown`) with 429 caching/throttle, plus a **Claude Duet Credit** (`$500/week`) card with automatic `WKWebView` sync from `claude.ai/settings/usage` and manual quick edit.
- **Codex & ChatGPT Dots:** Tracks `chatgpt.com/backend-api/wham/usage` shared `5h`/`7d` windows, `GPT-6 Astra` availability, credits balance, banked resets, and **Dots Direct Free** status.
- **Gemini / Antigravity:** Runs `agy usage --json` in the background to display live `Gemini 5h` / `Weekly` and `3P (Claude & GPT)` quotas alongside 7-day prompt activity.
- **Liquid Glass Design (`v2.12.0`)**: Real macOS Liquid Glass on macOS 26 and later, frosted glass on earlier versions, one vivid color per provider, and smooth spring animations. Follows Light and Dark Mode, Reduce Motion and Reduce Transparency.
- **Pace & Run-Out Forecast (`v2.11.0`)**: A mark on every bar shows how much of the window has passed, and the app tells you about when a limit will run out if that is before its reset. Choose Auto, 5 hours or Weekly for the menu bar number.
- **Weekly Limit in the Menu Bar (`v2.10.0`)**: Shows `W 96%` when the weekly limit is the one running out, with every figure in the tooltip, and offers to open the app when you start your Mac.
- **Reliability & Native Minimal UI (`v2.9.1`)**: Native macOS controls in Light and Dark Mode, clearly labelled cached readings that expire after 30 minutes, `—` instead of a misleading `0%` when a provider has no data, and quota alerts that re-arm after every reset.
- **Menu Bar Pro, Hotkeys & Setup Diagnostics (`v2.8.0`)**: Dynamic Menu Bar styles (`Mono` / `Color` / `Color + Bar` micro-progress bars + Light/Dark Menu Bar auto-contrast), native Right-Click context menu, Global Hotkey (`⌥⇧U`), keyboard shortcuts (`⌘1–⌘4`, `⌘R`, `⌘,`, `⌘⇧C`), one-click Quota Summary copy, and a built-in **Connection Diagnostics** health sheet.
- **Settings Sheet (`v2.7.0`)**: 7-day prompt charts, **Auto / English / Thai** language switcher, custom Warning/Critical thresholds, `1m–10m` auto-refresh, hiding of unused AI providers, built-in **GitHub Releases Update Checker**, branded macOS quota alerts, Launch at Login, and `0.0%` idle CPU when closed.

---

## Download & Install / วิธีดาวน์โหลดและติดตั้ง

1. Download **`AI-Usage-v2.12.0-macOS.dmg`** (or `.zip`) from the [Releases](../../releases) page.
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
| **Claude** | Reads existing **Claude Code CLI** Keychain token (`Claude Code-credentials`) through macOS `/usr/bin/security`, so updates do not trigger password prompts. When that login expires, the app has Claude Code (2.1.353 or later) renew it by running its `/usage` command, which uses no quota. A sign-in also has a maximum age; after that the app asks you to run `claude auth login`. It also falls back to Claude Desktop local cache. Click **Sync** inside the Duet card to sync `$500/wk` **Claude Duet Credit** from `claude.ai/settings/usage`. |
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
./scripts/package-release.sh 2.12.0 19
```

## License
[MIT License](LICENSE)
