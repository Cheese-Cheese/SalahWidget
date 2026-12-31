# SalahWidget

[![CI](https://github.com/Cheese-Cheese/SalahWidget/actions/workflows/ci.yml/badge.svg)](https://github.com/Cheese-Cheese/SalahWidget/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Cheese-Cheese/SalahWidget)](https://github.com/Cheese-Cheese/SalahWidget/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A modular, zero-dependency **Salah (Islamic Prayer Times)** desktop widget for [Quickshell](https://quickshell.org/) (Wayland / Hyprland).

Designed in **dual-mode**:
1. **Standalone Mode:** Run directly via `qs -p shell.qml` with Catppuccin Mocha defaults and zero external shell dependencies.
2. **Lucid Integration Mode:** Drop seamlessly into [Sn3akyy1/lucid](https://github.com/Sn3akyy1/lucid) (`~/.config/quickshell/`), inheriting Lucid's dynamic Material 3 theme tokens, per-card tone swatches, and Edit Mode widget picker.

## Preview
| Compact (`card`) | Masjid Jamat & Reminders (`jamat`) |
| :---: | :---: |
| ![SalahWidget Compact Card Preview](assets/preview.png) | ![SalahWidget Jamat Card Preview](assets/preview-jamat.png) |

| Minimal Capsule (`pill`) |
| :---: |
| ![SalahWidget Minimal Pill Preview](assets/preview-pill.png) |

## Features
- **Prayer timings via [AlAdhan Prayer Times API](https://aladhan.com/prayer-times-api):** Displays `Fajr`, `Sunrise`, `Dhuhr`, `Asr`, `Maghrib`, and `Isha` with Hijri & Gregorian dates.
- **Privacy-friendly, location-free header:** Shows `"Prayer Times"` and the Hijri date without exposing your city on the card.
- **Automatic location detection:** Detects your city/country via IP (`ipapi.co`, falling back to `ip-api.com`), falls back to an approximate location from your system timezone (`Intl.DateTimeFormat().resolvedOptions().timeZone`) when offline, and lets you override it manually anytime.
- **Ahle Hadeeth / South Asian defaults:** Karachi calculation method (`1`) and Shafi/Standard early Asr (`0`), customizable in both modes.
- **Offline caching:** Persists the daily schedule at `~/.cache/quickshell/salah.json` for zero-flicker startup, date/query-aware invalidation, stale-cache fallback banner with Retry, and automatic midnight rollover refetch.
- **Live countdown engine:** Refreshes every 30s, handles post-Isha rollover to tomorrow's `Fajr`, formats `in Xh Ym` / `in Ym` / `Now`, dims passed rows, and highlights the next prayer.
- **Extra API timings dropdown (`Extra timings`):** Always shows the 5 obligatory prayers; expand the **`Extra timings`** dropdown in the edit menu to independently toggle **`Sunrise`** (`showSunrise`), **`Imsak`** (`showImsak`), **`Sunset`** (`showSunset`), **`Midnight`** (`showMidnight`), **`First Third`** (`showFirstthird`), and **`Last Third`** (`showLastthird`).
- **Adjustable row count slider (`Visible rows`):** Slide from `1` up to the total number of enabled timing rows on `card` and `jamat` variants — the card resizes smoothly with scrolling when fewer rows are displayed than enabled.
- **Jumu'ah (Friday) support:** Automatically displays **`Jumu'ah`** instead of `Dhuhr` on Fridays (in the target location's timezone) with an optional **`Jumu'ah jamat`** override.
- **Hijri date offset (`-2` to `+2` days):** Adjusts the displayed Hijri date locally (including month/year boundaries) to match regional moon-sighting dates.
- **Minimal `pill` variant (`312×56` / `compactPill: true`):** Single-line capsule showing explicitly whether the upcoming time is a **`Start`** or **`Jamat`** time (e.g. `Isha Start • 7:17 PM` or `Isha Jamat • 8:00 PM`). Uses the collapsible **`Jamat timings`** dropdown — entering a jamat time for any salah automatically switches the pill to `Jamat` for that prayer.
- **Local masjid jamat times & reminders (`jamat` variant / `showJamat: true`):** Display your masjid's jamat (iqamah) times beside start times (click any jamat time inline **or** edit in Lucid's right-click menu). Supports both **12h & 24h input** (auto-detects AM/PM using the prayer and start time — e.g. `545` → `5:45 AM` for Fajr, `615` → `6:15 PM` for Maghrib, `1830` → `6:30 PM`), **auto-inserts `:`** while ignoring duplicate colons, and restricts input to digits and `:`. The hero countdown automatically switches to jamat time, with per-prayer pre-jamat reminders (`0` = off, `-1` to `-60` min before jamat) via **`−` / `+`**, `notify-send` alerts, and optional sound playback (auto-checks for `pw-play`, `paplay`, `canberra-gtk-play`, or `aplay`).
- **Zero icon-font dependency:** The refresh button is drawn natively with `QtQuick.Shapes`.

## Requirements
- `quickshell` (`qs` 0.3+)
- `curl` (used for reliable HTTPS fetching)
- `notify-send` / `libnotify` *(optional — required for desktop pre-jamat reminders)*
- `pw-play`, `paplay`, `canberra-gtk-play`, or `aplay` *(optional — checked automatically before playing reminder sounds)*
- `python3` (only for `./install.sh --lucid-install` / `--lucid-uninstall`)

## Installation

### 1. Clone the repository
```bash
git clone https://github.com/Cheese-Cheese/SalahWidget.git
cd SalahWidget
chmod +x install.sh
```

### 2A. Standalone Mode
Run directly from the cloned folder:
```bash
qs -p shell.qml
```
Or install it to `~/.config/quickshell-salah-widget/`:
```bash
./install.sh
qs -p ~/.config/quickshell-salah-widget/shell.qml
```

### 2B. Lucid Integration Mode
Register the widget inside `~/.config/quickshell/`:
```bash
./install.sh --lucid-install
```
This script:
- Copies the pure core to `~/.config/quickshell/lucidsalah/SalahWidget.qml`.
- Installs the thin `WidgetBody` adapter to `~/.config/quickshell/lucidwidgets/SalahWidget.qml`.
- Idempotently registers `salah` in `Widgets.qml` (catalogue), `WidgetGlyph.qml` (`nightlight` icon), `WidgetMenu.qml` (widened edit menu, badge fix, and manual City/Country text inputs), and `WidgetPanel.qml` (search keywords), saving `.salah.bak` backups before the first edit.

Add the widget from Lucid's **Edit Mode** picker (`Card`, `Jamat`, or `Pill`), or via IPC:
```bash
qs ipc call widgets add salah card   # compact 300×340
qs ipc call widgets add salah jamat  # masjid jamat + reminders 396×372
qs ipc call widgets add salah pill   # minimal capsule 312×56
```

To remove it from Lucid and restore the backed-up files:
```bash
./install.sh --lucid-uninstall
```

## Customization

### Standalone Mode (`SalahWidget.qml`)
```qml
SalahWidget {
    // Location & Calculation
    autoLocation: true         // Auto-detect via IP; falls back to system timezone if offline
    city: ""                   // Used when autoLocation is false (e.g. "Bengaluru")
    country: ""                // Used when autoLocation is false (e.g. "India")
    method: 1                  // 1 = Karachi, 2 = ISNA, 3 = MWL, 4 = Umm al-Qura, 5 = Egypt
    school: 0                  // 0 = Shafi/Standard (early Asr), 1 = Hanafi
    tune: "0,0,0,0,0,0,0,0,0"  // AlAdhan minute offsets (Imsak,Fajr,Sunrise,Dhuhr,Asr,Maghrib,Sunset,Isha,Midnight)

    // Display & Behavior
    use12Hour: true
    compactPill: false         // true = minimal 312×56 capsule
    maxVisibleRows: 0          // 0 = show all enabled rows; otherwise clamp 1..max
    showSunrise: true
    showImsak: false
    showSunset: false
    showMidnight: false
    showFirstthird: false
    showLastthird: false
    hijriOffset: 0             // -2..+2 days local moon-sighting offset
    enableJumuah: true         // Label Dhuhr as Jumu'ah on Fridays
    cachePath: ""              // Empty = ~/.cache/quickshell/salah.json

    // Local Masjid Jamat & Pre-Jamat Reminders
    showJamat: false           // true = expanded 396×372 layout with Jamat + -/+ reminder controls
    jamatTimes: ({ "Fajr": "05:45", "Dhuhr": "13:00", "Asr": "16:15", "Maghrib": "18:10", "Isha": "20:00" })
    reminderOffsets: ({ "Fajr": -10, "Dhuhr": 0, "Asr": -5, "Maghrib": 0, "Isha": 0 }) // -60..0 (0 = off)
    enableNotifications: true
    reminderSoundEnabled: false
    reminderSoundPath: ""      // Optional path (e.g. "~/adhan.ogg"); player presence is checked first

    // Theme Tokens (overridden automatically in Lucid mode)
    surfaceColor: "#1e1e2e"
    surfaceContainerColor: "#262637"
    primaryColor: "#89b4fa"
    fgPrimaryColor: "#11111b" // Named fgPrimaryColor because QML reserves on<Property> for handlers
    textColor: "#cdd6f4"
    subtextColor: "#a6adc8"
    borderColor: "#313244"
    fontFamily: "Sans"
    cornerRadius: 16
}
```

### Lucid Mode
Right-click the Salah card to change:
- **Colour** (Material 3 tone swatch)
- **Variant** (`Card`, `Jamat`, or `Pill`)
- **Auto location** (toggle off to reveal **City** and **Country** text inputs; `Tab`/`Shift+Tab` switches fields)
- **Jamat timings** (collapsible dropdown on `Jamat` and `Pill` — 12h/24h smart inputs with auto-colon, `Jumu'ah jamat` override, and **Reminder sound** + Test button; entering any jamat time automatically displays it as `Jamat` on the pill)
- **Extra timings** (collapsible dropdown on `Card` and `Jamat` — toggle `Sunrise`, `Imsak`, `Sunset`, `Midnight`, `First Third`, and `Last Third` independently)
- **Visible rows** (slider from `1` to total enabled rows on `Card` and `Jamat` — resizes height with scrolling)
- **Hours** (`Shell` / `12` / `24`)
- **Hijri date offset** (`-2` to `+2` days on `Card` and `Jamat`)
- **Calculation** (`Karachi` / `ISNA` / `MWL` / `Umm al-Qura` / `Egypt`)
- **Asr juristic** (`Standard` / `Hanafi`)

You can also update any option via IPC (find `<uid>` with `qs ipc call widgets list`):
```bash
qs ipc call widgets set <uid> autoLocation false
qs ipc call widgets set <uid> city "London"
qs ipc call widgets set <uid> country "United Kingdom"
qs ipc call widgets set <uid> tune "0,0,0,0,0,1,0,0,0"
```

## Cache Format
Stored at `~/.cache/quickshell/salah.json`:
```json
{
  "dateKey": "2026-12-26",
  "queryKey": "auto|1|0|0,0,0,0,0,0,0,0,0",
  "timings": {
    "Fajr": "05:23",
    "Sunrise": "06:39",
    "Dhuhr": "12:20",
    "Asr": "15:36",
    "Maghrib": "18:01",
    "Isha": "19:17"
  },
  "hijriDate": "17 Rajab 1448 AH",
  "gregorianDate": "26 Dec 2026",
  "detectedCity": "Bengaluru",
  "detectedCountry": "India",
  "locationSource": "ip"
}
```
Delete this file (or click the refresh button on the widget) to force a fresh lookup.

> **Note on timezone fallback:** Falling back to your system timezone (`Asia/Kolkata`, `America/Chicago`, etc.) is only used as a last resort when IP detection fails offline and no manual city is set, because a single timezone can span large regions where prayer times differ significantly.

## File Structure
```text
SalahWidget/
├── SalahWidget.qml         # Pure, decoupled QML widget (UI, API, cache, countdown)
├── shell.qml               # Standalone PanelWindow wrapper (`qs -p shell.qml`)
├── lucid/
│   └── SalahWidget.qml     # Thin WidgetBody adapter for Lucid integration
├── install.sh              # Standalone & `--lucid-install` / `--lucid-uninstall` installer
└── README.md
```

## Compatibility
- **Compositors:**
  - **Standalone Mode:** Any Wayland compositor supporting `wlr-layer-shell` (e.g., Hyprland, Sway, Niri, River, Wayfire). Not compatible with X11 or GNOME Wayland.
  - **Lucid Mode:** Hyprland (required by Lucid).
- **Distros:** Universal - works on any Linux distribution (with Quickshell `0.3+` and `curl`).

## API
This widget uses the [AlAdhan Prayer Times API](https://aladhan.com/prayer-times-api) for accurate prayer time calculations.

## Contributing
Found a bug? Open an issue or submit a pull request!

## Author
Created by [Cheese-Cheese](https://github.com/Cheese-Cheese)

## License
[MIT](LICENSE)
