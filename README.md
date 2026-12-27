# Antigravity Usage — KDE Plasma 6 Widget

A lightweight KDE Plasma 6 taskbar and system tray widget (Plasmoid) that monitors your Google Antigravity (`agy`) account quota and renders usage bars in the terminal style of `/usage` in the `agy` CLI.

```text
└ Models & Quota                                  [↻] [▲]
Updated 2m ago · checks every 5m

GEMINI MODELS
  Weekly Limit Remaining                  Resets in 6d 5h
  [██████████████████████████░░░]  90.70%
  Five Hour Limit Remaining               Resets in 4h 51m
  [████████████████████████████░]  96.99%

CLAUDE AND GPT MODELS
  Weekly Limit Remaining                       Full quota
  [█████████████████████████████] 100.00%
  Five Hour Limit Remaining                    Full quota
  [█████████████████████████████] 100.00%
```

---

## What's New in v1.1.0

- **Default CLI Bar Style:** Added a smooth, continuous **Default CLI bar (`[████░░]`)** with a subtle horizontal gradient and smooth animation—now the top option and default alongside **Segmented CLI blocks (`[█ █ ░ ░]`)** and **Unicode terminal glyphs (`█` / `░`)**.
- **Area-Proportional Usage Fill:** Replaced linear width clipping with dynamic per-icon ink-area sampling (plus a precomputed 64-column CDF for `antigravity.svg`) so both high (`85%–98%`) and low (`2%–15%`) percentages remain clearly visible on any icon shape.
- **One-Click Terminal Launch:** Added a monochrome Antigravity icon button in the top-right corner of the popup header (to the right of Refresh) and **Open agy in Terminal** in the taskbar right-click menu to launch an interactive `agy` session in your KDE default terminal.
- **Offline Detection & Auto-Reconnect:** Detects loss of internet access via Plasma's `NetworkStatus` (with `nmcli`/reachability fallback), pauses automatic `agy usage` polling until internet returns, grays out the taskbar icon with a KDE Wi-Fi–style bottom-right red `×` emblem, prominently flags outdated cached stats with the last-updated time in **bold**, and automatically refreshes once reconnected.
- **Adaptive Popup Sizing & Scroll Polish:** Automatically sizes the popup to encase the first two bars when descriptions are shown, fits tightly around all bars with zero dead space when descriptions are off, and permanently removes the unused horizontal scrollbar.
- **GitHub Issue Reporting:** Wired `BugReportUrl` in `metadata.json` so Plasma's **About** tab links directly to GitHub Issues.

---

## Features

### Clickable Taskbar & System Tray Icon
- **Dual-Layer Area-Proportional Usage Fill (Default):** The taskbar icon drains from right to left proportionally to the actual visible ink area of whichever icon is selected (rather than linearly across width), keeping both high (`85%–98%`) and low (`2%–15%`) percentages clearly visible. On the monochrome Antigravity icon, remaining fill tints amber (`< 50%`) or red (`< 20%`) when quota runs low.
- **Optional Mini Usage Bar & `%` Badge:** Independently toggle a subtle status bar beneath the icon and/or a compact, system-accent-colored `%` badge in the bottom-right corner.
- **Independent Quota Targeting:** **Usage fill**, **Usage bar**, and **Usage badge** each include a dropdown to track either the **Lowest percentage** (default) or any individual quota bucket returned by `agy usage` (e.g., *Gemini Models — Five Hour Limit Remaining*, *Gemini Models — Weekly Limit Remaining*, *Claude and GPT models*, etc.).
- **Customizable Icon & Scaling:** Pick any system icon (or reset to the default Antigravity icon, with a bundled SVG fallback), auto-scale to panel thickness, or set a manual scale (`50%–200%`).
- **Offline Taskbar State:** While disconnected from the internet, the taskbar icon grays out and displays a bottom-right red `×` emblem matching KDE's default Wi-Fi plasmoid (hiding the `%` badge and muting the optional mini bar until reconnected).
- **Panel & System Tray Support:** Works directly on horizontal/vertical Plasma panels or inside the System Tray (`X-Plasma-NotificationArea`).

### `/usage` CLI-Style Popup
- **Faithful CLI Visuals:** `└ Models & Quota` header, animated braille fetch spinner (`⠋ Fetching usage...`), last-updated age with current check interval (`Updated 2m ago · checks every 5m`), and exact `agy` CLI color thresholds (`≥ 50%` green, `20–50%` amber, `< 20%` red).
- **Bar & Precision Options:** Switch between the **Default CLI bar (`[████░░]`)**, **Segmented CLI blocks (`[█ █ ░ ░]`)**, and **Unicode terminal glyphs (`█` / `░`)**, and choose `0`, `1`, `2` (default), or `3` decimal places (`91%`, `90.7%`, `90.70%`, `90.700%`).
- **Adaptive Height & Clean Scrolling:** Encases the first group (first two bars + descriptions) when descriptions are enabled with smooth vertical scrolling to the rest, or fits tightly around all bars with zero dead space when descriptions are off. Horizontal scrolling is permanently disabled.
- **Prominent Outdated Banner When Offline:** Displays an offline warning banner and header notice highlighting that usage stats are outdated with the **last updated time in bold**, muting cached cards until fresh data loads.
- **Live Reset Countdowns & Group Details:** Shows live reset countdowns (`Resets in 6d 5h`, `Resets in 4h 51m`, `Full quota`, or `Quota exhausted`) along with optional model lists and quota descriptions.
- **One-Click Terminal Launch:** Includes a monochrome Antigravity icon button in the top-right corner of the popup header (to the right of Refresh) and **Open agy in Terminal** in the taskbar right-click menu that opens your KDE default terminal directly into an interactive `agy` session.

