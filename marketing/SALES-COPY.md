# AI Usage v2.12.0 — Commercial Launch & Sales Kit

**Target Platforms:** Gumroad · Lemon Squeezy · Product Hunt · GitHub Sponsors · Thai Dev Communities (Facebook / Threads / X / TikTok)  
**Product URL:** https://nattaparteatneaten.github.io/ai-usage-menubar/  
**GitHub Repository:** https://github.com/NattapartEatneaten/ai-usage-menubar  
**One-Line Terminal Install:**
```bash
curl -fsSL https://raw.githubusercontent.com/NattapartEatneaten/ai-usage-menubar/main/install.sh | bash
```

---

## 1. Pricing & Positioning Strategy (Open Core / Supporter Model)

Because the repository is currently public open-source on GitHub (`MIT`/open source install + `.dmg`), structure paid listings honestly so buyers immediately see what they are paying for (convenience, signed/notarized `.dmg`, priority updates, preset packs, or supporter license) instead of feeling misled:

| Tier | Suggested Price | Positioning | What Buyers Receive |
| :--- | :--- | :--- | :--- |
| **Open Source (GitHub)** | **Free ($0)** | Community / Self-Service | Source code, Terminal `curl` installer, GitHub `.dmg` release |
| **Supporter / Pro Pack** | **$5 – $9 USD (฿179 – ฿299)** | One-Click Personal License | Direct `.dmg` installer download (Developer ID signed and notarized — **not available yet**, complete section 6 before selling this), all v2.x updates, custom notification threshold presets, priority bug/feature channel |
| **Indie / Team Kit** | **$19 USD (฿649)** | Multi-Mac & Dev Teams (up to 5 Macs) | Team rollout `.dmg` + config guide for engineering teams sharing Claude/Codex/Gemini workflows + priority support |

> **Recommended Launch Anchor (Thailand + Global):**  
> Launch on **Gumroad / Lemon Squeezy** at **$7 Early-Bird** (strike-through `$12`, Thai promo **฿199**), while keeping GitHub open-source as social proof & top-of-funnel traffic driver.

---

## 2. Gumroad / Lemon Squeezy Store Copy (English)

### Title
**AI Usage — Native macOS Menu Bar Quota Monitor (Claude, Codex & Dots, Gemini)**

### Short Tagline (under 120 chars)
Track Claude, ChatGPT Codex & Dots, and Gemini live from your macOS menu bar, with alerts before you hit a limit.

### Description

**Stop guessing when your AI coding limits will hit zero.**

If you juggle **Claude Code / Claude Pro**, **ChatGPT Codex & Dots**, and **Gemini / Antigravity** every day, switching between three browser tabs just to check your 5-hour or weekly quota breaks deep focus.

**AI Usage v2.12.0** sits silently in your macOS menu bar (about 35 MB of memory, native SwiftUI and AppKit, no Electron) and shows all three providers in one Liquid Glass window that follows Light and Dark Mode.

#### Key Features in v2.12.0
- **Tri-Provider Live Menu Bar:** View Claude, Codex & Dots, and Gemini usage percentages side-by-side directly in the macOS menu bar (`Used %` or `Left %`, All-3 or single-provider mode).
- **Overview:** See the 5-hour and weekly limits of all 3 providers at once, with a suggestion for which one to use next.
- **Honest Readings:** If a provider cannot be reached, the last reading is marked "Cached" with its time, or shown as "—" when there is no data.
- **Branded macOS Threshold Alerts:** Native notifications with provider-specific icons (`Claude`, `Codex`, `Gemini`). Click any banner to open the app directly on that provider's tab — plus a **Test Alert Bell Menu** to verify notifications anytime.
- **Claude Duet & Breakdown Tracking:** Track your `$500` Duet promotional credit balance, weekly split (`Claude Code` / `Chat` / `Cowork`), and 7-day prompt chart.
- **ChatGPT Codex & Dots Pool:** Monitor shared 5h/weekly Codex caps alongside `Direct Free` Dots status and `GPT-6 Astra` availability.
- **Gemini & Antigravity 3P Live CLI:** Reads local `agy usage --json` quotas, session history, and 7-day prompt velocity.
- **100% Local & Private:** Reads local OAuth tokens, Keychain credentials, and CLI stats directly on your Mac. Zero analytics servers, zero prompt logging.

#### Visual Media Gallery Order
1. `marketing/01-store-cover-16x9.png` — Main Store Hero Cover
2. `assets/demo.mp4` — 10-Second Walkthrough of Every Tab
3. `marketing/03-all-4-views-gallery.png` — All 4 Tabs Side-by-Side
4. `marketing/02-feature-alerts-card.png` — Alerts for Each Provider

#### System Requirements
- macOS 14.0 (Sonoma) or newer (Apple Silicon & Intel Universal binary)
- About 35 MB of memory when idle, native SwiftUI + AppKit

---

## 3. Gumroad / Store Copy (ภาษาไทย)

### ชื่อสินค้า
**AI Usage (macOS) — แอปเช็กโควตา Claude, Codex & Dots และ Gemini บน Menu Bar**

