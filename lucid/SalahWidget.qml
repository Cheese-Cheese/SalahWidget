import QtQuick
import qs
import "../lucidsalah" as SalahCore

// Thin Lucid WidgetBody adapter around the decoupled SalahWidget core.
// Keeps SalahWidget.qml zero-dependency and standalone-compatible while
// inheriting Lucid's Material 3 palette, font, tone swatches, and lifecycle.
WidgetBody {
    id: w

    defaultTone: "surface"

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

    // Optional per-option subtitle shown inside Lucid's right-click edit menu
    readonly property var optionHints: ({
        "autoLocation": w._locationHint
    })

    SalahCore.SalahWidget {
        id: core

        anchors.fill: parent
        drawBackground: false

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

        // Avoid duplicate network requests across monitors or gallery previews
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
            "Isha": "19:17"
        }) : null
        fallbackHijriDate: w.preview ? "17 Rajab 1448 AH" : ""
    }
}
