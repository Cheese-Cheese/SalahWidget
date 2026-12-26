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
    property string cachePath: ""           // Defaults to ~/.cache/quickshell/salah.json if empty
    property bool liveFetch: true           // Set false in preview tiles or secondary outputs
    property bool drawBackground: true      // Set false when embedded in an outer shell card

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

    // Active query identity for cache validation
    readonly property string modeKey: root.autoLocation
        ? "auto"
        : ("manual:" + root.city.trim() + "|" + root.country.trim())
    readonly property string queryKey: root.modeKey + "|" + root.method + "|" + root.school + "|" + root.tune.trim()

    readonly property var scheduleKeys: ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"]
    readonly property var obligatoryKeys: ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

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
    property string gregorianDate: ""
    property bool fetching: false
    property bool cacheLoaded: false
    property string errorText: ""
    property bool _pendingWrite: false
    property string _pendingPayload: ""
    property bool _initialized: false
    property real _spinAngle: 0

    readonly property bool hasTimings: root.timings !== null && typeof root.timings.Fajr === "string"
    readonly property bool cacheMatchesToday: root.hasTimings && root.locationTimezone !== "" && root.cachedDateKey === root.todayKey && root.cachedQueryKey === root.queryKey
    readonly property bool showingStale: root.liveFetch && root.hasTimings && !root.cacheMatchesToday && root.errorText !== ""

    // Next-prayer calculation derived from current minute-of-day in the target location's timezone
    readonly property var nextInfo: root.computeNextPrayer(root.timings, root.now, root.locationOffsetMin, root.hasLocationOffset)
    readonly property string nextPrayerName: root.nextInfo.name
    readonly property string nextPrayerTime: root.nextInfo.time
    readonly property int nextPrayerDiff: root.nextInfo.diff
    readonly property bool nextIsTomorrow: root.nextInfo.tomorrow
    readonly property string countdownText: root.formatCountdown(root.nextPrayerDiff)

    implicitWidth: 300
    implicitHeight: 340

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

    function computeNextPrayer(t, currentDate, offsetMin, hasOffset) {
        if (!t || !t.Fajr || !t.Dhuhr || !t.Asr || !t.Maghrib || !t.Isha) {
            return {
                "name": "",
                "time": "",
                "diff": -1,
                "tomorrow": false
            };
        }
        const nowMin = root.nowMinutesInZone(currentDate, offsetMin, hasOffset);
        for (let i = 0; i < root.obligatoryKeys.length; i++) {
            const name = root.obligatoryKeys[i];
            const pMin = root.toMinutes(t[name]);
            if (pMin >= nowMin) {
                return {
                    "name": name,
                    "time": t[name],
                    "diff": pMin - nowMin,
                    "tomorrow": false
                };
            }
        }
        const fajrMin = root.toMinutes(t.Fajr);
        return {
            "name": "Fajr",
            "time": t.Fajr,
            "diff": fajrMin >= 0 ? (1440 - nowMin + fajrMin) : -1,
            "tomorrow": true
        };
    }

    function isPassed(key) {
        if (!root.hasTimings)
            return false;
        if (root.nextIsTomorrow)
            return true;
        const pMin = root.toMinutes(root.timings[key]);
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
            root.timings = cleaned;
            root.cachedDateKey = typeof parsed.dateKey === "string" ? parsed.dateKey : "";
            root.cachedQueryKey = typeof parsed.queryKey === "string" ? parsed.queryKey : "";
            root.hijriDate = typeof parsed.hijriDate === "string" ? parsed.hijriDate : "";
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

    function saveCache(dateKey, queryKey, timingsObj, hijriStr, gregStr, detCity, detCountry, locTz, locOff, hasOff, locSrc) {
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
            const hijri = json.data.date ? root.formatHijri(json.data.date.hijri) : "";
            const greg = json.data.date ? root.formatGregorian(json.data.date.gregorian) : "";
            const locTz = (json.data.meta && typeof json.data.meta.timezone === "string") ? json.data.meta.timezone : "";
            root.timings = parsed;
            root.locationTimezone = locTz;
            root.todayKey = root.localDateKey(new Date(), root.locationOffsetMin, root.hasLocationOffset);
            root.cachedDateKey = root.todayKey;
            root.cachedQueryKey = reqQueryKey;
            root.hijriDate = hijri;
            root.gregorianDate = greg;
            root.detectedCity = reqCity;
            root.detectedCountry = reqCountry;
            root.locationSource = reqSource;
            root.errorText = "";
            if (locTz !== "")
                root.refreshZoneOffset(locTz);
            root.saveCache(root.todayKey, reqQueryKey, parsed, hijri, greg, reqCity, reqCountry, locTz, root.locationOffsetMin, root.hasLocationOffset, reqSource);
        } catch (e) {
            root.errorText = "Could not parse prayer times.";
        }
    }

    onQueryKeyChanged: {
        if (root._initialized)
            queryDebounce.restart();
    }

    onLiveFetchChanged: {
        if (root._initialized && root.liveFetch)
            root.ensureFresh(false);
    }

    Component.onCompleted: {
        root._initialized = true;
        if (!root.cacheLoaded) {
            root.cacheLoaded = true;
            root.ensureFresh(false);
        }
    }

    // 30s ticker for live countdown + automatic midnight rollover detection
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
            if (rolledOver && root._initialized && root.liveFetch)
                root.startFetch(false);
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
                    root.saveCache(dKey, root.cachedQueryKey, root.timings, root.hijriDate, root.gregorianDate, root.detectedCity, root.detectedCountry, root.locationTimezone, off, true, root.locationSource);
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
        radius: root.cornerRadius
        color: root.drawBackground ? root.surfaceColor : "transparent"
        border.width: root.drawBackground ? 1 : 0
        border.color: root.borderColor
        clip: true

        Column {
            id: layout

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
                        text: root.hijriDate !== ""
                            ? root.hijriDate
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
                            text: root.nextIsTomorrow ? "NEXT PRAYER · TOMORROW" : "NEXT PRAYER"
                            color: root.subtextColor
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                        }

                        Text {
                            width: parent.width
                            text: root.nextPrayerName + " • " + root.formatDisplayTime(root.nextPrayerTime)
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

            // 3. Daily Schedule List (6 Rows)
            Column {
                id: scheduleList

                width: parent.width
                spacing: 3

                Repeater {
                    model: root.scheduleKeys

                    Rectangle {
                        id: row

                        required property string modelData
                        required property int index

                        readonly property bool isSunrise: row.modelData === "Sunrise"
                        readonly property bool isNext: root.hasTimings
                            && !row.isSunrise
                            && !root.nextIsTomorrow
                            && root.nextPrayerName === row.modelData
                        readonly property bool isNextTomorrowRow: root.hasTimings
                            && root.nextIsTomorrow
                            && row.modelData === "Fajr"
                        readonly property bool highlighted: row.isNext || row.isNextTomorrowRow
                        readonly property bool passed: root.hasTimings && !row.highlighted && root.isPassed(row.modelData)

                        width: scheduleList.width
                        height: root.showingStale ? 24 : 29
                        radius: 9
                        color: row.highlighted
                            ? root.withAlpha(root.primaryColor, 0.14)
                            : "transparent"
                        border.width: row.highlighted ? 1 : 0
                        border.color: row.highlighted
                            ? root.withAlpha(root.primaryColor, 0.42)
                            : "transparent"
                        opacity: root.hasTimings
                            ? (row.passed ? 0.48 : (row.isSunrise && !row.highlighted ? 0.72 : 1.0))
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
                                : (row.isSunrise ? "transparent" : root.withAlpha(root.subtextColor, 0.55))
                            border.width: row.isSunrise && !row.highlighted ? 1 : 0
                            border.color: root.withAlpha(root.subtextColor, 0.6)
                        }

                        // Prayer name
                        Text {
                            anchors.left: indicator.right
                            anchors.leftMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData
                            color: row.highlighted
                                ? root.primaryColor
                                : (row.isSunrise ? root.subtextColor : root.textColor)
                            font.family: root.fontFamily
                            font.pixelSize: row.isSunrise ? 12 : 13
                            font.italic: row.isSunrise
                            font.weight: row.highlighted ? Font.Bold : Font.Medium
                        }

                        // Time value or skeleton bar
                        Text {
                            visible: root.hasTimings
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.hasTimings ? root.formatDisplayTime(root.timings[row.modelData]) : "--:--"
                            color: row.highlighted ? root.textColor : root.subtextColor
                            font.family: root.fontFamily
                            font.pixelSize: row.isSunrise ? 12 : 13
                            font.weight: row.highlighted ? Font.Bold : Font.Normal
                        }

                        Rectangle {
                            visible: !root.hasTimings
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 52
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