### คำโปรยสั้น
รู้ทันโควตา AI ทั้ง 3 ค่ายแบบเรียลไทม์บน Menu Bar ของ Mac พร้อมแจ้งเตือนแยกค่ายก่อนโควตาเต็ม

### รายละเอียดสินค้า

**เลิกเปิดเว็บสลับไปมาเพื่อเช็กว่า Claude / Codex / Gemini เหลือโควตาเท่าไร**

สำหรับสายเขียนโค้ดและทำงานด้วย AI ที่สลับใช้ทั้ง **Claude Code / Pro**, **ChatGPT Codex & Dots** และ **Gemini / Antigravity** ทุกวัน **AI Usage v2.12.0** รวมทุกโควตาทั้งรอบ 5 ชั่วโมง (5h) และรายสัปดาห์ (7d) มาไว้บน Menu Bar ของ macOS ในหน้าตา Liquid Glass สีสด รองรับทั้งโหมดสว่างและมืด เบาเครื่อง (ใช้ RAM ประมาณ 35 MB เขียนด้วย Native SwiftUI ไม่ใช้ Electron)

#### จุดเด่นในเวอร์ชัน v2.12.0
- **ดูครบ 3 ค่ายบน Menu Bar:** แสดงเปอร์เซ็นต์ Claude, Codex และ Gemini พร้อมกันบนแถบด้านบน หรือสลับเป็น `% ที่ใช้ไป / % ที่เหลือ` ได้ในคลิกเดียว
- **หน้าภาพรวม:** เห็นโควตา 5 ชั่วโมงและรายสัปดาห์ของทั้ง 3 ค่ายพร้อมกัน และแนะนำว่าควรสลับไปใช้ค่ายไหน
- **บอกชัดว่าข้อมูลสดหรือเก่า:** ถ้าดึงข้อมูลไม่ได้จะขึ้น "แคช" พร้อมเวลา หรือ "—" เมื่อไม่มีข้อมูล
- **แจ้งเตือน macOS แยกโลโก้ตามค่าย:** เมื่อค่ายไหนใกล้เต็ม แบนเนอร์แจ้งเตือนจะขึ้นโลโก้ของค่ายนั้นชัดเจน กดที่แจ้งเตือนแล้วเด้งเปิดแท็บของค่ายนั้นทันที พร้อมปุ่มกระดิ่งสำหรับทดสอบแจ้งเตือน
- **รองรับข้อมูลเชิงลึกครบ:**
  - **Claude:** วงเงิน Duet Credit (`$500`), สัดส่วนใช้งาน `Claude Code / Chat / Cowork` และกราฟ 7 วัน
  - **Codex & Dots:** สถานะ `Direct Free`, `GPT-6 Astra Ready`, เครดิต และจำนวนเซสชัน
  - **Gemini & Antigravity:** ดึงโควตาสดจาก `agy usage --json` พร้อมโควตา 3P และสถิติรายวัน
- **ปลอดภัย 100% บนเครื่องคุณ:** อ่านข้อมูลจาก local session/Keychain และ CLI บน Mac เท่านั้น ไม่ส่ง prompt หรือข้อมูลออกเซิร์ฟเวอร์ภายนอก

---

## 4. Product Hunt Launch Kit

- **Product Name:** AI Usage
- **Tagline (max 60 chars):** Track Claude, Codex & Gemini quotas in one macOS menu bar
- **Topics:** Artificial Intelligence, Developer Tools, Mac, Menu Bar Apps, Productivity
- **Gallery Media Order:**
  1. `marketing/01-store-cover-16x9.png`
  2. `marketing/03-all-4-views-gallery.png`
  3. `marketing/02-feature-alerts-card.png`
  4. `assets/demo.mp4` (or `assets/demo.gif`)
- **Thumbnail:** `marketing/04-social-square-1080.png`

