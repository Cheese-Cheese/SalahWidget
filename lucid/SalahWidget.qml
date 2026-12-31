import QtQuick
import qs
import "../lucidsalah" as SalahCore

// Thin Lucid WidgetBody adapter around the decoupled SalahWidget core.
// Keeps SalahWidget.qml zero-dependency and standalone-compatible while
// inheriting Lucid's Material 3 palette, font, tone swatches, and lifecycle.
WidgetBody {
    id: w

    defaultTone: "surface"
    pill: w.variant === "pill"

    readonly property bool isPillVariant: w.variant === "pill"
    readonly property bool isJamatVariant: w.variant === "jamat"
    readonly property bool isJamatEnabled: w.isJamatVariant || w.isPillVariant
    readonly property real preferredHeight: core.computedHeight

    readonly property string _locationHint: {
        const parts = [];
        if (core.detectedCity !== "")
            parts.push(core.detectedCity);
        if (core.detectedCountry !== "")
            parts.push(core.detectedCountry);
        const loc = parts.join(", ");
        if (w.opt("autoLocation") !== false) {
            if (core.fetching && loc === "")
                return "Detecting location...";
            if (loc !== "")
                return core.locationSource === "timezone" ? loc + " (from timezone)" : loc;
            return "Detecting on next refresh";
        }
        return loc !== "" ? "Using manual: " + loc : "Manual override";
    }

    readonly property var _parsedReminderOffsets: {
        const defaults = { "Fajr": 0, "Dhuhr": 0, "Asr": 0, "Maghrib": 0, "Isha": 0 };
        const raw = w.opt("reminderOffsetsJson");
        if (!raw || typeof raw !== "string" || raw.trim() === "")
            return defaults;
        try {
            const parsed = JSON.parse(raw);
            if (!parsed || typeof parsed !== "object")
                return defaults;
            for (const k in defaults) {
                const n = parseInt(parsed[k], 10);
                if (!isNaN(n))
                    defaults[k] = Math.max(-60, Math.min(0, n));
            }
        } catch (e) {
        }
        return defaults;
    }

    // Optional per-option subtitles shown inside Lucid's right-click edit menu
    readonly property var optionHints: ({
        "autoLocation": w._locationHint,
        "reminderSound": core.soundStatusText
    })

    // Dynamic visibility hook consulted by WidgetMenu.qml
    function optionVisible(opt) {
        if (!opt || !opt.key)
            return true;
        const k = opt.key;
        if (k === "city" || k === "country")
            return w.opt("autoLocation") !== true;
        if (k.startsWith("jamat") || k === "reminderSound")
            return w.isJamatEnabled;
        if (k === "reminderSoundPath")
            return w.isJamatEnabled && w.opt("reminderSound") === true;
        if (k === "visibleRows" || k === "showSunrise" || k === "showImsak" || k === "showSunset" || k === "showMidnight" || k === "showFirstthird" || k === "showLastthird" || k === "hijriOffset")
            return !w.isPillVariant;
        return true;
    }

    // Collapsible section labels & live summaries consulted by WidgetMenu.qml
    function optionGroupLabel(groupId) {
        if (groupId === "jamat")
            return I18n.tr("Jamat timings");
        if (groupId === "extras")
            return I18n.tr("Extra timings");
        return String(groupId || "");
    }

    function optionGroupSummary(groupId) {
        if (groupId === "jamat") {
            const keys = ["jamatFajr", "jamatDhuhr", "jamatJumuah", "jamatAsr", "jamatMaghrib", "jamatIsha"];
            let count = 0;
            for (let i = 0; i < keys.length; i++) {
                const v = w.opt(keys[i]);
                if (v !== undefined && String(v).trim() !== "")
                    count += 1;
            }
            return count > 0 ? I18n.tr("%1 set", count) : I18n.tr("None set");
        }
        if (groupId === "extras") {
            const flags = [
                w.opt("showSunrise") !== false,
                w.opt("showImsak") === true,
                w.opt("showSunset") === true,
                w.opt("showMidnight") === true,
                w.opt("showFirstthird") === true,
                w.opt("showLastthird") === true
            ];
            let count = 0;
            for (let i = 0; i < flags.length; i++) {
                if (flags[i])
                    count += 1;
            }
            return count > 0 ? I18n.tr("%1 on", count) : I18n.tr("None");
        }
        return "";
    }

    // Dynamic slider bounds consulted by WidgetMenu.qml
    function sliderBounds(key) {
        if (key === "visibleRows") {
            return {
                "from": 1,
                "to": Math.max(1, core.visibleScheduleKeys.length),
                "step": 1
            };
        }
        return null;
    }

    // Optional per-option normalizer invoked by WidgetMenu before persisting text options
    function normalizeOptionValue(key, raw) {
        if (typeof key === "string" && key.startsWith("jamat")) {
            const prayer = key.slice(5);
            return core.normalizeJamatTime(raw, prayer);
        }
        return String(raw || "").trim();
    }

    // Optional per-option display formatter (unfocused view vs focused editable view)
    function formatOptionDisplay(key, raw, focused) {
        if (typeof key === "string" && key.startsWith("jamat")) {
            const prayer = key.slice(5);
            const norm = core.normalizeJamatTime(raw, prayer);
            if (norm === "")
                return "";
            return focused ? core.formatEditableTime(norm) : core.formatDisplayTime(norm);
        }
        return String(raw || "");
    }

    // Optional per-option smart auto-colon formatter delegated from WidgetMenu
    function formatOptionInput(key, raw, prevRaw) {
        if (typeof key === "string" && key.startsWith("jamat"))
            return core.formatTimeInput(raw, prevRaw, core.use12Hour);
        return String(raw || "");
    }

    // Optional per-option action button exposed on switch rows in WidgetMenu
    function optionActionLabel(key) {
        return key === "reminderSound" ? "Test" : "";
    }

    function triggerOptionAction(key) {
        if (key === "reminderSound")
            core.sendTestNotification();
    }

    SalahCore.SalahWidget {
        id: core

        anchors.fill: parent
        drawBackground: false
        persistLocalPrefs: false

        // Switch between compact card, minimal pill, and expanded Masjid Jamat layout
        compactPill: w.isPillVariant
        showJamat: w.isJamatEnabled
        maxVisibleRows: {
            const raw = w.opt("visibleRows");
            const n = parseInt(String(raw !== undefined ? raw : "0"), 10);
            return isNaN(n) ? 0 : Math.max(0, n);
        }
        showSunrise: w.opt("showSunrise") !== false
        showImsak: w.opt("showImsak") === true
        showSunset: w.opt("showSunset") === true
        showMidnight: w.opt("showMidnight") === true
        showFirstthird: w.opt("showFirstthird") === true
        showLastthird: w.opt("showLastthird") === true
        hijriOffset: {
            const off = parseInt(String(w.opt("hijriOffset") || "0"), 10);
            return isNaN(off) ? 0 : Math.max(-2, Math.min(2, off));
        }
        enableJumuah: w.opt("enableJumuah") !== false

        jamatTimes: ({
            "Fajr": String(w.opt("jamatFajr") || ""),
            "Dhuhr": String(w.opt("jamatDhuhr") || ""),
            "Jumuah": String(w.opt("jamatJumuah") || ""),
            "Asr": String(w.opt("jamatAsr") || ""),
            "Maghrib": String(w.opt("jamatMaghrib") || ""),
            "Isha": String(w.opt("jamatIsha") || "")
        })
        reminderOffsets: w._parsedReminderOffsets
        reminderSoundEnabled: w.opt("reminderSound") === true
        reminderSoundPath: String(w.opt("reminderSoundPath") || "")

        onJamatTimeChanged: (prayer, hhmm) => {
            w.setOpt("jamat" + prayer, hhmm);
        }

        onReminderOffsetChanged: (prayer, offset) => {
            const next = Object.assign({}, w._parsedReminderOffsets);
            next[prayer] = offset;
            w.setOpt("reminderOffsetsJson", JSON.stringify(next));
        }

        onEditStarted: w.beginEdit()
        onEditEnded: w.endEdit()

        // Location & calculation options (editable right from Lucid's right-click menu or IPC)
        autoLocation: w.opt("autoLocation") !== false
        city: {
            const c = w.opt("city");
            return c !== undefined ? String(c) : "";
        }
        country: {
            const c = w.opt("country");
            return c !== undefined ? String(c) : "";
        }
        method: {
            const m = Number(w.opt("method"));
            return isNaN(m) ? 1 : m;
        }
        school: {
            const s = Number(w.opt("school"));
            return isNaN(s) ? 0 : s;
        }
        tune: {
            const t = w.opt("tune");
            return (t !== undefined && String(t).trim() !== "") ? String(t) : "0,0,0,0,0,0,0,0,0";
        }

        // Follow Lucid's 12/24h setting unless overridden on the card
        use12Hour: {
            const mode = w.opt("hourMode");
            if (mode === "12")
                return true;
            if (mode === "24")
                return false;
            return !Prefs.clock24h;
        }

        // Avoid duplicate network requests & notifications across monitors or gallery previews
        liveFetch: !w.preview && w.live

        // Dynamic Material 3 tokens from Lucid's Theme & per-card tone swatch
        surfaceColor: "transparent"
        surfaceContainerColor: w.tonal ? Theme.alpha(w.ink, 0.09) : Theme.bgTile
        primaryColor: w.inkAccent
        fgPrimaryColor: w.fgInkAccent
        textColor: w.ink
        subtextColor: w.inkDim
        borderColor: Theme.alpha(w.ink, 0.14)
        fontFamily: Theme.fontFamily
        cornerRadius: Math.max(Theme.rad(12), w.corner - Theme.dp(6))

        // Static sample fallback for the Edit Mode widget picker before any cache exists
        fallbackTimings: w.preview ? ({
            "Fajr": "05:23",
            "Sunrise": "06:39",
            "Dhuhr": "12:20",
            "Asr": "15:36",
            "Maghrib": "18:01",
            "Isha": "19:17",
            "Imsak": "05:13",
            "Sunset": "18:01",
            "Midnight": "00:20",
            "Firstthird": "22:14",
            "Lastthird": "02:27"
        }) : null
        fallbackJamatTimes: w.preview ? ({
            "Fajr": "05:45",
            "Dhuhr": "13:00",
            "Jumuah": "13:30",
            "Asr": "16:15",
            "Maghrib": "18:10",
            "Isha": "20:00"
        }) : null
        fallbackHijriDate: w.preview ? "22 Rajab 1448 AH" : ""
    }
}
