import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io

Item {
    id: root

    // Location & Calculation Settings (Defaults: Ahle Hadeeth / South Asian methodology)
    property bool autoLocation: true        // Auto-detect via IP; falls back to system timezone if offline
    property string city: ""                // Manual override when autoLocation is false (or left blank for auto)
    property string country: ""             // Manual override when autoLocation is false (or left blank for auto)
    property int method: 1                  // 1 = University of Islamic Sciences, Karachi
    property int school: 0                  // 0 = Shafi/Standard (early Asr shadow length)
    property string tune: "0,0,0,0,0,0,0,0,0" // Optional AlAdhan minute offsets

    // Display & Behavior
    property bool use12Hour: true
    property bool compactPill: false        // Single-line minimal pill mode (312×56)
    property int maxVisibleRows: 0          // 0 = show all visible rows; otherwise clamp 1..visibleScheduleKeys.length
    property bool showSunrise: true         // Show Sunrise row (default on)
    property bool showImsak: false          // Show Imsak (pre-Fajr)
    property bool showSunset: false         // Show Sunset
    property bool showMidnight: false       // Show Islamic Midnight
    property bool showFirstthird: false     // Show First Third of night
    property bool showLastthird: false      // Show Last Third of night
    property int hijriOffset: 0             // Manual Hijri date offset in days (-2..+2)
    property bool enableJumuah: true        // Display Dhuhr as Jumu'ah on Fridays (target location timezone)
    property string cachePath: ""           // Defaults to ~/.cache/quickshell/salah.json if empty
    property bool liveFetch: true           // Set false in preview tiles or secondary outputs
    property bool drawBackground: true      // Set false when embedded in an outer shell card

    // Local Masjid Jamat (Iqamah) & Pre-Jamat Reminders
    property bool showJamat: false
    property var jamatTimes: ({
        "Fajr": "",
        "Dhuhr": "",
        "Jumuah": "",
        "Asr": "",
        "Maghrib": "",
        "Isha": ""
    })
    // Offset in minutes relative to jamat: 0 = off, negative = minutes BEFORE jamat (clamped -60..0)
    property var reminderOffsets: ({
        "Fajr": 0,
        "Dhuhr": 0,
        "Asr": 0,
        "Maghrib": 0,
        "Isha": 0
    })
    property bool enableNotifications: true
    property bool reminderSoundEnabled: false
    property string reminderSoundPath: ""   // Optional path to audio file (e.g. ~/.local/share/sounds/adhan.ogg)
    property bool persistLocalPrefs: true   // Disabled by host adapters (e.g. Lucid) that persist via widgets.json
    property string prefsCachePath: ""      // Defaults to ~/.cache/quickshell/salah-prefs.json if empty
    property var fallbackJamatTimes: null   // Optional sample jamat times for preview tiles

    // Emitted when user modifies jamat/reminder on the card so host wrappers can persist changes
    signal jamatTimeChanged(string prayer, string hhmm)
    signal reminderOffsetChanged(string prayer, int offset)
    signal editStarted()
    signal editEnded()

    // Theme & Styling Tokens (Standalone Catppuccin Mocha defaults; overridden by host bindings)
    property color surfaceColor: "#1e1e2e"
    property color surfaceContainerColor: "#262637"
    property color primaryColor: "#89b4fa"
    // Note: named `fgPrimaryColor` rather than `onPrimaryColor` because QML reserves `on<Property>` for handlers.
    property color fgPrimaryColor: "#11111b"
    property color textColor: "#cdd6f4"
    property color subtextColor: "#a6adc8"
    property color borderColor: "#313244"
    property string fontFamily: "Sans"
    property real cornerRadius: 16

    // Optional sample data (used only when liveFetch is false and no cache is present)
    property var fallbackTimings: null
    property string fallbackHijriDate: ""

    // Read-only state exposed for host wrappers / diagnostics
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string resolvedCachePath: root.cachePath !== ""
        ? root.cachePath
        : root.homeDir + "/.cache/quickshell/salah.json"
    readonly property string resolvedCacheDir: {
        const idx = root.resolvedCachePath.lastIndexOf("/");
        return idx > 0 ? root.resolvedCachePath.slice(0, idx) : ".";
    }
    readonly property string resolvedPrefsPath: root.prefsCachePath !== ""
        ? root.prefsCachePath
        : root.homeDir + "/.cache/quickshell/salah-prefs.json"
    readonly property string resolvedPrefsDir: {
        const idx = root.resolvedPrefsPath.lastIndexOf("/");
        return idx > 0 ? root.resolvedPrefsPath.slice(0, idx) : ".";
    }

    // Active query identity for cache validation
    readonly property string modeKey: root.autoLocation
        ? "auto"
        : ("manual:" + root.city.trim() + "|" + root.country.trim())
    readonly property string queryKey: root.modeKey + "|" + root.method + "|" + root.school + "|" + root.tune.trim()

    readonly property var scheduleKeys: ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"]
    readonly property var allTimingKeys: ["Imsak", "Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Sunset", "Isha", "Midnight", "Firstthird", "Lastthird"]
    readonly property var obligatoryKeys: ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
    readonly property var hijriMonths: [
        "Muharram", "Safar", "Rabi' al-Awwal", "Rabi' al-Thani",
        "Jumada al-Ula", "Jumada al-Akhirah", "Rajab", "Sha'ban",
        "Ramadan", "Shawwal", "Dhu al-Qi'dah", "Dhu al-Hijjah"
    ]
    readonly property var visibleScheduleKeys: {
        const list = [];
        if (root.showImsak)
            list.push("Imsak");
        list.push("Fajr");
        if (root.showSunrise)
            list.push("Sunrise");
        list.push("Dhuhr", "Asr", "Maghrib");
        if (root.showSunset)
            list.push("Sunset");
        list.push("Isha");
        if (root.showMidnight)
            list.push("Midnight");
        if (root.showFirstthird)
            list.push("Firstthird");
        if (root.showLastthird)
            list.push("Lastthird");
        return list;
    }

    // Common IANA timezone -> approximate [city, country] fallback (used ONLY if IP detection fails offline)
    readonly property var timezoneMap: ({
        "Asia/Kolkata": ["Kolkata", "India"],
        "Asia/Calcutta": ["Kolkata", "India"],
        "Asia/Karachi": ["Karachi", "Pakistan"],
        "Asia/Dhaka": ["Dhaka", "Bangladesh"],
        "Asia/Colombo": ["Colombo", "Sri Lanka"],
        "Asia/Kathmandu": ["Kathmandu", "Nepal"],
        "Asia/Riyadh": ["Riyadh", "Saudi Arabia"],
        "Asia/Dubai": ["Dubai", "United Arab Emirates"],
        "Asia/Muscat": ["Muscat", "Oman"],
        "Asia/Qatar": ["Doha", "Qatar"],
        "Asia/Kuwait": ["Kuwait City", "Kuwait"],
        "Asia/Bahrain": ["Manama", "Bahrain"],
        "Asia/Baghdad": ["Baghdad", "Iraq"],
        "Asia/Tehran": ["Tehran", "Iran"],
        "Asia/Amman": ["Amman", "Jordan"],
        "Asia/Jerusalem": ["Jerusalem", "Palestine"],
        "Asia/Jakarta": ["Jakarta", "Indonesia"],
        "Asia/Makassar": ["Makassar", "Indonesia"],
        "Asia/Kuala_Lumpur": ["Kuala Lumpur", "Malaysia"],
        "Asia/Singapore": ["Singapore", "Singapore"],
        "Asia/Brunei": ["Bandar Seri Begawan", "Brunei"],
        "Asia/Manila": ["Manila", "Philippines"],
        "Asia/Bangkok": ["Bangkok", "Thailand"],
        "Asia/Tokyo": ["Tokyo", "Japan"],
        "Asia/Seoul": ["Seoul", "South Korea"],
        "Asia/Shanghai": ["Shanghai", "China"],
        "Europe/London": ["London", "United Kingdom"],
        "Europe/Dublin": ["Dublin", "Ireland"],
        "Europe/Paris": ["Paris", "France"],
        "Europe/Berlin": ["Berlin", "Germany"],
        "Europe/Amsterdam": ["Amsterdam", "Netherlands"],
        "Europe/Brussels": ["Brussels", "Belgium"],
        "Europe/Madrid": ["Madrid", "Spain"],
        "Europe/Rome": ["Rome", "Italy"],
        "Europe/Zurich": ["Zurich", "Switzerland"],
        "Europe/Vienna": ["Vienna", "Austria"],
        "Europe/Stockholm": ["Stockholm", "Sweden"],
        "Europe/Oslo": ["Oslo", "Norway"],
        "Europe/Copenhagen": ["Copenhagen", "Denmark"],
        "Europe/Istanbul": ["Istanbul", "Turkey"],
        "Europe/Moscow": ["Moscow", "Russia"],
        "Africa/Cairo": ["Cairo", "Egypt"],
        "Africa/Casablanca": ["Casablanca", "Morocco"],
        "Africa/Algiers": ["Algiers", "Algeria"],
        "Africa/Tunis": ["Tunis", "Tunisia"],
        "Africa/Lagos": ["Lagos", "Nigeria"],
        "Africa/Nairobi": ["Nairobi", "Kenya"],
        "Africa/Johannesburg": ["Johannesburg", "South Africa"],
        "America/New_York": ["New York", "United States"],
        "America/Chicago": ["Chicago", "United States"],
        "America/Denver": ["Denver", "United States"],
        "America/Los_Angeles": ["Los Angeles", "United States"],
        "America/Toronto": ["Toronto", "Canada"],
        "America/Vancouver": ["Vancouver", "Canada"],
        "America/Sao_Paulo": ["Sao Paulo", "Brazil"],
        "Australia/Sydney": ["Sydney", "Australia"],
        "Australia/Melbourne": ["Melbourne", "Australia"],
        "Pacific/Auckland": ["Auckland", "New Zealand"]
    })

    property date now: new Date()
    property string todayKey: root.localDateKey(root.now, root.locationOffsetMin, root.hasLocationOffset)
    property string cachedDateKey: ""
    property string cachedQueryKey: ""
    property string detectedCity: ""
    property string detectedCountry: ""
    property string locationTimezone: ""    // IANA timezone from AlAdhan meta.timezone
    property int locationOffsetMin: 0       // Minutes east of UTC (e.g. 0 for GMT, 330 for IST, -300 for EST)
    property bool hasLocationOffset: false
    property string locationSource: ""      // "manual" | "ip" | "timezone"
    property var timings: null
    property string hijriDate: ""
    property var hijriRaw: null             // { day, month, monthEn, year } for local Hijri offset adjustment
    property string gregorianDate: ""
    property bool fetching: false
    property bool cacheLoaded: false
    property string errorText: ""
    property bool _pendingWrite: false
    property string _pendingPayload: ""
    property bool _pendingPrefsWrite: false
    property string _pendingPrefsPayload: ""
    property bool _prefsLoaded: false
    property bool _initialized: false
    property real _spinAngle: 0
    property string editingPrayer: ""
    property var _firedReminders: ({})
    property bool hasNotifySend: false
    property string detectedSoundPlayer: ""
    property bool toolCheckDone: false

    readonly property string soundStatusText: {
        if (!root.toolCheckDone)
            return "Checking audio player...";
        if (root.detectedSoundPlayer === "")
            return "No audio player found (install pipewire or pulseaudio-utils)";
        if (root.reminderSoundPath.trim() !== "")
            return "Using " + root.detectedSoundPlayer;
        if (root.detectedSoundPlayer === "canberra-gtk-play")
            return "Using canberra-gtk-play (system bell)";
        return "Using " + root.detectedSoundPlayer + " (default bell)";
    }

    readonly property bool hasTimings: root.timings !== null && typeof root.timings.Fajr === "string"
    readonly property bool cacheMatchesToday: root.hasTimings && root.locationTimezone !== "" && root.cachedDateKey === root.todayKey && root.cachedQueryKey === root.queryKey
    readonly property bool showingStale: root.liveFetch && root.hasTimings && !root.cacheMatchesToday && root.errorText !== ""

    readonly property bool isFriday: root.isFridayInZone(root.now, root.locationOffsetMin, root.hasLocationOffset)
    readonly property string displayedHijriDate: {
        if (root.hijriRaw && typeof root.hijriRaw.day === "number")
            return root.adjustHijriDate(root.hijriRaw, root.hijriOffset);
        return root.hijriDate;
    }

    // Next-prayer calculation derived from current minute-of-day in the target location's timezone
    readonly property var nextInfo: root.computeNextPrayer(
        root.timings,
        root.now,
        root.locationOffsetMin,
        root.hasLocationOffset,
        root.jamatTimes,
        root.showJamat,
        root.isFriday && root.enableJumuah
    )
    readonly property string nextPrayerName: root.nextInfo.name
    readonly property string nextPrayerDisplayName: root.displayPrayerName(root.nextPrayerName)
    readonly property string nextPrayerTime: root.nextInfo.time
    readonly property bool nextIsJamat: root.nextInfo.isJamat === true
    readonly property int nextPrayerDiff: root.nextInfo.diff
    readonly property bool nextIsTomorrow: root.nextInfo.tomorrow
    readonly property string countdownText: root.formatCountdown(root.nextPrayerDiff)

    readonly property int shownRowCount: root.maxVisibleRows > 0
        ? Math.min(root.visibleScheduleKeys.length, Math.max(1, root.maxVisibleRows))
        : root.visibleScheduleKeys.length
    readonly property real rowHeight: root.showJamat ? (root.showingStale ? 25 : 30) : (root.showingStale ? 24 : 29)
    readonly property real scheduleHeight: root.shownRowCount > 0
        ? root.shownRowCount * root.rowHeight + (root.shownRowCount - 1) * 3
        : 0
    readonly property real computedHeight: root.compactPill
        ? 56
        : (146 + (root.showingStale ? 32 : 0) + (root.showJamat ? 24 : 0) + root.scheduleHeight + (root.showJamat ? 7 : 5))

    implicitWidth: root.compactPill ? 312 : (root.showJamat ? 396 : 300)
    implicitHeight: root.computedHeight

    function isObligatory(key) {
        return root.obligatoryKeys.indexOf(key) >= 0;
    }

    function isFridayInZone(d, offsetMin, hasOffset) {
        if (hasOffset) {
            const s = new Date(d.getTime() + offsetMin * 60000);
            return s.getUTCDay() === 5;
        }
        return d.getDay() === 5;
    }

    function displayPrayerName(key) {
        if (key === "Dhuhr" && root.enableJumuah && root.isFriday)
            return "Jumu'ah";
        if (key === "Firstthird")
            return "First Third";
        if (key === "Lastthird")
            return "Last Third";
        return key;
    }

    function adjustHijriDate(rawObj, offsetDays) {
        if (!rawObj || typeof rawObj.day !== "number" || typeof rawObj.month !== "number" || typeof rawObj.year !== "number")
            return "";
        const off = Math.max(-2, Math.min(2, Math.round(Number(offsetDays) || 0)));
        let day = rawObj.day + off;
        let month = rawObj.month; // 1..12
        let year = rawObj.year;
        const monthLen = (m) => (m % 2 === 1 ? 30 : 29);

        while (day > monthLen(month)) {
            day -= monthLen(month);
            month += 1;
            if (month > 12) {
                month = 1;
                year += 1;
            }
        }
        while (day < 1) {
            month -= 1;
            if (month < 1) {
                month = 12;
                year -= 1;
            }
            day += monthLen(month);
        }
        const mName = (off === 0 && rawObj.monthEn) ? rawObj.monthEn : (root.hijriMonths[month - 1] || rawObj.monthEn || "");
        return day + " " + mName + " " + year + " AH";
    }

    function localDateKey(d, offsetMin, hasOffset) {
        if (hasOffset) {
            const s = new Date(d.getTime() + offsetMin * 60000);
            const y = s.getUTCFullYear();
            const m = String(s.getUTCMonth() + 1).padStart(2, "0");
            const day = String(s.getUTCDate()).padStart(2, "0");
            return y + "-" + m + "-" + day;
        }
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, "0");
        const day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    function nowMinutesInZone(d, offsetMin, hasOffset) {
        if (hasOffset) {
            const s = new Date(d.getTime() + offsetMin * 60000);
            return s.getUTCHours() * 60 + s.getUTCMinutes();
        }
        return d.getHours() * 60 + d.getMinutes();
    }

    function parseOffsetMinutes(raw) {
        const m = /^([+-])(\d{2})(\d{2})$/.exec(String(raw || "").trim());
        if (!m)
            return null;
        return (m[1] === "-" ? -1 : 1) * (parseInt(m[2], 10) * 60 + parseInt(m[3], 10));
    }

    function refreshZoneOffset(tz) {
        const clean = String(tz || "").trim().replace(/[^A-Za-z0-9_+\-\/]/g, "");
        if (clean === "") {
            root.hasLocationOffset = false;
            return;
        }
        tzProc.targetZone = clean;
        tzProc.running = false;
        tzProc.command = ["env", "TZ=" + clean, "date", "+%z"];
        tzProc.running = true;
    }

    function stripTimeSuffix(raw) {
        if (raw === undefined || raw === null)
            return "";
        const m = String(raw).trim().match(/^(\d{1,2}):(\d{2})/);
        if (!m)
            return "";
        return String(parseInt(m[1], 10)).padStart(2, "0") + ":" + m[2];
    }

    function toMinutes(hhmm) {
        if (!hhmm)
            return -1;
        const parts = String(hhmm).split(":");
        if (parts.length !== 2)
            return -1;
        const h = parseInt(parts[0], 10);
        const m = parseInt(parts[1], 10);
        if (isNaN(h) || isNaN(m) || h < 0 || h > 23 || m < 0 || m > 59)
            return -1;
        return h * 60 + m;
    }

    function formatDisplayTime(hhmm) {
        const mins = root.toMinutes(hhmm);
        if (mins < 0)
            return "--:--";
        const h = Math.floor(mins / 60);
        const m = String(mins % 60).padStart(2, "0");
        if (!root.use12Hour)
            return String(h).padStart(2, "0") + ":" + m;
        const suffix = h < 12 ? "AM" : "PM";
        const h12 = (h % 12) || 12;
        return h12 + ":" + m + " " + suffix;
    }

    function formatCountdown(diffMinutes) {
        if (diffMinutes < 0)
            return "--";
        if (diffMinutes === 0)
            return "Now";
        if (diffMinutes < 60)
            return "in " + diffMinutes + "m";
        const h = Math.floor(diffMinutes / 60);
        const m = diffMinutes % 60;
        return m === 0 ? "in " + h + "h" : "in " + h + "h " + m + "m";
    }

    function formatTimeInput(raw, prevRaw, is12Hour) {
        const s = String(raw || "");
        const prev = String(prevRaw || "");
        const deleting = s.length < prev.length;
        const filtered = s.replace(/[^0-9:]/g, "");
        let out = "";
        let seenColon = false;
        for (let i = 0; i < filtered.length; i++) {
            const ch = filtered[i];
            if (ch === ":") {
                // Keep at most one colon (ignore leading or duplicate colons)
                if (!seenColon && out.length > 0 && out.length <= 2) {
                    out += ":";
                    seenColon = true;
                }
                continue;
            }
            out += ch;
        }
        if (seenColon) {
            const parts = out.split(":");
            const hh = parts[0].slice(0, 2);
            const mm = (parts[1] || "").slice(0, 2);
            return hh + ":" + mm;
        }
        const digits = out.slice(0, 4);
        if (digits.length === 0)
            return "";
        // Smart auto-colon only when typing forward (never trap backspace!)
        if (!deleting) {
            if (digits.length === 1) {
                const d0 = parseInt(digits, 10);
                if (d0 >= 3 || (is12Hour && d0 === 2))
                    return digits + ":";
                return digits;
            }
            if (digits.length === 2) {
                const hh = parseInt(digits, 10);
                return hh <= 23 ? (digits + ":") : (digits.charAt(0) + ":" + digits.charAt(1));
            }
        }
        if (digits.length <= 2)
            return digits;
        return digits.slice(0, digits.length - 2) + ":" + digits.slice(-2);
    }

    function formatEditableTime(hhmm) {
        const mins = root.toMinutes(hhmm);
        if (mins < 0)
            return "";
        const h = Math.floor(mins / 60);
        const m = String(mins % 60).padStart(2, "0");
        if (!root.use12Hour)
            return String(h).padStart(2, "0") + ":" + m;
        return ((h % 12) || 12) + ":" + m;
    }

    function resolveHourForPrayer(h, min, prayer) {
        if (h === 0 || h >= 13)
            return h; // Explicitly 24-hour format
        const amHour = h === 12 ? 0 : h;
        const pmHour = h === 12 ? 12 : h + 12;
        if (prayer === "Fajr")
            return amHour;
        const lookupKey = prayer === "Jumuah" ? "Dhuhr" : prayer;
        const startStr = root.timings && root.timings[lookupKey] ? root.timings[lookupKey] : "";
        const startMin = root.toMinutes(startStr);
        if (startMin >= 0) {
            const amTotal = amHour * 60 + min;
            const pmTotal = pmHour * 60 + min;
            const dAm = Math.min(Math.abs(amTotal - startMin), 1440 - Math.abs(amTotal - startMin));
            const dPm = Math.min(Math.abs(pmTotal - startMin), 1440 - Math.abs(pmTotal - startMin));
            return dAm <= dPm ? amHour : pmHour;
        }
        return pmHour;
    }

    function normalizeJamatTime(raw, prayer) {
        if (raw === undefined || raw === null)
            return "";
        const s = String(raw).trim();
        if (s === "")
            return "";
        let h = -1;
        let min = -1;
        const colonMatch = s.match(/^(\d{1,2}):(\d{2})/);
        if (colonMatch) {
            h = parseInt(colonMatch[1], 10);
            min = parseInt(colonMatch[2], 10);
        } else {
            const digits = s.replace(/[^0-9]/g, "");
            if (digits.length === 3) {
                h = parseInt(digits.slice(0, 1), 10);
                min = parseInt(digits.slice(1, 3), 10);
            } else if (digits.length === 4) {
                h = parseInt(digits.slice(0, 2), 10);
                min = parseInt(digits.slice(2, 4), 10);
            } else {
                return "";
            }
        }
        if (isNaN(h) || isNaN(min) || h < 0 || h > 23 || min < 0 || min > 59)
            return "";
        if (prayer && prayer !== "")
            h = root.resolveHourForPrayer(h, min, prayer);
        return String(h).padStart(2, "0") + ":" + String(min).padStart(2, "0");
    }

    function getJamatTime(prayer) {
        if (!root.isObligatory(prayer))
            return "";
        const map = root.jamatTimes;
        // On Fridays, prefer the dedicated Jumu'ah jamat override when configured for Dhuhr
        if (prayer === "Dhuhr" && root.enableJumuah && root.isFriday) {
            if (map && map.Jumuah !== undefined && String(map.Jumuah).trim() !== "")
                return root.normalizeJamatTime(map.Jumuah, "Jumuah");
            if (!root.liveFetch && root.fallbackJamatTimes && root.fallbackJamatTimes.Jumuah)
                return root.normalizeJamatTime(root.fallbackJamatTimes.Jumuah, "Jumuah");
        }
        if (map && map[prayer] !== undefined && String(map[prayer]).trim() !== "")
            return root.normalizeJamatTime(map[prayer], prayer);
        if (!root.liveFetch && root.fallbackJamatTimes && root.fallbackJamatTimes[prayer])
            return root.normalizeJamatTime(root.fallbackJamatTimes[prayer], prayer);
        return "";
    }

    function getReminderOffset(prayer) {
        if (!root.isObligatory(prayer) || !root.reminderOffsets)
            return 0;
        const v = parseInt(root.reminderOffsets[prayer], 10);
        if (isNaN(v))
            return 0;
        return Math.max(-60, Math.min(0, v));
    }

    function setJamatTime(prayer, rawText) {
        if (!root.isObligatory(prayer) && prayer !== "Jumuah")
            return;
        const targetKey = (prayer === "Dhuhr" && root.enableJumuah && root.isFriday && root.jamatTimes && String(root.jamatTimes.Jumuah || "").trim() !== "")
            ? "Jumuah"
            : prayer;
        const norm = root.normalizeJamatTime(rawText, targetKey);
        const nextMap = Object.assign({}, root.jamatTimes || {});
        if (String(nextMap[targetKey] || "") === norm)
            return;
        nextMap[targetKey] = norm;
        root.jamatTimes = nextMap;
        root.jamatTimeChanged(targetKey, norm);
        root.savePrefs();
    }

    function adjustReminder(prayer, delta) {
        if (!root.isObligatory(prayer))
            return;
        const current = root.getReminderOffset(prayer);
        const next = Math.max(-60, Math.min(0, current + delta));
        if (next === current)
            return;
        const nextMap = Object.assign({}, root.reminderOffsets || {});
        nextMap[prayer] = next;
        root.reminderOffsets = nextMap;
        root.reminderOffsetChanged(prayer, next);
        root.savePrefs();
        if (root._initialized)
            root.checkReminders(new Date());
    }

    function beginInlineEdit(prayer) {
        if (!root.isObligatory(prayer) || !root.showJamat)
            return;
        root.editingPrayer = prayer;
        root.editStarted();
    }

    function finishInlineEdit(prayer, rawText, shouldSave) {
        if (shouldSave)
            root.setJamatTime(prayer, rawText);
        if (root.editingPrayer === prayer) {
            root.editingPrayer = "";
            root.editEnded();
        }
    }

    function parsePrefsPayload(raw) {
        if (!root.persistLocalPrefs || !raw || raw.trim() === "")
            return;
        try {
            const p = JSON.parse(raw);
            if (p && p.jamatTimes && typeof p.jamatTimes === "object") {
                const jt = {};
                for (let i = 0; i < root.obligatoryKeys.length; i++) {
                    const k = root.obligatoryKeys[i];
                    jt[k] = root.normalizeJamatTime(p.jamatTimes[k], k);
                }
                root.jamatTimes = jt;
            }
            if (p && p.reminderOffsets && typeof p.reminderOffsets === "object") {
                const ro = {};
                for (let i = 0; i < root.obligatoryKeys.length; i++) {
                    const k = root.obligatoryKeys[i];
                    const n = parseInt(p.reminderOffsets[k], 10);
                    ro[k] = isNaN(n) ? 0 : Math.max(-60, Math.min(0, n));
                }
                root.reminderOffsets = ro;
            }
        } catch (e) {
        }
    }

    function savePrefs() {
        if (!root.persistLocalPrefs || !root.liveFetch)
            return;
        const payload = JSON.stringify({
            "jamatTimes": root.jamatTimes,
            "reminderOffsets": root.reminderOffsets
        }, null, 2);
        root._pendingPrefsPayload = payload;
        root._pendingPrefsWrite = true;
        if (!prefsMkdirProc.running) {
            prefsMkdirProc.command = ["mkdir", "-p", root.resolvedPrefsDir];
            prefsMkdirProc.running = true;
        }
    }

    function expandHome(p) {
        const s = String(p || "").trim();
        if (s.startsWith("~/"))
            return root.homeDir + s.slice(1);
        return s;
    }

    function playReminderSound() {
        if (!root.reminderSoundEnabled || root.detectedSoundPlayer === "")
            return;
        const player = root.detectedSoundPlayer;
        const customPath = root.expandHome(root.reminderSoundPath);
        const defaultBell = "/usr/share/sounds/freedesktop/stereo/bell.oga";
        const filePath = customPath !== "" ? customPath : defaultBell;
        if (player === "canberra-gtk-play") {
            soundProc.command = customPath !== "" ? [player, "--file=" + customPath] : [player, "-i", "bell"];
        } else if (player === "aplay") {
            soundProc.command = [player, "-q", filePath];
        } else {
            soundProc.command = [player, filePath];
        }
        soundProc.running = false;
        soundProc.running = true;
    }

    function sendTestNotification() {
        if (!root.toolCheckDone && root.liveFetch) {
            toolProbeProc.running = true;
        }
        if (root.hasNotifySend) {
            notifyProc.command = [
                "notify-send",
                "-a", "SalahWidget",
                "-u", "normal",
                "SalahWidget Reminder Test",
                root.reminderSoundEnabled && root.detectedSoundPlayer !== ""
                    ? "Notifications & sound (" + root.detectedSoundPlayer + ") are working."
                    : "Desktop notifications are working."
            ];
            notifyProc.running = false;
            notifyProc.running = true;
        }
        root.playReminderSound();
    }

    function checkReminders(currentDate) {
        if (!root.liveFetch || !root.enableNotifications || !root.showJamat)
            return;
        const nowMin = root.nowMinutesInZone(currentDate, root.locationOffsetMin, root.hasLocationOffset);
        for (let i = 0; i < root.obligatoryKeys.length; i++) {
            const name = root.obligatoryKeys[i];
            const jamat = root.getJamatTime(name);
            if (jamat === "")
                continue;
            const offset = root.getReminderOffset(name);
            if (offset >= 0)
                continue;
            const jamatMin = root.toMinutes(jamat);
            if (jamatMin < 0)
                continue;
            const triggerMin = jamatMin + offset;
            if (triggerMin < 0)
                continue;
            const dedupeKey = root.todayKey + "|" + name + "|" + jamat + "|" + offset;
            if (nowMin === triggerMin && !root._firedReminders[dedupeKey]) {
                const updated = Object.assign({}, root._firedReminders);
                updated[dedupeKey] = true;
                root._firedReminders = updated;
                if (root.hasNotifySend) {
                    const minsBefore = Math.abs(offset);
                    const label = root.displayPrayerName(name);
                    notifyProc.command = [
                        "notify-send",
                        "-a", "SalahWidget",
                        "-u", "normal",
                        label + " Jamat in " + minsBefore + " min",
                        "Jamat at " + root.formatDisplayTime(jamat)
                    ];
                    notifyProc.running = false;
                    notifyProc.running = true;
                }
                root.playReminderSound();
            }
        }
    }

    function computeNextPrayer(t, currentDate, offsetMin, hasOffset, jamatMap, showJamatFlag, isFridayFlag) {
        if (!t || !t.Fajr || !t.Dhuhr || !t.Asr || !t.Maghrib || !t.Isha) {
            return {
                "name": "",
                "time": "",
                "isJamat": false,
                "diff": -1,
                "tomorrow": false
            };
        }
        const nowMin = root.nowMinutesInZone(currentDate, offsetMin, hasOffset);
        for (let i = 0; i < root.obligatoryKeys.length; i++) {
            const name = root.obligatoryKeys[i];
            let rawJamat = "";
            if (showJamatFlag && jamatMap) {
                if (name === "Dhuhr" && isFridayFlag && String(jamatMap.Jumuah || "").trim() !== "")
                    rawJamat = root.normalizeJamatTime(jamatMap.Jumuah, "Jumuah");
                else
                    rawJamat = root.normalizeJamatTime(jamatMap[name], name);
            }
            let fallbackJamat = "";
            if (showJamatFlag && !root.liveFetch && root.fallbackJamatTimes) {
                if (name === "Dhuhr" && isFridayFlag && root.fallbackJamatTimes.Jumuah)
                    fallbackJamat = root.normalizeJamatTime(root.fallbackJamatTimes.Jumuah, "Jumuah");
                else if (root.fallbackJamatTimes[name])
                    fallbackJamat = root.normalizeJamatTime(root.fallbackJamatTimes[name], name);
            }
            const jamatStr = rawJamat !== "" ? rawJamat : fallbackJamat;
            const jamatMin = root.toMinutes(jamatStr);
            const startMin = root.toMinutes(t[name]);
            const targetMin = jamatMin >= 0 ? jamatMin : startMin;
            const targetStr = jamatMin >= 0 ? jamatStr : t[name];
            if (targetMin >= nowMin) {
                return {
                    "name": name,
                    "time": targetStr,
                    "isJamat": jamatMin >= 0,
                    "diff": targetMin - nowMin,
                    "tomorrow": false
                };
            }
        }
        const rawFajrJ = showJamatFlag && jamatMap ? root.normalizeJamatTime(jamatMap.Fajr, "Fajr") : "";
        const fallbackFajrJ = showJamatFlag && !root.liveFetch && root.fallbackJamatTimes
            ? root.normalizeJamatTime(root.fallbackJamatTimes.Fajr, "Fajr")
            : "";
        const fajrJStr = rawFajrJ !== "" ? rawFajrJ : fallbackFajrJ;
        const fajrJMin = root.toMinutes(fajrJStr);
        const fajrMin = fajrJMin >= 0 ? fajrJMin : root.toMinutes(t.Fajr);
        const fajrStr = fajrJMin >= 0 ? fajrJStr : t.Fajr;
        return {
            "name": "Fajr",
            "time": fajrStr,
            "isJamat": fajrJMin >= 0,
            "diff": fajrMin >= 0 ? (1440 - nowMin + fajrMin) : -1,
            "tomorrow": true
        };
    }

    function isPassed(key) {
        if (!root.hasTimings)
            return false;
        if (root.nextIsTomorrow)
            return true;
        const jamatStr = root.showJamat ? root.getJamatTime(key) : "";
        const targetStr = jamatStr !== "" ? jamatStr : root.timings[key];
        const pMin = root.toMinutes(targetStr);
        if (pMin < 0)
            return false;
        const nowMin = root.nowMinutesInZone(root.now, root.locationOffsetMin, root.hasLocationOffset);
        return pMin < nowMin;
    }

    function mixColors(a, b, t) {
        return Qt.rgba(
            a.r * (1 - t) + b.r * t,
            a.g * (1 - t) + b.g * t,
            a.b * (1 - t) + b.b * t,
            a.a * (1 - t) + b.a * t
        );
    }

    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    function timezoneFallbackLocation() {
        let tz = "";
        try {
            tz = Intl.DateTimeFormat().resolvedOptions().timeZone || "";
        } catch (e) {
            tz = "";
        }
        if (tz && root.timezoneMap[tz]) {
            const pair = root.timezoneMap[tz];
            return { "city": pair[0], "country": pair[1], "source": "timezone" };
        }
        if (tz && tz.indexOf("/") > 0) {
            const parts = tz.split("/");
            const guessedCity = parts[parts.length - 1].replace(/_/g, " ").trim();
            if (guessedCity !== "" && guessedCity !== "UTC")
                return { "city": guessedCity, "country": "", "source": "timezone" };
        }
        return { "city": "", "country": "", "source": "" };
    }

    function buildApiUrl(cityName, countryName) {
        const c = (cityName || "").trim();
        const co = (countryName || "").trim();
        const params = "&method=" + encodeURIComponent(String(root.method))
            + "&school=" + encodeURIComponent(String(root.school))
            + "&tune=" + encodeURIComponent(root.tune.trim());
        if (c !== "" && co !== "") {
            return "https://api.aladhan.com/v1/timingsByCity"
                + "?city=" + encodeURIComponent(c)
                + "&country=" + encodeURIComponent(co)
                + params;
        }
        return "https://api.aladhan.com/v1/timingsByAddress"
            + "?address=" + encodeURIComponent(c !== "" ? c : co)
            + params;
    }

    function formatHijri(hijri) {
        if (!hijri)
            return "";
        const day = hijri.day || "";
        const month = hijri.month && hijri.month.en ? hijri.month.en : "";
        const year = hijri.year || "";
        const parts = [];
        if (day) parts.push(String(parseInt(day, 10) || day));
        if (month) parts.push(month);
        if (year) parts.push(year + " AH");
        return parts.join(" ");
    }

    function parseHijriRaw(hijri) {
        if (!hijri)
            return null;
        const d = parseInt(hijri.day, 10);
        const m = hijri.month ? parseInt(hijri.month.number, 10) : NaN;
        const y = parseInt(hijri.year, 10);
        if (isNaN(d) || isNaN(m) || isNaN(y) || m < 1 || m > 12)
            return null;
        return {
            "day": d,
            "month": m,
            "monthEn": (hijri.month && hijri.month.en) ? hijri.month.en : (root.hijriMonths[m - 1] || ""),
            "year": y
        };
    }

    function formatGregorian(greg) {
        if (!greg)
            return "";
        const day = greg.day || "";
        const month = greg.month && greg.month.en ? String(greg.month.en).slice(0, 3) : "";
        const year = greg.year || "";
        const parts = [];
        if (day) parts.push(String(parseInt(day, 10) || day));
        if (month) parts.push(month);
        if (year) parts.push(year);
        return parts.join(" ");
    }

    function parseCachedPayload(raw) {
        if (!raw || raw.trim() === "")
            return false;
        try {
            const parsed = JSON.parse(raw);
            if (!parsed || !parsed.timings || !parsed.timings.Fajr)
                return false;
            const cleaned = {};
            for (let i = 0; i < root.scheduleKeys.length; i++) {
                const k = root.scheduleKeys[i];
                const v = root.stripTimeSuffix(parsed.timings[k]);
                if (v === "")
                    return false;
                cleaned[k] = v;
            }
            for (let i = 0; i < root.allTimingKeys.length; i++) {
                const k = root.allTimingKeys[i];
                if (cleaned[k] !== undefined)
                    continue;
                const v = root.stripTimeSuffix(parsed.timings[k]);
                if (v !== "")
                    cleaned[k] = v;
            }
            root.timings = cleaned;
            root.cachedDateKey = typeof parsed.dateKey === "string" ? parsed.dateKey : "";
            root.cachedQueryKey = typeof parsed.queryKey === "string" ? parsed.queryKey : "";
            root.hijriDate = typeof parsed.hijriDate === "string" ? parsed.hijriDate : "";
            root.hijriRaw = (parsed.hijriRaw && typeof parsed.hijriRaw.day === "number") ? parsed.hijriRaw : null;
            root.gregorianDate = typeof parsed.gregorianDate === "string" ? parsed.gregorianDate : "";
            root.detectedCity = typeof parsed.detectedCity === "string" ? parsed.detectedCity : "";
            root.detectedCountry = typeof parsed.detectedCountry === "string" ? parsed.detectedCountry : "";
            root.locationTimezone = typeof parsed.locationTimezone === "string" ? parsed.locationTimezone : "";
            if (typeof parsed.locationOffsetMin === "number") {
                root.locationOffsetMin = parsed.locationOffsetMin;
                root.hasLocationOffset = true;
            } else {
                root.hasLocationOffset = false;
            }
            root.locationSource = typeof parsed.locationSource === "string" ? parsed.locationSource : "";
            root.todayKey = root.localDateKey(root.now, root.locationOffsetMin, root.hasLocationOffset);
            if (root.locationTimezone !== "")
                root.refreshZoneOffset(root.locationTimezone);
            return true;
        } catch (e) {
            return false;
        }
    }

    function saveCache(dateKey, queryKey, timingsObj, hijriStr, hijriRawObj, gregStr, detCity, detCountry, locTz, locOff, hasOff, locSrc) {
        if (!root.liveFetch)
            return;
        const obj = {
            "dateKey": dateKey,
            "queryKey": queryKey,
            "timings": timingsObj,
            "hijriDate": hijriStr,
            "gregorianDate": gregStr,
            "detectedCity": detCity,
            "detectedCountry": detCountry,
            "locationTimezone": locTz,
            "locationSource": locSrc
        };
        if (hijriRawObj)
            obj.hijriRaw = hijriRawObj;
        if (hasOff)
            obj.locationOffsetMin = locOff;
        const payload = JSON.stringify(obj, null, 2);
        root._pendingPayload = payload;
        root._pendingWrite = true;
        if (!mkdirProc.running) {
            mkdirProc.command = ["mkdir", "-p", root.resolvedCacheDir];
            mkdirProc.running = true;
        }
    }

    function refresh() {
        if (!root.liveFetch || fetchProc.running || ipProc.running)
            return;
        root.errorText = "";
        root.startFetch(true);
    }

    function ensureFresh(force) {
        if (!root.liveFetch) {
            if (!root.hasTimings && root.fallbackTimings) {
                root.timings = root.fallbackTimings;
                if (root.fallbackHijriDate)
                    root.hijriDate = root.fallbackHijriDate;
            }
            return;
        }
        if (force || !root.cacheMatchesToday)
            root.startFetch(false);
    }

    function startFetch(forceIpRefresh) {
        if (!root.liveFetch || fetchProc.running || ipProc.running)
            return;

        root.fetching = true;
        root.errorText = "";

        if (!root.autoLocation) {
            const mCity = root.city.trim();
            const mCountry = root.country.trim();
            if (mCity === "" && mCountry === "") {
                root.fetching = false;
                root.errorText = "Set city and country in Edit Menu.";
                return;
            }
            root.fetchTimingsFor(mCity, mCountry, "manual");
            return;
        }

        // Auto location mode: reuse cached IP location when not forced and already resolved today
        if (!forceIpRefresh && root.detectedCity !== "" && root.locationSource === "ip" && root.cachedDateKey === root.todayKey) {
            root.fetchTimingsFor(root.detectedCity, root.detectedCountry, "ip");
            return;
        }

        ipProc.responseBody = "";
        ipProc.running = true;
    }

    function fetchTimingsFor(cityName, countryName, locSrc) {
        const reqDateKey = root.localDateKey(new Date(), root.locationOffsetMin, root.hasLocationOffset);
        fetchProc.requestDateKey = reqDateKey;
        fetchProc.requestQueryKey = root.queryKey;
        fetchProc.requestCity = cityName;
        fetchProc.requestCountry = countryName;
        fetchProc.requestSource = locSrc;
        fetchProc.command = ["curl", "-sfL", "--max-time", "15", root.buildApiUrl(cityName, countryName)];
        fetchProc.running = true;
    }

    function handleIpResult(raw) {
        let cityName = "";
        let countryName = "";
        let source = "";

        if (raw && raw.trim() !== "") {
            try {
                const d = JSON.parse(raw);
                cityName = String(d.city || "").trim();
                countryName = String(d.country_name || d.country || "").trim();
                if (cityName !== "" || countryName !== "")
                    source = "ip";
            } catch (e) {
            }
        }

        if (source === "") {
            const tz = root.timezoneFallbackLocation();
            cityName = tz.city;
            countryName = tz.country;
            source = tz.source;
        }

        if (cityName === "" && countryName === "") {
            root.fetching = false;
            root.errorText = "Unable to detect location.";
            return;
        }

        root.fetchTimingsFor(cityName, countryName, source);
    }

    function handleApiResponse(body, reqDateKey, reqQueryKey, reqCity, reqCountry, reqSource) {
        if (!body || body.trim() === "") {
            root.errorText = "Empty response from prayer API.";
            return;
        }
        try {
            const json = JSON.parse(body);
            if (!json || json.code !== 200 || !json.data || !json.data.timings) {
                root.errorText = "Invalid prayer times response.";
                return;
            }
            const rawTimings = json.data.timings;
            const parsed = {};
            for (let i = 0; i < root.scheduleKeys.length; i++) {
                const key = root.scheduleKeys[i];
                const stripped = root.stripTimeSuffix(rawTimings[key]);
                if (stripped === "") {
                    root.errorText = "Missing timing for " + key + ".";
                    return;
                }
                parsed[key] = stripped;
            }
            for (let i = 0; i < root.allTimingKeys.length; i++) {
                const key = root.allTimingKeys[i];
                const stripped = root.stripTimeSuffix(rawTimings[key]);
                if (stripped !== "")
                    parsed[key] = stripped;
            }
            const hijri = json.data.date ? root.formatHijri(json.data.date.hijri) : "";
            const hijriObj = json.data.date ? root.parseHijriRaw(json.data.date.hijri) : null;
            const greg = json.data.date ? root.formatGregorian(json.data.date.gregorian) : "";
            const locTz = (json.data.meta && typeof json.data.meta.timezone === "string") ? json.data.meta.timezone : "";
            root.timings = parsed;
            root.locationTimezone = locTz;
            root.todayKey = root.localDateKey(new Date(), root.locationOffsetMin, root.hasLocationOffset);
            root.cachedDateKey = root.todayKey;
            root.cachedQueryKey = reqQueryKey;
            root.hijriDate = hijri;
            root.hijriRaw = hijriObj;
            root.gregorianDate = greg;
            root.detectedCity = reqCity;
            root.detectedCountry = reqCountry;
            root.locationSource = reqSource;
            root.errorText = "";
            if (locTz !== "")
                root.refreshZoneOffset(locTz);
            root.saveCache(root.todayKey, reqQueryKey, parsed, hijri, hijriObj, greg, reqCity, reqCountry, locTz, root.locationOffsetMin, root.hasLocationOffset, reqSource);
        } catch (e) {
            root.errorText = "Could not parse prayer times.";
        }
    }

    onQueryKeyChanged: {
        if (root._initialized)
            queryDebounce.restart();
    }

    onLiveFetchChanged: {
        if (root._initialized && root.liveFetch) {
            root.ensureFresh(false);
            if (!root.toolCheckDone && !toolProbeProc.running)
                toolProbeProc.running = true;
        }
    }

    Component.onCompleted: {
        root._initialized = true;
        if (!root.cacheLoaded) {
            root.cacheLoaded = true;
            root.ensureFresh(false);
        }
        if (root.liveFetch && !root.toolCheckDone && !toolProbeProc.running)
            toolProbeProc.running = true;
    }

    // 30s ticker for live countdown + automatic midnight rollover + pre-jamat reminders
    Timer {
        id: clockTimer

        interval: 30000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            const current = new Date();
            const newDayKey = root.localDateKey(current, root.locationOffsetMin, root.hasLocationOffset);
            const rolledOver = root.todayKey !== newDayKey;
            root.now = current;
            root.todayKey = newDayKey;
            if (rolledOver) {
                root._firedReminders = ({});
                if (root._initialized && root.liveFetch)
                    root.startFetch(false);
            }
            if (root._initialized)
                root.checkReminders(current);
        }
    }

    Timer {
        id: queryDebounce

        interval: 350
        repeat: false
        onTriggered: root.ensureFresh(false)
    }

    NumberAnimation {
        target: root
        property: "_spinAngle"
        from: 0
        to: 360
        duration: 850
        loops: Animation.Infinite
        running: root.fetching
        onRunningChanged: {
            if (!running)
                root._spinAngle = 0;
        }
    }

    // Cache file I/O
    FileView {
        id: cacheFile

        path: root.resolvedCachePath
        blockLoading: true
        printErrors: false
        onLoaded: {
            root.parseCachedPayload(text());
            root.cacheLoaded = true;
            if (root._initialized)
                root.ensureFresh(false);
        }
        onLoadFailed: {
            root.cacheLoaded = true;
            if (root._initialized)
                root.ensureFresh(false);
        }
    }

    // Ensure parent cache directory exists before writing
    Process {
        id: mkdirProc

        onExited: (code) => {
            if (code === 0 && root._pendingWrite) {
                const payload = root._pendingPayload;
                root._pendingWrite = false;
                root._pendingPayload = "";
                cacheFile.setText(payload);
            } else {
                root._pendingWrite = false;
                root._pendingPayload = "";
            }
        }
    }

    // Standalone jamat/reminder persistence (separate from API cache so clearing salah.json keeps user times)
    FileView {
        id: prefsFile

        path: root.persistLocalPrefs ? root.resolvedPrefsPath : ""
        blockLoading: true
        printErrors: false
        onLoaded: {
            root.parsePrefsPayload(text());
            root._prefsLoaded = true;
        }
        onLoadFailed: {
            root._prefsLoaded = true;
        }
    }

    Process {
        id: prefsMkdirProc

        onExited: (code) => {
            if (code === 0 && root._pendingPrefsWrite) {
                const payload = root._pendingPrefsPayload;
                root._pendingPrefsWrite = false;
                root._pendingPrefsPayload = "";
                prefsFile.setText(payload);
            } else {
                root._pendingPrefsWrite = false;
                root._pendingPrefsPayload = "";
            }
        }
    }

    // Probe installed notification & audio playback binaries before attempting reminders/sound
    Process {
        id: toolProbeProc

        command: [
            "sh", "-c",
            "command -v notify-send >/dev/null 2>&1 && echo NOTIFY=1 || echo NOTIFY=0; "
            + "for p in pw-play paplay canberra-gtk-play aplay; do "
            + "  if command -v \"$p\" >/dev/null 2>&1; then echo PLAYER=$p; exit 0; fi; "
            + "done; echo PLAYER="
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = String(this.text || "").split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line === "NOTIFY=1")
                        root.hasNotifySend = true;
                    else if (line.startsWith("PLAYER="))
                        root.detectedSoundPlayer = line.slice(7).trim();
                }
                root.toolCheckDone = true;
            }
        }
    }

    Process {
        id: notifyProc
    }

    Process {
        id: soundProc
    }

    // Resolve UTC offset for the target IANA timezone (avoids Qt V4 Intl.DateTimeFormat limitations)
    Process {
        id: tzProc

        property string targetZone: ""

        stdout: StdioCollector {
            onStreamFinished: {
                const off = root.parseOffsetMinutes(this.text);
                if (off === null || tzProc.targetZone !== root.locationTimezone)
                    return;
                root.locationOffsetMin = off;
                root.hasLocationOffset = true;
                const dKey = root.localDateKey(new Date(), off, true);
                const changed = root.cachedDateKey !== dKey;
                root.todayKey = dKey;
                if (root.hasTimings) {
                    root.cachedDateKey = dKey;
                    root.saveCache(dKey, root.cachedQueryKey, root.timings, root.hijriDate, root.hijriRaw, root.gregorianDate, root.detectedCity, root.detectedCountry, root.locationTimezone, off, true, root.locationSource);
                }
                if (changed && root._initialized && root.liveFetch)
                    root.startFetch(false);
            }
        }
    }

    // IP geolocation (falls back to system timezone in handleIpResult)
    Process {
        id: ipProc

        property string responseBody: ""

        command: ["sh", "-c", "curl -sfL --max-time 8 https://ipapi.co/json/ || curl -sfL --max-time 8 http://ip-api.com/json/"]

        stdout: StdioCollector {
            onStreamFinished: ipProc.responseBody = this.text
        }

        onExited: () => {
            root.handleIpResult(ipProc.responseBody);
        }
    }

    // AlAdhan HTTP client via curl (reliable TLS across Linux distributions)
    Process {
        id: fetchProc

        property string requestDateKey: ""
        property string requestQueryKey: ""
        property string requestCity: ""
        property string requestCountry: ""
        property string requestSource: ""
        property string responseBody: ""

        stdout: StdioCollector {
            onStreamFinished: fetchProc.responseBody = this.text
        }

        onRunningChanged: {
            if (running)
                fetchProc.responseBody = "";
        }

        onExited: (code) => {
            root.fetching = false;
            if (code !== 0) {
                root.errorText = "Unable to reach AlAdhan API.";
                return;
            }
            root.handleApiResponse(
                fetchProc.responseBody,
                fetchProc.requestDateKey,
                fetchProc.requestQueryKey,
                fetchProc.requestCity,
                fetchProc.requestCountry,
                fetchProc.requestSource
            );
        }
    }

    // Subtle pulse value for loading skeleton
    property real _skeletonAlpha: 0.45
    SequentialAnimation on _skeletonAlpha {
        running: !root.hasTimings && root.fetching
        loops: Animation.Infinite
        NumberAnimation { from: 0.35; to: 0.72; duration: 700; easing.type: Easing.InOutSine }
        NumberAnimation { from: 0.72; to: 0.35; duration: 700; easing.type: Easing.InOutSine }
    }

    // Main Card
    Rectangle {
        id: card

        anchors.fill: parent
        radius: root.compactPill ? height / 2 : root.cornerRadius
        color: root.drawBackground ? root.surfaceColor : "transparent"
        border.width: root.drawBackground ? 1 : 0
        border.color: root.borderColor
        clip: true

        // Minimal single-line Pill layout (312×56)
        Item {
            id: pillLayout

            visible: root.compactPill
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 12

            Rectangle {
                id: pillDot

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: root.primaryColor
            }

            Text {
                anchors.left: pillDot.right
                anchors.leftMargin: 10
                anchors.right: pillBadge.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: root.hasTimings
                    ? (root.nextPrayerDisplayName + (root.nextIsJamat ? " Jamat" : " Start") + " • " + root.formatDisplayTime(root.nextPrayerTime))
                    : (root.fetching ? "Updating times..." : "Prayer Times")
                color: root.textColor
                font.family: root.fontFamily
                font.pixelSize: 13
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Rectangle {
                id: pillBadge

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 26
                width: Math.max(52, pillCountdown.implicitWidth + 18)
                radius: 13
                color: root.hasTimings ? root.primaryColor : root.withAlpha(root.primaryColor, 0.25)

                Text {
                    id: pillCountdown

                    anchors.centerIn: parent
                    text: root.hasTimings ? root.countdownText : (root.fetching ? "…" : "--")
                    color: root.hasTimings ? root.fgPrimaryColor : root.textColor
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                }
            }
        }

        Column {
            id: layout

            visible: !root.compactPill
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // 1. Header Bar (location-free for clean screenshots)
            Item {
                width: parent.width
                height: 36

                Column {
                    anchors.left: parent.left
                    anchors.right: refreshBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    Text {
                        width: parent.width
                        text: "Prayer Times"
                        color: root.textColor
                        font.family: root.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.displayedHijriDate !== ""
                            ? root.displayedHijriDate
                            : (root.gregorianDate !== "" ? root.gregorianDate : (root.fetching ? "Updating times..." : "Daily Schedule"))
                        color: root.subtextColor
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                // Pure-QML refresh button (zero icon-font dependency)
                Rectangle {
                    id: refreshBtn

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 14
                    color: refreshMouse.containsMouse
                        ? root.withAlpha(root.primaryColor, 0.16)
                        : root.surfaceContainerColor
                    border.width: 1
                    border.color: refreshMouse.containsMouse
                        ? root.withAlpha(root.primaryColor, 0.35)
                        : root.withAlpha(root.borderColor, 0.7)
                    opacity: root.fetching ? 0.75 : 1.0

                    Behavior on color {
                        ColorAnimation { duration: 140 }
                    }

                    Item {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        rotation: root._spinAngle

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: root.fetching ? root.primaryColor : root.subtextColor
                                strokeWidth: 1.6
                                capStyle: ShapePath.RoundCap

                                PathAngleArc {
                                    centerX: 7
                                    centerY: 7
                                    radiusX: 5
                                    radiusY: 5
                                    startAngle: -45
                                    sweepAngle: 285
                                }
                            }

                            ShapePath {
                                fillColor: root.fetching ? root.primaryColor : root.subtextColor
                                strokeColor: "transparent"

                                PathSvg {
                                    path: "M 9.6 1.5 L 12.6 4.2 L 8.9 5.0 Z"
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: refreshMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: root.liveFetch && !root.fetching
                        onClicked: root.refresh()
                    }
                }
            }

            // 2. Hero Countdown Banner
            Rectangle {
                id: hero

                width: parent.width
                height: 62
                radius: Math.max(8, root.cornerRadius - 4)
                color: root.mixColors(root.surfaceContainerColor, root.primaryColor, 0.11)
                border.width: 1
                border.color: root.withAlpha(root.primaryColor, 0.28)

                // Loaded state
                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    visible: root.hasTimings

                    Column {
                        anchors.left: parent.left
                        anchors.right: countdownPill.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: root.nextIsJamat
                                ? (root.nextIsTomorrow ? "NEXT JAMAT · TOMORROW" : "NEXT JAMAT")
                                : (root.nextIsTomorrow ? "NEXT PRAYER · TOMORROW" : "NEXT PRAYER")
                            color: root.subtextColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                        }

                        Text {
                            width: parent.width
                            text: root.nextPrayerDisplayName + " • " + root.formatDisplayTime(root.nextPrayerTime)
                            color: root.textColor
                            font.family: root.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: countdownPill

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26
                        width: Math.max(54, countdownLabel.implicitWidth + 18)
                        radius: 13
                        color: root.primaryColor

                        Text {
                            id: countdownLabel

                            anchors.centerIn: parent
                            text: root.countdownText
                            color: root.fgPrimaryColor
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                    }
                }

                // Loading skeleton inside hero
                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    visible: !root.hasTimings && root.fetching
                    opacity: root._skeletonAlpha

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Rectangle {
                            width: 72
                            height: 8
                            radius: 4
                            color: root.subtextColor
                        }
                        Rectangle {
                            width: 128
                            height: 14
                            radius: 5
                            color: root.textColor
                        }
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 68
                        height: 24
                        radius: 12
                        color: root.withAlpha(root.primaryColor, 0.45)
                    }
                }

                // Empty/error placeholder inside hero
                Item {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    visible: !root.hasTimings && !root.fetching

                    Column {
                        anchors.left: parent.left
                        anchors.right: retryHeroBtn.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "OFFLINE"
                            color: root.primaryColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                        }

                        Text {
                            width: parent.width
                            text: root.errorText !== "" ? root.errorText : "No timings cached"
                            color: root.subtextColor
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: retryHeroBtn

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 26
                        width: retryHeroText.implicitWidth + 20
                        radius: 13
                        color: retryHeroMouse.containsMouse
                            ? root.withAlpha(root.primaryColor, 0.9)
                            : root.primaryColor

                        Text {
                            id: retryHeroText

                            anchors.centerIn: parent
                            text: "Retry"
                            color: root.fgPrimaryColor
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            id: retryHeroMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.liveFetch
                            onClicked: root.refresh()
                        }
                    }
                }
            }

            // Optional compact stale-cache warning strip
            Rectangle {
                id: staleBanner

                visible: root.showingStale
                width: parent.width
                height: 22
                radius: 7
                color: root.withAlpha(root.primaryColor, 0.12)
                border.width: 1
                border.color: root.withAlpha(root.primaryColor, 0.25)

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: staleRetry.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Offline · showing saved schedule"
                    color: root.subtextColor
                    font.family: root.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Text {
                    id: staleRetry

                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Retry"
                    color: root.primaryColor
                    font.family: root.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        enabled: root.liveFetch && !root.fetching
                        onClicked: root.refresh()
                    }
                }
            }

            // Column headers (shown in Jamat mode)
            Item {
                visible: root.showJamat
                width: parent.width
                height: 14

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 24
                    anchors.verticalCenter: parent.verticalCenter
                    text: "PRAYER"
                    color: root.withAlpha(root.subtextColor, 0.75)
                    font.family: root.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.6
                }

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    Text {
                        width: 66
                        horizontalAlignment: Text.AlignRight
                        text: "START"
                        color: root.withAlpha(root.subtextColor, 0.75)
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                    }

                    Text {
                        width: 72
                        horizontalAlignment: Text.AlignHCenter
                        text: "JAMAT"
                        color: root.withAlpha(root.subtextColor, 0.75)
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                    }

                    Text {
                        width: 78
                        horizontalAlignment: Text.AlignHCenter
                        text: "REMIND"
                        color: root.withAlpha(root.subtextColor, 0.75)
                        font.family: root.fontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                    }
                }
            }

            // 3. Daily Schedule List (scrollable when shownRowCount < visibleScheduleKeys.length)
            Flickable {
                id: scheduleScroll

                width: parent.width
                height: Math.min(root.scheduleHeight, Math.max(root.rowHeight, layout.height - y))
                contentWidth: width
                contentHeight: scheduleList.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                Column {
                    id: scheduleList

                    width: scheduleScroll.width
                    spacing: 3

                    Repeater {
                        model: root.visibleScheduleKeys

                        Rectangle {
                            id: row

                            required property string modelData
                            required property int index

                            readonly property bool isOptional: !root.isObligatory(row.modelData)
                            readonly property string jamatRaw: root.getJamatTime(row.modelData)
                            readonly property bool hasJamat: row.jamatRaw !== ""
                            readonly property int remOffset: root.getReminderOffset(row.modelData)
                            readonly property bool isEditingRow: root.showJamat && !row.isOptional && root.editingPrayer === row.modelData
                            readonly property bool isNext: root.hasTimings
                                && !row.isOptional
                                && !root.nextIsTomorrow
                                && root.nextPrayerName === row.modelData
                            readonly property bool isNextTomorrowRow: root.hasTimings
                                && root.nextIsTomorrow
                                && row.modelData === "Fajr"
                            readonly property bool highlighted: row.isNext || row.isNextTomorrowRow
                            readonly property bool passed: root.hasTimings && !row.highlighted && root.isPassed(row.modelData)

                            width: scheduleList.width
                            height: root.rowHeight
                            radius: 9
                            color: row.highlighted
                                ? root.withAlpha(root.primaryColor, 0.14)
                                : "transparent"
                            border.width: row.highlighted ? 1 : 0
                            border.color: row.highlighted
                                ? root.withAlpha(root.primaryColor, 0.42)
                                : "transparent"
                            opacity: root.hasTimings
                                ? ((row.passed && !row.isEditingRow) ? 0.48 : (row.isOptional && !row.highlighted ? 0.72 : 1.0))
                                : (root.fetching ? root._skeletonAlpha : 0.45)

                            // Left indicator dot
                            Rectangle {
                                id: indicator

                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: row.highlighted ? 7 : 5
                                height: width
                                radius: width / 2
                                color: row.highlighted
                                    ? root.primaryColor
                                    : (row.isOptional ? "transparent" : root.withAlpha(root.subtextColor, 0.55))
                                border.width: row.isOptional && !row.highlighted ? 1 : 0
                                border.color: root.withAlpha(root.subtextColor, 0.6)
                            }

                            // Prayer name (displays Jumu'ah on Fridays)
                            Text {
                                anchors.left: indicator.right
                                anchors.leftMargin: 9
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.displayPrayerName(row.modelData)
                                color: row.highlighted
                                    ? root.primaryColor
                                    : (row.isOptional ? root.subtextColor : root.textColor)
                                font.family: root.fontFamily
                                font.pixelSize: row.isOptional ? 12 : 13
                                font.italic: row.isOptional
                                font.weight: row.highlighted ? Font.Bold : Font.Medium
                            }

                            // Compact mode: single Start time on the right
                            Text {
                                visible: !root.showJamat && root.hasTimings
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.hasTimings ? root.formatDisplayTime(root.timings[row.modelData]) : "--:--"
                                color: row.highlighted ? root.textColor : root.subtextColor
                                font.family: root.fontFamily
                                font.pixelSize: row.isOptional ? 12 : 13
                                font.weight: row.highlighted ? Font.Bold : Font.Normal
                            }

                            // Jamat mode: Start | Jamat (inline editable) | Reminder (- / val / +)
                            Row {
                                visible: root.showJamat && root.hasTimings
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10

                                // Start time
                                Text {
                                    width: 66
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalAlignment: Text.AlignRight
                                    text: root.hasTimings ? root.formatDisplayTime(root.timings[row.modelData]) : "--:--"
                                    color: row.highlighted ? root.textColor : root.subtextColor
                                    font.family: root.fontFamily
                                    font.pixelSize: 12
                                    font.weight: row.highlighted && !row.hasJamat ? Font.Bold : Font.Normal
                                }

                                // Jamat time (click to edit inline)
                                Item {
                                    width: 72
                                    height: 22
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        visible: !row.isOptional
                                        anchors.fill: parent
                                        radius: 6
                                        color: row.isEditingRow
                                            ? root.surfaceContainerColor
                                            : (jamatMouse.containsMouse ? root.withAlpha(root.primaryColor, 0.14) : "transparent")
                                        border.width: row.isEditingRow || jamatMouse.containsMouse ? 1 : 0
                                        border.color: row.isEditingRow
                                            ? root.primaryColor
                                            : root.withAlpha(root.primaryColor, 0.35)

                                        Text {
                                            visible: !row.isEditingRow
                                            anchors.centerIn: parent
                                            text: row.hasJamat ? root.formatDisplayTime(row.jamatRaw) : "—"
                                            color: row.hasJamat
                                                ? root.textColor
                                                : root.withAlpha(root.subtextColor, 0.6)
                                            font.family: root.fontFamily
                                            font.pixelSize: 12
                                            font.weight: row.highlighted && row.hasJamat ? Font.Bold : Font.Medium
                                        }

                                        TextInput {
                                            id: jamatInput

                                            property bool _formatting: false
                                            property string _prevText: ""

                                            visible: row.isEditingRow
                                            anchors.fill: parent
                                            anchors.leftMargin: 4
                                            anchors.rightMargin: 4
                                            verticalAlignment: TextInput.AlignVCenter
                                            horizontalAlignment: TextInput.AlignHCenter
                                            color: root.textColor
                                            selectionColor: root.withAlpha(root.primaryColor, 0.35)
                                            selectedTextColor: root.textColor
                                            font.family: root.fontFamily
                                            font.pixelSize: 11
                                            inputMethodHints: Qt.ImhDigitsOnly
                                            validator: RegularExpressionValidator {
                                                regularExpression: /^[0-9:]{0,5}$/
                                            }
                                            maximumLength: 5
                                            clip: true
                                            onVisibleChanged: {
                                                if (visible) {
                                                    const initText = root.formatEditableTime(row.jamatRaw);
                                                    jamatInput._formatting = true;
                                                    jamatInput.text = initText;
                                                    jamatInput._prevText = initText;
                                                    jamatInput._formatting = false;
                                                    jamatInput.forceActiveFocus();
                                                    jamatInput.selectAll();
                                                }
                                            }
                                            onTextEdited: {
                                                if (jamatInput._formatting)
                                                    return;
                                                const fmt = root.formatTimeInput(jamatInput.text, jamatInput._prevText, root.use12Hour);
                                                if (fmt !== jamatInput.text) {
                                                    jamatInput._formatting = true;
                                                    jamatInput.text = fmt;
                                                    jamatInput.cursorPosition = fmt.length;
                                                    jamatInput._formatting = false;
                                                }
                                                jamatInput._prevText = jamatInput.text;
                                            }
                                            Keys.onReturnPressed: root.finishInlineEdit(row.modelData, jamatInput.text, true)
                                            Keys.onEnterPressed: root.finishInlineEdit(row.modelData, jamatInput.text, true)
                                            Keys.onEscapePressed: root.finishInlineEdit(row.modelData, jamatInput.text, false)
                                            onEditingFinished: {
                                                if (row.isEditingRow)
                                                    root.finishInlineEdit(row.modelData, jamatInput.text, true);
                                            }
                                        }

                                        MouseArea {
                                            id: jamatMouse

                                            anchors.fill: parent
                                            visible: !row.isEditingRow
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            enabled: root.liveFetch
                                            onClicked: root.beginInlineEdit(row.modelData)
                                        }
                                    }
                                }

                                // Reminder stepper (- / offset / +), values clamped to [-60, 0]
                                Item {
                                    width: 78
                                    height: 22
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        visible: !row.isOptional
                                        anchors.fill: parent
                                        radius: 6
                                        color: row.remOffset < 0
                                            ? root.withAlpha(root.primaryColor, 0.14)
                                            : root.withAlpha(root.surfaceContainerColor, 0.85)
                                        border.width: 1
                                        border.color: row.remOffset < 0
                                            ? root.withAlpha(root.primaryColor, 0.38)
                                            : root.withAlpha(root.borderColor, 0.65)
                                        opacity: row.hasJamat ? 1.0 : 0.4

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 21
                                            height: parent.height
                                            radius: 6
                                            color: minusMouse.containsMouse && minusMouse.enabled
                                                ? root.withAlpha(root.primaryColor, 0.22)
                                                : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "−"
                                                color: minusMouse.enabled ? root.textColor : root.withAlpha(root.subtextColor, 0.4)
                                                font.family: root.fontFamily
                                                font.pixelSize: 13
                                                font.weight: Font.Bold
                                            }

                                            MouseArea {
                                                id: minusMouse

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                enabled: root.liveFetch && row.hasJamat && row.remOffset > -60
                                                onClicked: root.adjustReminder(row.modelData, -1)
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: row.remOffset === 0 ? "0" : (row.remOffset + "m")
                                            color: row.remOffset < 0 ? root.primaryColor : root.subtextColor
                                            font.family: root.fontFamily
                                            font.pixelSize: 10
                                            font.weight: row.remOffset < 0 ? Font.Bold : Font.Medium
                                        }

                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 21
                                            height: parent.height
                                            radius: 6
                                            color: plusMouse.containsMouse && plusMouse.enabled
                                                ? root.withAlpha(root.primaryColor, 0.22)
                                                : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: "+"
                                                color: plusMouse.enabled ? root.textColor : root.withAlpha(root.subtextColor, 0.4)
                                                font.family: root.fontFamily
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                            }

                                            MouseArea {
                                                id: plusMouse

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                enabled: root.liveFetch && row.hasJamat && row.remOffset < 0
                                                onClicked: root.adjustReminder(row.modelData, 1)
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: !root.hasTimings
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.showJamat ? 120 : 52
                                height: 10
                                radius: 5
                                color: root.withAlpha(root.subtextColor, 0.35)
                            }
                        }
                    }
                }
            }
        }
    }
}