### Fast & Non-Blocking
- **Async Execution:** Runs `agy usage --json` in the background via Plasma's executable `DataSource` (automatically including `~/.local/bin` in `PATH`, with plain-text `agy usage` fallback and a 45-second timeout guard).
- **Instant Popup via Caching:** Persists the latest successful snapshot so clicking the taskbar icon immediately renders your quota bars while fresh data loads in the background.
- **Offline Awareness & Auto-Reconnect:** Uses `org.kde.plasma.networkmanagement` (`NetworkStatus`) with an `nmcli`/reachability fallback to pause automatic `agy usage` checks while offline and automatically refresh as soon as internet connectivity is restored.

---

## Interactions

| Action | Behavior |
| --- | --- |
| **Left-click** | Open or close the quota popup (triggers a background refresh if online and stale) |
| **Middle-click** | Immediately refresh `agy usage` (or re-check connectivity when offline) |
| **Hover** | Show a multi-line tooltip summarizing remaining quotas (or offline/outdated status) |
| **Right-click** | Access **Refresh Usage**, **Open agy in Terminal**, and **Configure Antigravity Usage…** |

---

## Settings Overview

Settings are organized into three sections, with a **Defaults** button to the left of **OK** in the dialog footer to restore all defaults at once:

- **Icon Appearance**
  - **Icon:** Choose any theme/custom icon or reset to `antigravity`
  - **Icon sizing / Icon scale:** Auto-scale to taskbar or manually scale (`50%–200%`)
  - **Usage fill** *(default: on)* + **Fill source** *(default: Lowest percentage)*
  - **Usage bar** *(default: off)* + **Bar source** *(default: Lowest percentage)*
  - **Usage badge** *(default: off)* + **Badge source** *(default: Lowest percentage)*
- **Popup Appearance**
  - **Bar style:** Default CLI bar (`[████░░]`) *(default)*, Segmented CLI blocks (`[█ █ ░ ░]`), or Unicode terminal glyphs (`█` / `░`)
  - **Decimal places:** `0`, `1`, `2` *(default)*, or `3`
  - **Descriptions:** Toggle model group and reset descriptions
- **Update Interval**
  - **Update check interval:** `1 minute`, `5 minutes` *(default)*, `10 minutes`, `15 minutes`, `30 minutes`, `1 hour (60 minutes)`, or **Custom** (`1–1440` minutes)

---

## Requirements

- **KDE Plasma 6.0+** (Qt 6 / Kirigami 6 / `plasma5support` executable engine)
- **Antigravity CLI (`agy`)** installed (e.g. `~/.local/bin/agy`) and authenticated
- *(Optional)* `plasma-nm` (`org.kde.plasma.networkmanagement`) for instant NetworkManager offline detection (falls back automatically to `nmcli` / `curl`)

---

## Installation

### From Source

```bash
git clone https://github.com/isg64/Antigravity-Usage-Plasmoid.git
kpackagetool6 -t Plasma/Applet -i ./Antigravity-Usage-Plasmoid
```

### From a `.plasmoid` Release Archive

```bash
kpackagetool6 -t Plasma/Applet -i antigravity-usage.plasmoid
```

### Updating an Existing Installation

```bash
kpackagetool6 -t Plasma/Applet -u ./Antigravity-Usage-Plasmoid
systemctl --user restart plasma-plasmashell.service
```

### Adding to Your Taskbar

1. Right-click your KDE panel (taskbar) and select **Add or Manage Widgets…**
2. Search for **Antigravity Usage** and click or drag it onto your panel.

*(To uninstall: `kpackagetool6 -t Plasma/Applet -r com.antigravity.usage`)*

---

## Project Structure

```text
Antigravity-Usage-Plasmoid/
├── metadata.json                        # Plasma 6 applet metadata (com.antigravity.usage)
├── README.md
└── contents/
    ├── config/
    │   ├── config.qml                   # Settings categories
    │   └── main.xml                     # KConfig schema and default values
    └── ui/
        ├── icons/
        │   ├── antigravity.svg          # Bundled monochrome Antigravity SVG icon
        │   └── offline-x.svg            # Breeze-style bottom-right offline "×" emblem
        ├── main.qml                     # Applet state, polling, offline detection, terminal launch
        ├── CompactRepresentation.qml    # Taskbar icon (ink-area drain, mini bar, badge, offline state)
        ├── FullRepresentation.qml       # Adaptive CLI-styled Models & Quota popup
        ├── CliQuotaBar.qml              # Default smooth, segmented block & Unicode quota bars
        ├── CommandRunner.qml            # Async executable runner with watchdog timeout
        ├── configGeneral.qml            # Settings dialog UI & footer Defaults button
        └── logic.js                     # agy usage parser, ink CDF math, offline & terminal helpers
```

---

## License

MIT
