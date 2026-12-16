# AI Usage (macOS Menu Bar App)

Native SwiftUI & AppKit macOS Menu Bar utility (`v2.4.0`) with a **Modern Liquid Glass** interface for tracking real-time AI subscription quotas across **Claude**, **Codex / ChatGPT Dots**, and **Gemini / Antigravity**.

## Features
- **Unified "All" Command Deck:** View 5-hour & weekly quotas across all three providers plus **Claude Duet** and **ChatGPT Dots** at a glance, with a **Smart Pace Advisor** recommending where to route heavy tasks.
- **Official Vector Menu Bar Logos:** Renders crisp official Claude, OpenAI, and Gemini SVG logos alongside live percentages (`Used %` or `Left %`) in the macOS Menu Bar.
- **Claude + Duet Credit:** Queries Claude OAuth usage (`5h`, `7d`, `seven_day_breakdown`) with 429 caching/throttle, plus a **Claude Duet Credit** (`$500/week`) card with automatic `WKWebView` sync from `claude.ai/settings/usage` and manual quick edit.
- **Codex & ChatGPT Dots:** Tracks `chatgpt.com/backend-api/wham/usage` shared `5h`/`7d` windows, `GPT-6 Astra` availability, credits balance, banked resets, and **Dots Direct Free** status.
- **Gemini / Antigravity:** Runs `agy usage --json` in the background to display live `Gemini 5h` / `Weekly` and `3P (Claude & GPT)` quotas alongside 7-day prompt activity.
- **Modern Liquid Glass & Zero Idle CPU:** Frosted `.ultraThinMaterial` cards with specular rim highlights, animated radial drafting-scale gauges, hover-scrub 7-day charts, macOS quota alerts (`85%` / `95%` / `Reset`), Launch at Login, and `0.0%` idle CPU when the popover is closed.

## Build & Install

Requires macOS 14+ and Swift 5.10+ (Xcode Command Line Tools).

```bash
chmod +x scripts/build-app.sh
./scripts/build-app.sh
```
