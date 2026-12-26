# SalahWidget

A modular, zero-dependency **Salah (Islamic Prayer Times)** desktop widget for [Quickshell](https://quickshell.org/) (Wayland / Hyprland).

Designed in **dual-mode**:
1. **Standalone Mode:** Run directly via `qs -p shell.qml` with Catppuccin Mocha defaults and zero external shell dependencies.
2. **Lucid Integration Mode:** Drop seamlessly into [Sn3akyy1/lucid](https://github.com/Sn3akyy1/lucid) (`~/.config/quickshell/`), inheriting Lucid's dynamic Material 3 theme tokens, per-card tone swatches, and Edit Mode widget picker.

## Preview
![SalahWidget Preview](assets/preview.png)

## Features
- **Prayer timings via [AlAdhan Prayer Times API](https://aladhan.com/prayer-times-api):** Displays `Fajr`, `Sunrise`, `Dhuhr`, `Asr`, `Maghrib`, and `Isha` with Hijri & Gregorian dates.
- **Privacy-friendly, location-free header:** Shows `"Prayer Times"` and the Hijri date without exposing your city on the card.
- **Automatic location detection:** Detects your city/country via IP (`ipapi.co`, falling back to `ip-api.com`), falls back to an approximate location from your system timezone (`Intl.DateTimeFormat().resolvedOptions().timeZone`) when offline, and lets you override it manually anytime.
- **Ahle Hadeeth / South Asian defaults:** Karachi calculation method (`1`) and Shafi/Standard early Asr (`0`), customizable in both modes.
- **Offline caching:** Persists the daily schedule at `~/.cache/quickshell/salah.json` for zero-flicker startup, date/query-aware invalidation, stale-cache fallback banner with Retry, and automatic midnight rollover refetch.
- **Live countdown engine:** Refreshes every 30s, handles post-Isha rollover to tomorrow's `Fajr`, formats `in Xh Ym` / `in Ym` / `Now`, dims passed rows, and highlights the next prayer.
- **Zero icon-font dependency:** The refresh button is drawn natively with `QtQuick.Shapes`.

## Requirements
- `quickshell` (`qs` 0.3+)
- `curl` (used for reliable HTTPS fetching)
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

Add the widget from Lucid's **Edit Mode** picker, or via IPC:
```bash
qs ipc call widgets add salah card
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
    cachePath: ""              // Empty = ~/.cache/quickshell/salah.json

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
- **Auto location** (toggle off to reveal **City** and **Country** text inputs)
- **Hours** (`Shell` / `12` / `24`)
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
