import QtQuick
import QtTest
import Quickshell.Io
import ".." as Core

TestCase {
    id: tc
    name: "SalahWidgetTests"

    Core.SalahWidget {
        id: w
        liveFetch: false
        persistLocalPrefs: false
        enableNotifications: true
    }

    SignalSpy {
        id: reminderSpy
        target: w
        signalName: "reminderOffsetChanged"
    }

    SignalSpy {
        id: jamatSpy
        target: w
        signalName: "jamatTimeChanged"
    }

    function sampleTimings() {
        return {
            "Fajr": "05:23",
            "Sunrise": "06:39",
            "Dhuhr": "12:20",
            "Asr": "15:36",
            "Maghrib": "18:01",
            "Isha": "19:17"
        };
    }

    function init() {
        ProcessRecorder.reset();
        reminderSpy.clear();
        jamatSpy.clear();
        w.liveFetch = false;
        w.persistLocalPrefs = false;
        w.showJamat = false;
        w.use12Hour = true;
        w.autoLocation = true;
        w.city = "";
        w.country = "";
        w.method = 1;
        w.school = 0;
        w.tune = "0,0,0,0,0,0,0,0,0";
        w.timings = sampleTimings();
        w.locationTimezone = "Asia/Kolkata";
        w.locationOffsetMin = 330;
        w.hasLocationOffset = true;
        w.todayKey = "2026-12-26";
        w.cachedDateKey = "2026-12-26";
        w.cachedQueryKey = "auto|1|0|0,0,0,0,0,0,0,0,0";
        w.jamatTimes = { "Fajr": "", "Dhuhr": "", "Asr": "", "Maghrib": "", "Isha": "" };
        w.reminderOffsets = { "Fajr": 0, "Dhuhr": 0, "Asr": 0, "Maghrib": 0, "Isha": 0 };
        w.reminderSoundEnabled = false;
        w.reminderSoundPath = "";
        w.hasNotifySend = true;
        w.detectedSoundPlayer = "pw-play";
        w.toolCheckDone = true;
        w.errorText = "";
        w._firedReminders = ({});
    }

    function test_stripTimeSuffix() {
        compare(w.stripTimeSuffix("05:23 (IST)"), "05:23");
        compare(w.stripTimeSuffix("5:09 (GMT)"), "05:09");
        compare(w.stripTimeSuffix("18:01"), "18:01");
        compare(w.stripTimeSuffix("  23:59 "), "23:59");
        compare(w.stripTimeSuffix("invalid"), "");
        compare(w.stripTimeSuffix(""), "");
        compare(w.stripTimeSuffix(null), "");
    }

    function test_formatDisplayTime() {
        w.use12Hour = true;
        compare(w.formatDisplayTime("00:00"), "12:00 AM");
        compare(w.formatDisplayTime("05:23"), "5:23 AM");
        compare(w.formatDisplayTime("12:00"), "12:00 PM");
        compare(w.formatDisplayTime("13:05"), "1:05 PM");
        compare(w.formatDisplayTime("23:59"), "11:59 PM");
        compare(w.formatDisplayTime("bad"), "--:--");

        w.use12Hour = false;
        compare(w.formatDisplayTime("00:00"), "00:00");
        compare(w.formatDisplayTime("05:23"), "05:23");
        compare(w.formatDisplayTime("13:05"), "13:05");
        compare(w.formatDisplayTime("23:59"), "23:59");
    }

    function test_formatEditableTime() {
        w.use12Hour = true;
        compare(w.formatEditableTime("05:23"), "5:23");
        compare(w.formatEditableTime("13:00"), "1:00");
        compare(w.formatEditableTime("00:15"), "12:15");
        compare(w.formatEditableTime("12:30"), "12:30");

        w.use12Hour = false;
        compare(w.formatEditableTime("05:23"), "05:23");
        compare(w.formatEditableTime("13:00"), "13:00");
        compare(w.formatEditableTime("00:15"), "00:15");
    }

    function test_formatCountdown() {
        compare(w.formatCountdown(-1), "--");
        compare(w.formatCountdown(0), "Now");
        compare(w.formatCountdown(1), "in 1m");
        compare(w.formatCountdown(42), "in 42m");
        compare(w.formatCountdown(60), "in 1h");
        compare(w.formatCountdown(134), "in 2h 14m");
    }

    function test_formatTimeInput_autoColon_and_backspace() {
        // 12h smart auto-colon
        compare(w.formatTimeInput("5", "", true), "5:");
        compare(w.formatTimeInput("2", "", true), "2:");
        compare(w.formatTimeInput("1", "", true), "1");
        compare(w.formatTimeInput("12", "1", true), "12:");
        compare(w.formatTimeInput("18", "1", true), "18:");
        compare(w.formatTimeInput("0", "", true), "0");
        compare(w.formatTimeInput("05", "0", true), "05:");

        // 24h smart auto-colon
        compare(w.formatTimeInput("2", "", false), "2");
        compare(w.formatTimeInput("20", "2", false), "20:");
        compare(w.formatTimeInput("3", "", false), "3:");
        compare(w.formatTimeInput("6", "", false), "6:");

        // Backspace never traps the user
        compare(w.formatTimeInput("5", "5:", true), "5");
        compare(w.formatTimeInput("", "5", true), "");
        compare(w.formatTimeInput("12", "12:", false), "12");
        compare(w.formatTimeInput("1", "12", false), "1");

        // Duplicate/leading colons & invalid characters stripped
        compare(w.formatTimeInput("5::45", "5:", true), "5:45");
        compare(w.formatTimeInput(":5", "", true), "5:");
        compare(w.formatTimeInput("5ab4", "5", true), "5:4");
        compare(w.formatTimeInput("545", "", true), "5:45");
        compare(w.formatTimeInput("1830", "", false), "18:30");
    }

    function test_normalizeJamatTime_smartAmPm() {
        // Fajr always AM
        compare(w.normalizeJamatTime("545", "Fajr"), "05:45");
        compare(w.normalizeJamatTime("05:45", "Fajr"), "05:45");
        compare(w.normalizeJamatTime("1230", "Fajr"), "00:30");

        // Dhuhr proximity (start 12:20)
        compare(w.normalizeJamatTime("115", "Dhuhr"), "13:15");
        compare(w.normalizeJamatTime("1245", "Dhuhr"), "12:45");
        compare(w.normalizeJamatTime("1315", "Dhuhr"), "13:15");
        w.timings = Object.assign({}, sampleTimings(), { "Dhuhr": "11:50" });
        compare(w.normalizeJamatTime("1155", "Dhuhr"), "11:55");

        // Asr, Maghrib, Isha PM + explicit 24h
        w.timings = sampleTimings();
        compare(w.normalizeJamatTime("400", "Asr"), "16:00");
        compare(w.normalizeJamatTime("1600", "Asr"), "16:00");
        compare(w.normalizeJamatTime("610", "Maghrib"), "18:10");
        compare(w.normalizeJamatTime("18:10", "Maghrib"), "18:10");
        compare(w.normalizeJamatTime("830", "Isha"), "20:30");
        compare(w.normalizeJamatTime("20:30", "Isha"), "20:30");

        // Late Isha midnight wrap
        w.timings = Object.assign({}, sampleTimings(), { "Isha": "21:30" });
        compare(w.normalizeJamatTime("1205", "Isha"), "00:05");

        // Invalid & incomplete inputs rejected
        compare(w.normalizeJamatTime("25:00", "Isha"), "");
        compare(w.normalizeJamatTime("5:99", "Fajr"), "");
        compare(w.normalizeJamatTime("12", "Dhuhr"), "");
        compare(w.normalizeJamatTime("abc", "Asr"), "");
        compare(w.normalizeJamatTime("", "Fajr"), "");
    }

    function test_computeNextPrayer_crossTimezone_regression() {
        // London GMT timings: Fajr 06:01, Dhuhr 12:01, Asr 13:40, Maghrib 15:57, Isha 18:01
        const london = {
            "Fajr": "06:01",
            "Sunrise": "08:06",
            "Dhuhr": "12:01",
            "Asr": "13:40",
            "Maghrib": "15:57",
            "Isha": "18:01"
        };
        // Exact instant: 2026-12-26 16:15 UTC == 21:45 IST == 16:15 GMT in London
        const instant = new Date(Date.UTC(2026, 11, 26, 16, 15, 0));

        // With London offset (0): next MUST be Isha @ 18:01 in 1h 46m (106m), NOT tomorrow Fajr
        const res = w.computeNextPrayer(london, instant, 0, true, ({}), false);
        compare(res.name, "Isha");
        compare(res.time, "18:01");
        compare(res.diff, 106);
        compare(res.tomorrow, false);
        compare(res.isJamat, false);

        // Post-Isha rollover in UTC+0: 19:00 UTC -> tomorrow Fajr 06:01 (11h 1m = 661m)
        const late = new Date(Date.UTC(2026, 11, 26, 19, 0, 0));
        const roll = w.computeNextPrayer(london, late, 0, true, ({}), false);
        compare(roll.name, "Fajr");
        compare(roll.tomorrow, true);
        compare(roll.diff, 661);
    }

    function test_computeNextPrayer_jamatMode() {
        const jamat = { "Fajr": "05:45", "Dhuhr": "13:00", "Asr": "16:15", "Maghrib": "18:15", "Isha": "20:00" };
        // Between Maghrib start (18:01) and Maghrib jamat (18:15) -> 18:05 IST == 12:35 UTC
        const between = new Date(Date.UTC(2026, 11, 26, 12, 35, 0));
        const res = w.computeNextPrayer(sampleTimings(), between, 330, true, jamat, true);
        compare(res.name, "Maghrib");
        compare(res.time, "18:15");
        compare(res.isJamat, true);
        compare(res.diff, 10);
        compare(res.tomorrow, false);

        // Exact jamat minute -> Now (0)
        const exact = new Date(Date.UTC(2026, 11, 26, 12, 45, 0));
        const nowRes = w.computeNextPrayer(sampleTimings(), exact, 330, true, jamat, true);
        compare(nowRes.name, "Maghrib");
        compare(nowRes.diff, 0);
        compare(w.formatCountdown(nowRes.diff), "Now");

        // After Isha jamat (20:05 IST == 14:35 UTC) -> tomorrow Fajr jamat 05:45 (580m)
        const after = new Date(Date.UTC(2026, 11, 26, 14, 35, 0));
        const nextDay = w.computeNextPrayer(sampleTimings(), after, 330, true, jamat, true);
        compare(nextDay.name, "Fajr");
        compare(nextDay.time, "05:45");
        compare(nextDay.isJamat, true);
        compare(nextDay.tomorrow, true);
        compare(nextDay.diff, 580);
    }

    function test_reminderOffset_clamping_and_signals() {
        compare(w.getReminderOffset("Fajr"), 0);
        w.adjustReminder("Fajr", 1);
        compare(w.getReminderOffset("Fajr"), 0); // never positive
        compare(reminderSpy.count, 0);

        w.adjustReminder("Fajr", -1);
        compare(w.getReminderOffset("Fajr"), -1);
        compare(reminderSpy.count, 1);

        w.adjustReminder("Fajr", -100);
        compare(w.getReminderOffset("Fajr"), -60); // clamped at -60
        compare(reminderSpy.count, 2);

        w.adjustReminder("Fajr", 1);
        compare(w.getReminderOffset("Fajr"), -59);

        w.adjustReminder("Fajr", 100);
        compare(w.getReminderOffset("Fajr"), 0); // clamped at 0
    }

    function test_checkReminders_and_dedupe_and_sound() {
        w.liveFetch = true;
        w.showJamat = true;
        w.jamatTimes = { "Fajr": "05:45", "Dhuhr": "13:00", "Asr": "16:15", "Maghrib": "18:15", "Isha": "20:00" };
        w.reminderOffsets = { "Fajr": 0, "Dhuhr": 0, "Asr": 0, "Maghrib": -10, "Isha": 0 };

        // 18:05 IST == 12:35 UTC -> Maghrib jamat 18:15 + (-10) = 18:05
        const triggerTime = new Date(Date.UTC(2026, 11, 26, 12, 35, 0));
        w.checkReminders(triggerTime);
        compare(ProcessRecorder.commands.length, 1);
        compare(ProcessRecorder.commands[0][0], "notify-send");
        compare(ProcessRecorder.commands[0][5], "Maghrib Jamat in 10 min");

        // Second check in same minute MUST dedupe
        w.checkReminders(triggerTime);
        compare(ProcessRecorder.commands.length, 1);

        // Enable sound and test next day rollover clearing dedupe
        ProcessRecorder.reset();
        w._firedReminders = ({});
        w.reminderSoundEnabled = true;
        w.checkReminders(triggerTime);
        compare(ProcessRecorder.commands.length, 2);
        compare(ProcessRecorder.commands[0][0], "notify-send");
        compare(ProcessRecorder.commands[1][0], "pw-play");
        compare(ProcessRecorder.commands[1][1], "/usr/share/sounds/freedesktop/stereo/bell.oga");
    }

    function test_parseCachedPayload_and_corrupt() {
        compare(w.parseCachedPayload(""), false);
        compare(w.parseCachedPayload("{not json"), false);
        compare(w.parseCachedPayload(JSON.stringify({ "timings": {} })), false);

        const validPayload = JSON.stringify({
            "dateKey": "2026-12-26",
            "queryKey": "auto|1|0|0,0,0,0,0,0,0,0,0",
            "timings": {
                "Fajr": "05:23 (IST)",
                "Sunrise": "06:39 (IST)",
                "Dhuhr": "12:20 (IST)",
                "Asr": "15:36 (IST)",
                "Maghrib": "18:01 (IST)",
                "Isha": "19:17 (IST)"
            },
            "hijriDate": "17 Rajab 1448 AH",
            "gregorianDate": "26 Dec 2026",
            "detectedCity": "Bengaluru",
            "detectedCountry": "India",
            "locationTimezone": "Asia/Kolkata",
            "locationOffsetMin": 330,
            "locationSource": "ip"
        });
        w.now = new Date(Date.UTC(2026, 11, 26, 10, 0, 0));
        compare(w.parseCachedPayload(validPayload), true);
        compare(w.timings.Fajr, "05:23");
        compare(w.locationTimezone, "Asia/Kolkata");
        compare(w.locationOffsetMin, 330);
        compare(w.hasLocationOffset, true);
        compare(w.cacheMatchesToday, true);

        // Old cache missing locationTimezone must NOT match today
        const oldCache = JSON.stringify({
            "dateKey": "2026-12-26",
            "queryKey": "auto|1|0|0,0,0,0,0,0,0,0,0",
            "timings": sampleTimings()
        });
        compare(w.parseCachedPayload(oldCache), true);
        compare(w.locationTimezone, "");
        compare(w.cacheMatchesToday, false);
    }

    function test_handleApiResponse_errors_and_valid() {
        w.handleApiResponse("", "2026-12-26", "auto|1|0|0,0,0,0,0,0,0,0,0", "Bengaluru", "India", "ip");
        compare(w.errorText, "Empty response from prayer API.");

        w.handleApiResponse("{broken", "2026-12-26", "auto|1|0|0,0,0,0,0,0,0,0,0", "Bengaluru", "India", "ip");
        compare(w.errorText, "Could not parse prayer times.");

        w.handleApiResponse(JSON.stringify({ "code": 500, "data": null }), "2026-12-26", "k", "B", "I", "ip");
        compare(w.errorText, "Invalid prayer times response.");

        const ok = JSON.stringify({
            "code": 200,
            "data": {
                "timings": sampleTimings(),
                "date": {
                    "hijri": { "day": "17", "month": { "en": "Rajab" }, "year": "1448" },
                    "gregorian": { "day": "26", "month": { "en": "December" }, "year": "2026" }
                },
                "meta": { "timezone": "Europe/London" }
            }
        });
        w.handleApiResponse(ok, "2026-12-26", "manual:London|Great Britain|1|0|0,0,0,0,0,0,0,0,0", "London", "Great Britain", "manual");
        compare(w.errorText, "");
        compare(w.hijriDate, "17 Rajab 1448 AH");
        compare(w.gregorianDate, "26 Dec 2026");
        compare(w.locationTimezone, "Europe/London");
    }

    function test_buildApiUrl() {
        w.method = 1;
        w.school = 0;
        w.tune = "0,0,0,0,0,0,0,0,0";
        const byCity = w.buildApiUrl("New York", "United States");
        verify(byCity.indexOf("/v1/timingsByCity?city=New%20York&country=United%20States") >= 0);

        const byAddr = w.buildApiUrl("Warsaw", "");
        verify(byAddr.indexOf("/v1/timingsByAddress?address=Warsaw") >= 0);
    }

    function test_parseOffsetMinutes() {
        compare(w.parseOffsetMinutes("+0530"), 330);
        compare(w.parseOffsetMinutes("+0000"), 0);
        compare(w.parseOffsetMinutes("-0500"), -300);
        compare(w.parseOffsetMinutes("bad"), null);
    }

    function test_friday_jumuah_label_and_override() {
        // 2026-12-25 is a Friday (11:00 IST == 05:30 UTC)
        w.now = new Date(Date.UTC(2026, 11, 25, 5, 30, 0));
        w.locationOffsetMin = 330;
        w.hasLocationOffset = true;
        w.enableJumuah = true;
        w.showJamat = true;
        compare(w.isFriday, true);
        compare(w.displayPrayerName("Dhuhr"), "Jumu'ah");

        // Falls back to Dhuhr jamat when Jumuah override is blank
        w.jamatTimes = { "Fajr": "05:45", "Dhuhr": "13:00", "Jumuah": "", "Asr": "16:15", "Maghrib": "18:15", "Isha": "20:00" };
        compare(w.getJamatTime("Dhuhr"), "13:00");

        // Uses Jumuah override on Friday
        w.jamatTimes = { "Fajr": "05:45", "Dhuhr": "13:00", "Jumuah": "13:30", "Asr": "16:15", "Maghrib": "18:15", "Isha": "20:00" };
        compare(w.getJamatTime("Dhuhr"), "13:30");

        const res = w.computeNextPrayer(sampleTimings(), w.now, 330, true, w.jamatTimes, true, true);
        compare(res.name, "Dhuhr");
        compare(res.time, "13:30");
        compare(res.isJamat, true);
        compare(w.displayPrayerName(res.name), "Jumu'ah");

        // Friday reminder notification uses "Jumu'ah"
        w.liveFetch = true;
        w.todayKey = "2026-12-25";
        w.reminderOffsets = { "Fajr": 0, "Dhuhr": -10, "Asr": 0, "Maghrib": 0, "Isha": 0 };
        w.checkReminders(new Date(Date.UTC(2026, 11, 25, 7, 50, 0))); // 13:20 IST == 13:30 - 10m
        compare(ProcessRecorder.commands.length, 1);
        compare(ProcessRecorder.commands[0][5], "Jumu'ah Jamat in 10 min");

        // On Saturday (2026-12-26), regular Dhuhr is used again
        w.liveFetch = false;
        w.now = new Date(Date.UTC(2026, 11, 26, 5, 30, 0));
        compare(w.isFriday, false);
        compare(w.displayPrayerName("Dhuhr"), "Dhuhr");
        compare(w.getJamatTime("Dhuhr"), "13:00");
    }

    function test_hijri_offset_and_rollover() {
        const rajab30 = { "day": 30, "month": 7, "monthEn": "Rajab", "year": 1448 };
        compare(w.adjustHijriDate(rajab30, 0), "30 Rajab 1448 AH");
        compare(w.adjustHijriDate(rajab30, 1), "1 Sha'ban 1448 AH");
        compare(w.adjustHijriDate(rajab30, 2), "2 Sha'ban 1448 AH");
        compare(w.adjustHijriDate(rajab30, -1), "29 Rajab 1448 AH");

        // Year boundary forward: 29 Dhu al-Hijjah 1448 -> 1 Muharram 1449
        const endYear = { "day": 29, "month": 12, "monthEn": "Dhu al-Hijjah", "year": 1448 };
        compare(w.adjustHijriDate(endYear, 1), "1 Muharram 1449 AH");

        // Year boundary backward: 1 Muharram 1449 -> 29 Dhu al-Hijjah 1448
        const startYear = { "day": 1, "month": 1, "monthEn": "Muharram", "year": 1449 };
        compare(w.adjustHijriDate(startYear, -1), "29 Dhu al-Hijjah 1448 AH");

        // Clamped to -2..+2
        compare(w.adjustHijriDate(rajab30, 10), "2 Sha'ban 1448 AH");
        compare(w.adjustHijriDate(rajab30, -10), "28 Rajab 1448 AH");
    }

    function test_extra_timings_and_sunrise_toggles() {
        w.showSunrise = true;
        w.showImsak = false;
        w.showSunset = false;
        w.showMidnight = false;
        w.showFirstthird = false;
        w.showLastthird = false;
        compare(w.visibleScheduleKeys.length, 6);

        w.showSunrise = false;
        compare(w.visibleScheduleKeys.length, 5);
        verify(w.visibleScheduleKeys.indexOf("Sunrise") < 0);

        w.showImsak = true;
        compare(w.visibleScheduleKeys.length, 6);
        verify(w.visibleScheduleKeys.indexOf("Imsak") === 0);

        w.showSunrise = true;
        w.showSunset = true;
        w.showMidnight = true;
        w.showFirstthird = true;
        w.showLastthird = true;
        compare(w.visibleScheduleKeys.length, 11);
        verify(w.visibleScheduleKeys.indexOf("Imsak") === 0);
        verify(w.visibleScheduleKeys.indexOf("Lastthird") === 10);
        compare(w.displayPrayerName("Firstthird"), "First Third");
        compare(w.displayPrayerName("Lastthird"), "Last Third");
        compare(w.isObligatory("Imsak"), false);
        compare(w.isObligatory("Midnight"), false);
        compare(w.isObligatory("Fajr"), true);
    }

    function test_visible_rows_slider_and_height() {
        w.compactPill = false;
        w.showJamat = false;
        w.showSunrise = true;
        w.showImsak = false;
        w.showSunset = false;
        w.showMidnight = false;
        w.showFirstthird = false;
        w.showLastthird = false;
        w.maxVisibleRows = 0;
        compare(w.shownRowCount, 6);
        compare(w.computedHeight, 340);

        // Clamp down to 3 rows -> exact shrunk height (146 + 3*29 + 2*3 + 5 = 244)
        w.maxVisibleRows = 3;
        compare(w.shownRowCount, 3);
        compare(w.computedHeight, 244);

        // Clamp above max (6) -> stays at 6
        w.maxVisibleRows = 20;
        compare(w.shownRowCount, 6);
        compare(w.computedHeight, 340);

        // Jamat mode with 1 row (146 + 24 + 30 + 7 = 207)
        w.showJamat = true;
        w.maxVisibleRows = 1;
        compare(w.shownRowCount, 1);
        compare(w.computedHeight, 207);

        // Jamat mode with all 6 rows
        w.maxVisibleRows = 0;
        compare(w.computedHeight, 372);
    }

    function test_pill_mode_dimensions_and_labels() {
        w.compactPill = false;
        w.showJamat = false;
        w.maxVisibleRows = 0;
        w.showSunrise = true;
        w.showImsak = false;
        w.showSunset = false;
        w.showMidnight = false;
        w.showFirstthird = false;
        w.showLastthird = false;
        compare(w.implicitWidth, 300);
        compare(w.implicitHeight, 340);

        w.showJamat = true;
        compare(w.implicitWidth, 396);
        compare(w.implicitHeight, 372);

        w.compactPill = true;
        compare(w.implicitWidth, 312);
        compare(w.implicitHeight, 56);

        // Pill automatically switches between Start and Jamat per prayer when any jamat time is entered
        w.now = new Date(Date.UTC(2026, 11, 26, 13, 0, 0)); // 18:30 IST -> next is Isha (start 19:17)
        w.jamatTimes = { "Fajr": "", "Dhuhr": "", "Jumuah": "", "Asr": "", "Maghrib": "", "Isha": "" };
        compare(w.nextPrayerName, "Isha");
        compare(w.nextIsJamat, false);

        w.jamatTimes = { "Fajr": "", "Dhuhr": "", "Jumuah": "", "Asr": "", "Maghrib": "", "Isha": "20:00" };
        compare(w.nextPrayerName, "Isha");
        compare(w.nextPrayerTime, "20:00");
        compare(w.nextIsJamat, true);
    }
}