### Maker First Comment
> Hey Product Hunt!
>
> I use Claude Code, ChatGPT Codex/Dots, and Gemini every day — and kept getting blindsided mid-task by hidden 5-hour or weekly rolling limits. Opening three separate Settings pages broke my flow.
>
> So I built **AI Usage**, a native SwiftUI macOS menu bar monitor (about 35 MB of memory) with a Liquid Glass interface in Light and Dark Mode:
> - Glanceable Menu Bar numbers (`42% | 27% | 12%`) and one overview of every limit
> - A suggestion for where to move heavy work when one provider runs low
> - Branded macOS notifications per provider (clicking an alert jumps directly to that provider's tab)
> - Tracks Claude Duet `$500` promo pool, ChatGPT Dots `Direct Free` status, and Antigravity 3P quotas
>
> Available free & open-source via `.dmg` or one-line Terminal install on GitHub:
> https://nattaparteatneaten.github.io/ai-usage-menubar/
>
> Feedback & feature requests welcome!

---

## 5. Social Launch Posts (Thai — Copy & Paste Ready)

### Post A: Facebook / LinkedIn / Blog (เล่าปัญหา + เห็นภาพครบ)
*แนบภาพ:* `marketing/03-all-4-views-gallery.png` + `assets/demo.mp4`

> ใครใช้ทั้ง Claude Code, ChatGPT Codex/Dots และ Gemini ทุกวันน่าจะเคยเจอปัญหาเดียวกัน:
> กำลังปั่นงานเพลินๆ อยู่ดีๆ โควตา 5 ชั่วโมงหรือรายสัปดาห์ตัดกลางอากาศ ต้องคอยเปิดเว็บสลับเช็ก 3 หน้าต่าง
>
> เลยทำ **AI Usage v2.12.0** แอป macOS Menu Bar หน้าตา Liquid Glass ไว้ดูครบทั้ง 3 ค่ายในหน้าต่างเดียวจบ:
> - ดูโควตาสดทั้งรอบ **5h / 7d** ของ **Claude + Duet ($500)**, **Codex & Dots** และ **Gemini / Antigravity**
> - แนะนำว่าควรสลับไปใช้ค่ายไหน เมื่อค่ายหนึ่งใกล้เต็ม
> - มี **Notification แยกโลโก้แต่ละค่าย** กดปุ๊บเด้งเปิดแท็บค่ายนั้นทันที
> - เขียนด้วย **Native SwiftUI 100%** ไม่ใช้ Electron กินแรมประมาณ 35 MB
>
> โหลดไปลองใช้ได้เลย (ฟรี + Open Source หรือโหลด `.dmg`):
> หน้าเว็บ & วิธีติดตั้ง: https://nattaparteatneaten.github.io/ai-usage-menubar/
>
> หรือรันคำสั่งเดียวใน Terminal บน Mac:
> `curl -fsSL https://raw.githubusercontent.com/NattapartEatneaten/ai-usage-menubar/main/install.sh | bash`

### Post B: X / Threads (สั้น กระชับ Viral Hook)
*แนบภาพ:* `marketing/04-social-square-1080.png` หรือ `assets/demo.mp4`

> ทำแอป macOS Menu Bar ไว้เช็กโควตา **Claude + Codex & Dots + Gemini** หน้าตา Liquid Glass (v2.12.0)
>
> - เห็น % ทั้ง 3 ค่ายบนบาร์ด้านบนเลย
> - แจ้งเตือนก่อนโควตาเต็ม ตั้งระดับเตือนเองได้
> - แจ้งเตือนแยกโลโก้ตามค่าย กดแล้วเปิดแท็บนั้นทันที
> - Native SwiftUI ใช้แรมประมาณ 35 MB
>
> โหลดฟรี (.dmg / 1-line CLI): https://nattaparteatneaten.github.io/ai-usage-menubar/

### Post C: TikTok / Reels Video Hook + Caption (สำหรับคลิป 10-12 วินาที)
*ใช้วิดีโอ:* `assets/demo.mp4` (9:16 vertical-friendly 4:5 studio framing)
- **Hook ข้อความบนจอ (0-3 วิ):** `เช็กโควตา Claude / Codex / Gemini ครบในแถบเดียว`
- **Voiceover สั้นกระชับ:** "ใครสลับใช้ทั้ง Claude, Codex แล้วก็ Gemini ทุกวัน ไม่ต้องเปิดเว็บเช็กให้เสียเวลา แอป AI Usage บน Mac รวมโควตารอบ 5 ชั่วโมง รายสัปดาห์ พร้อมแจ้งเตือนแยกค่ายบน Menu Bar ให้แล้ว ลิงก์โหลดอยู่หน้าโปรไฟล์ครับ"

---

## 6. Pre-Paid-Sale Readiness Checklist (สิ่งที่ควรทำก่อนเปิดขายแบบเสียเงินเต็มรูปแบบ)

ก่อนเปิดรับชำระเงินจริงสำหรับ `.dmg` แบบลูกค้าทั่วไปกดโหลดแล้วเปิดได้ทันทีโดยไม่ติด Gatekeeper warning:
1. **Apple Developer ID & Notarization (`$99/yr` Apple Developer Program):**
   - Sign `.app` และ `.dmg` ด้วย `Developer ID Application`
   - Run `xcrun notarytool submit dist/AI-Usage-v2.12.0-macOS.dmg --wait` + `xcrun stapler staple`
   - *ผลลัพธ์:* ผู้ใช้ที่ซื้อจาก Gumroad/Lemon Squeezy ดับเบิลคลิกเปิดได้เลย ไม่ขึ้นข้อความ *"Apple could not verify AI Usage is free of malware"*
2. **In-App Auto-Updater (Sparkle 2.x):**
   - เพิ่ม Sparkle feed (`appcast.xml`) เพื่อให้ลูกค้าที่ซื้อ `.dmg` กด Check for Updates แล้วติดตั้งได้เอง (ปัจจุบันแอปแจ้งเวอร์ชันใหม่และเปิดหน้าดาวน์โหลดให้เท่านั้น)
3. **Lemon Squeezy / Gumroad License Check (ทางเลือกถ้าต้องการ Pro-Only Build):**
   - ปัจจุบัน Repo เป็น Open Source แนะนำให้ใช้โมเดล **Open Core / Supporter** (แจกฟรีบน GitHub + ขาย Pro Pack / Early-Bird Signed Installer on Gumroad) ซึ่งถูกใจสาย Dev บน macOS ที่สุด
