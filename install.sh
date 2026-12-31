#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
STANDALONE_DEST="${XDG_CONFIG}/quickshell-salah-widget"
LUCID_DIR="${XDG_CONFIG}/quickshell"
LUCID_CORE_DIR="${LUCID_DIR}/lucidsalah"
LUCID_WIDGETS_DIR="${LUCID_DIR}/lucidwidgets"

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Modes:
  (no args)           Install standalone widget to ~/.config/quickshell-salah-widget/
  --lucid-install     Install and register Salah widget inside Lucid (~/.config/quickshell/)
  --lucid-uninstall   Remove Salah widget files and registrations from Lucid
  -h, --help          Show this help message

Standalone run (without installing):
  qs -p shell.qml
EOF
}

require_cmd() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Error: required command '$1' not found." >&2
        exit 1
    fi
}

install_standalone() {
    require_cmd qs
    require_cmd curl

    mkdir -p "$STANDALONE_DEST"
    cp -f "$SCRIPT_DIR/SalahWidget.qml" "$STANDALONE_DEST/SalahWidget.qml"
    cp -f "$SCRIPT_DIR/shell.qml" "$STANDALONE_DEST/shell.qml"
    mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"

    echo "Installed standalone Salah widget to: $STANDALONE_DEST"
    echo "Run it with:"
    echo "  qs -p \"$STANDALONE_DEST/shell.qml\""
    echo ""
    echo "Auto-location is enabled by default. To enable Jamat times, reminders, or manual location, edit:"
    echo "  $STANDALONE_DEST/SalahWidget.qml"
}

install_lucid() {
    require_cmd python3
    require_cmd curl

    if [[ ! -f "$LUCID_DIR/Widgets.qml" || ! -d "$LUCID_WIDGETS_DIR" ]]; then
        echo "Error: Lucid configuration not found at $LUCID_DIR" >&2
        echo "Run './install.sh' without flags for standalone mode." >&2
        exit 1
    fi

    # 1. Copy pure decoupled core & thin Lucid WidgetBody adapter
    mkdir -p "$LUCID_CORE_DIR"
    cp -f "$SCRIPT_DIR/SalahWidget.qml" "$LUCID_CORE_DIR/SalahWidget.qml"
    cp -f "$SCRIPT_DIR/lucid/SalahWidget.qml" "$LUCID_WIDGETS_DIR/SalahWidget.qml"

    # 2. Idempotently register/upgrade in Widgets.qml, WidgetGlyph.qml, WidgetFrame.qml,
    #    WidgetLayer.qml, WidgetMenu.qml, and WidgetPanel.qml
    python3 - "$LUCID_DIR" <<'PY'
import pathlib
import re
import shutil
import sys

lucid = pathlib.Path(sys.argv[1])

def backup_once(path: pathlib.Path) -> None:
    bak = path.with_suffix(path.suffix + ".salah.bak")
    if not bak.exists():
        shutil.copy2(path, bak)

# --- Widgets.qml catalogue entry ---
widgets_qml = lucid / "Widgets.qml"
text = widgets_qml.read_text(encoding="utf-8")
entry_body = """    }, {
        "id": "salah",
        "name": I18n.tr("Salah"),
        "blurb": I18n.tr("Daily Islamic prayer times with live countdown and Hijri date."),
        "variants": [{
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("Next prayer countdown over the full daily schedule."),
            "w": 300,
            "h": 340
        }, {
            "id": "jamat",
            "name": I18n.tr("Jamat"),
            "blurb": I18n.tr("Adds local masjid jamat times and pre-jamat reminders."),
            "w": 396,
            "h": 372
        }, {
            "id": "pill",
            "name": I18n.tr("Pill"),
            "blurb": I18n.tr("One-line next prayer capsule with optional jamat countdown."),
            "w": 312,
            "h": 56
        }],
        "options": [{
            "key": "autoLocation",
            "label": I18n.tr("Auto location"),
            "type": "bool",
            "def": true
        }, {
            "key": "city",
            "label": I18n.tr("City"),
            "placeholder": I18n.tr("e.g. Bengaluru"),
            "type": "text",
            "def": "",
            "whenFalse": "autoLocation"
        }, {
            "key": "country",
            "label": I18n.tr("Country"),
            "placeholder": I18n.tr("e.g. India"),
            "type": "text",
            "def": "",
            "whenFalse": "autoLocation"
        }, {
            "key": "jamatFajr",
            "label": I18n.tr("Fajr jamat"),
            "placeholder": "e.g. 545 or 05:45",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "jamatDhuhr",
            "label": I18n.tr("Dhuhr jamat"),
            "placeholder": "e.g. 115 or 13:15",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "jamatJumuah",
            "label": I18n.tr("Jumu'ah jamat"),
            "placeholder": "e.g. 130 or 13:30",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "jamatAsr",
            "label": I18n.tr("Asr jamat"),
            "placeholder": "e.g. 415 or 16:15",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "jamatMaghrib",
            "label": I18n.tr("Maghrib jamat"),
            "placeholder": "e.g. 610 or 18:10",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "jamatIsha",
            "label": I18n.tr("Isha jamat"),
            "placeholder": "e.g. 830 or 20:30",
            "type": "text",
            "inputMode": "time",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"]
        }, {
            "key": "reminderSound",
            "label": I18n.tr("Reminder sound"),
            "type": "bool",
            "group": "jamat",
            "def": false,
            "variants": ["jamat", "pill"]
        }, {
            "key": "reminderSoundPath",
            "label": I18n.tr("Sound file"),
            "placeholder": I18n.tr("e.g. ~/adhan.ogg"),
            "type": "text",
            "group": "jamat",
            "def": "",
            "variants": ["jamat", "pill"],
            "whenTrue": "reminderSound"
        }, {
            "key": "showSunrise",
            "label": I18n.tr("Sunrise"),
            "type": "bool",
            "group": "extras",
            "def": true,
            "variants": ["card", "jamat"]
        }, {
            "key": "showImsak",
            "label": I18n.tr("Imsak"),
            "type": "bool",
            "group": "extras",
            "def": false,
            "variants": ["card", "jamat"]
        }, {
            "key": "showSunset",
            "label": I18n.tr("Sunset"),
            "type": "bool",
            "group": "extras",
            "def": false,
            "variants": ["card", "jamat"]
        }, {
            "key": "showMidnight",
            "label": I18n.tr("Midnight"),
            "type": "bool",
            "group": "extras",
            "def": false,
            "variants": ["card", "jamat"]
        }, {
            "key": "showFirstthird",
            "label": I18n.tr("First Third"),
            "type": "bool",
            "group": "extras",
            "def": false,
            "variants": ["card", "jamat"]
        }, {
            "key": "showLastthird",
            "label": I18n.tr("Last Third"),
            "type": "bool",
            "group": "extras",
            "def": false,
            "variants": ["card", "jamat"]
        }, {
            "key": "visibleRows",
            "label": I18n.tr("Visible rows"),
            "type": "slider",
            "from": 1,
            "to": 11,
            "step": 1,
            "def": 6,
            "variants": ["card", "jamat"]
        }, {
            "key": "hourMode",
            "label": I18n.tr("Hours"),
            "type": "choice",
            "def": "auto",
            "choices": [{
                "key": "auto",
                "label": I18n.tr("Shell")
            }, {
                "key": "12",
                "label": "12"
            }, {
                "key": "24",
                "label": "24"
            }]
        }, {
            "key": "hijriOffset",
            "label": I18n.tr("Hijri date offset"),
            "type": "choice",
            "def": "0",
            "variants": ["card", "jamat"],
            "choices": [{
                "key": "-2",
                "label": "-2"
            }, {
                "key": "-1",
                "label": "-1"
            }, {
                "key": "0",
                "label": "0"
            }, {
                "key": "1",
                "label": "+1"
            }, {
                "key": "2",
                "label": "+2"
            }]
        }, {
            "key": "method",
            "label": I18n.tr("Calculation"),
            "type": "choice",
            "def": "1",
            "choices": [{
                "key": "1",
                "label": I18n.tr("Karachi")
            }, {
                "key": "2",
                "label": "ISNA"
            }, {
                "key": "3",
                "label": "MWL"
            }, {
                "key": "4",
                "label": I18n.tr("Umm al-Qura")
            }, {
                "key": "5",
                "label": I18n.tr("Egypt")
            }]
        }, {
            "key": "school",
            "label": I18n.tr("Asr juristic"),
            "type": "choice",
            "def": "0",
            "choices": [{
                "key": "0",
                "label": I18n.tr("Standard")
            }, {
                "key": "1",
                "label": I18n.tr("Hanafi")
            }]
        }, {
            "key": "tune",
            "label": "",
            "type": "hidden",
            "def": "0,0,0,0,0,0,0,0,0"
        }, {
            "key": "reminderOffsetsJson",
            "label": "",
            "type": "hidden",
            "def": "{}"
        }]
    }]"""

if '"id": "salah"' in text:
    if '"id": "pill"' in text and '"group": "extras"' in text and '"group": "jamat"' in text and '"key": "visibleRows"' in text and '"key": "hijriOffset"' in text:
        print("Widgets.qml: 'salah' entry already up to date (skipped).")
    else:
        backup_once(widgets_qml)
        pattern = re.compile(r'    \}, \{\n        "id": "salah",.*?\n        "options": \[.*?\]\n    \}\]', re.S)
        new_text, count = pattern.subn(entry_body, text, count=1)
        if count:
            widgets_qml.write_text(new_text, encoding="utf-8")
            print("Widgets.qml: upgraded 'salah' entry with jamat & reminder options.")
        else:
            print("Widgets.qml: could not auto-upgrade existing 'salah' entry (skipped).")
else:
    marker = '\n        "options": []\n    }]\n\n    // the full-width bars every preset stands on.'
    if marker in text:
        backup_once(widgets_qml)
        new_text = text.replace(marker, '\n        "options": []\n' + entry_body + '\n\n    // the full-width bars every preset stands on.', 1)
        widgets_qml.write_text(new_text, encoding="utf-8")
        print("Widgets.qml: registered 'salah' in catalogue.")
    else:
        anchor = "    // the full-width bars every preset stands on."
        idx = text.find(anchor)
        if idx == -1:
            raise SystemExit("Error: could not locate end of catalogue array in Widgets.qml")
        close_idx = text.rfind("    }]", 0, idx)
        if close_idx == -1:
            raise SystemExit("Error: could not locate closing '}]' of catalogue array in Widgets.qml")
        backup_once(widgets_qml)
        new_text = text[:close_idx] + entry_body + text[close_idx + len("    }]"):]
        widgets_qml.write_text(new_text, encoding="utf-8")
        print("Widgets.qml: registered 'salah' in catalogue.")

# --- WidgetGlyph.qml icon mapping ---
glyph_qml = lucid / "lucidwidgets" / "WidgetGlyph.qml"
if glyph_qml.exists():
    gtext = glyph_qml.read_text(encoding="utf-8")
    if '"salah":' in gtext:
        print("WidgetGlyph.qml: 'salah' glyph already present (skipped).")
    else:
        target = '        "sun": "wb_sunny",\n'
        if target in gtext:
            backup_once(glyph_qml)
            gtext = gtext.replace(target, target + '        "salah": "nightlight",\n', 1)
            glyph_qml.write_text(gtext, encoding="utf-8")
            print("WidgetGlyph.qml: added 'salah' -> 'nightlight' glyph.")
        else:
            print("WidgetGlyph.qml: insertion marker not found (skipped).")

# --- WidgetFrame.qml: expose loaded body item & support optional preferredHeight ---
frame_qml = lucid / "lucidwidgets" / "WidgetFrame.qml"
if frame_qml.exists():
    ftext = frame_qml.read_text(encoding="utf-8")
    fchanged = False
    if "readonly property Item bodyItem:" not in ftext:
        target = "    readonly property bool bare: body.item !== null && body.item.bare === true\n"
        if target in ftext:
            backup_once(frame_qml)
            ftext = ftext.replace(target, target + "    readonly property Item bodyItem: body.item\n", 1)
            fchanged = True
            print("WidgetFrame.qml: exposed bodyItem.")
    old_bodyh = "    readonly property real bodyH: frame.resizing ? frame.resH / frame.safeZoom : Math.round(frame.bh * frame.sizeScale)\n"
    new_bodyh = "    readonly property real bodyH: frame.resizing ? frame.resH / frame.safeZoom : (body.item !== null && body.item.preferredHeight !== undefined && body.item.preferredHeight > 0 ? Math.round(body.item.preferredHeight * frame.sizeScale) : Math.round(frame.bh * frame.sizeScale))\n"
    if old_bodyh in ftext:
        backup_once(frame_qml)
        ftext = ftext.replace(old_bodyh, new_bodyh, 1)
        fchanged = True
        print("WidgetFrame.qml: enabled optional dynamic preferredHeight.")
    if fchanged:
        frame_qml.write_text(ftext, encoding="utf-8")
    else:
        print("WidgetFrame.qml: already up to date (skipped).")

# --- WidgetLayer.qml: allow inline jamat editing to arm desktop keyboard focus ---
layer_qml = lucid / "lucidwidgets" / "WidgetLayer.qml"
if layer_qml.exists():
    ltext = layer_qml.read_text(encoding="utf-8")
    if 'e.wtype === "salah"' in ltext:
        print("WidgetLayer.qml: salah keyboard focus already enabled (skipped).")
    else:
        old_kb = 'if (!e.closing && (e.wtype === "notes" || e.wtype === "todo" || e.wtype === "github"))'
        new_kb = 'if (!e.closing && (e.wtype === "notes" || e.wtype === "todo" || e.wtype === "github" || (e.wtype === "salah" && e.wvariant === "jamat")))'
        if old_kb in ltext:
            backup_once(layer_qml)
            layer_qml.write_text(ltext.replace(old_kb, new_kb, 1), encoding="utf-8")
            print("WidgetLayer.qml: enabled inline keyboard focus for salah/jamat.")

# --- WidgetMenu.qml: wider sheet, sibling badge glyph, option subtitles, collapsible groups, sliders, text fields ---
menu_qml = lucid / "lucidwidgets" / "WidgetMenu.qml"
if menu_qml.exists():
    mtext = menu_qml.read_text(encoding="utf-8")
    changed = False

    old_w = "    readonly property real panelW: Theme.dp(320)\n"
    new_w = "    readonly property real panelW: Math.min(Theme.dp(392), menu.fieldW - menu.edge * 2)\n"
    if old_w in mtext:
        backup_once(menu_qml)
        mtext = mtext.replace(old_w, new_w, 1)
        changed = True
        print("WidgetMenu.qml: widened panelW to Theme.dp(392).")

    old_optlist = '''    readonly property var optionList: menu.frame ? Widgets.optionsFor(menu.frame.wtype, menu.frame.wvariant).filter((o) => {
        return o.key !== "tone";
    }) : []'''
    new_optlist = '''    readonly property var optionList: {
        if (!menu.frame)
            return [];
        const _opts = menu.frame.opts;
        const bi = menu.frame.bodyItem ? menu.frame.bodyItem : null;
        return Widgets.optionsFor(menu.frame.wtype, menu.frame.wvariant).filter((o) => {
            if (o.key === "tone")
                return false;
            if (bi && typeof bi.optionVisible === "function")
                return bi.optionVisible(o) === true;
            return true;
        });
    }'''
    if old_optlist in mtext:
        backup_once(menu_qml)
        mtext = mtext.replace(old_optlist, new_optlist, 1)
        changed = True
        print("WidgetMenu.qml: added reactive optionVisible filtering.")

    new_option_filters = '''    readonly property var boolOptions: menu.optionList.filter((o) => {
        return !o.group && o.type === "bool";
    })
    readonly property var textOptions: menu.optionList.filter((o) => {
        return !o.group && o.type === "text";
    })
    readonly property var sliderOptions: menu.optionList.filter((o) => {
        return !o.group && o.type === "slider";
    })
    readonly property var otherOptions: menu.optionList.filter((o) => {
        return !o.group && o.type !== "bool" && o.type !== "text" && o.type !== "slider";
    })
    readonly property var optionGroups: {
        if (!menu.frame)
            return [];
        const _opts = menu.frame.opts;
        const bi = menu.frame.bodyItem ? menu.frame.bodyItem : null;
        const order = [];
        const buckets = {};
        for (let i = 0; i < menu.optionList.length; i++) {
            const o = menu.optionList[i];
            if (!o.group)
                continue;
            const gid = String(o.group);
            if (!buckets[gid]) {
                buckets[gid] = [];
                order.push(gid);
            }
            buckets[gid].push(o);
        }
        return order.map((gid) => {
            const items = buckets[gid];
            const label = (bi && typeof bi.optionGroupLabel === "function")
                ? String(bi.optionGroupLabel(gid) || gid)
                : gid;
            const summary = (bi && typeof bi.optionGroupSummary === "function")
                ? String(bi.optionGroupSummary(gid) || "")
                : "";
            return {
                "id": gid,
                "label": label,
                "summary": summary,
                "topTextItems": items.filter((x) => { return x.type === "text" && !x.whenTrue; }),
                "boolItems": items.filter((x) => { return x.type === "bool"; }),
                "subTextItems": items.filter((x) => { return x.type === "text" && !!x.whenTrue; })
            };
        });
    }
    property var expandedGroups: ({})

    function isGroupExpanded(gid) {
        return menu.expandedGroups[gid] === true;
    }

    function toggleGroup(gid) {
        const next = Object.assign({}, menu.expandedGroups);
        next[gid] = !(next[gid] === true);
        menu.expandedGroups = next;
    }'''
    if "expandedGroups" not in mtext:
        flt_pat = re.compile(
            r'    readonly property var boolOptions: menu\.optionList\.filter\(\(o\) => \{\n.*?    readonly property var otherOptions: menu\.optionList\.filter\(\(o\) => \{\n        return o\.type !== [^\n]+\n    \}\)',
            re.S,
        )
        new_mtext, count = flt_pat.subn(new_option_filters, mtext, count=1)
        if count:
            backup_once(menu_qml)
            mtext = new_mtext
            changed = True
            print("WidgetMenu.qml: added optionGroups and sliderOptions filters.")
        else:
            old_other = '''    readonly property var otherOptions: menu.optionList.filter((o) => {
        return o.type !== "bool";
    })'''
            if old_other in mtext:
                backup_once(menu_qml)
                mtext = mtext.replace(old_other, new_option_filters, 1)
                changed = True
                print("WidgetMenu.qml: added optionGroups and sliderOptions filters.")

    old_badge = '''                    MaterialShape {
                        id: mark

                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.dp(42)
                        height: Theme.dp(42)
                        shape: "cookie9"
                        color: Theme.primaryContainer

                        WidgetGlyph {
                            anchors.centerIn: parent
                            name: menu.frame ? menu.frame.wtype : "clock"
                            size: Theme.dp(20)
                            color: Theme.fgPrimaryContainer
                        }

                    }'''
    new_badge = '''                    Item {
                        id: mark

                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.dp(42)
                        height: Theme.dp(42)

                        MaterialShape {
                            anchors.fill: parent
                            shape: "cookie9"
                            color: Theme.primaryContainer
                        }

                        WidgetGlyph {
                            anchors.centerIn: parent
                            z: 1
                            name: menu.frame ? menu.frame.wtype : "clock"
                            size: Theme.dp(20)
                            color: Theme.fgPrimaryContainer
                        }

                    }'''
    if old_badge in mtext:
        backup_once(menu_qml)
        mtext = mtext.replace(old_badge, new_badge, 1)
        changed = True
        print("WidgetMenu.qml: moved badge glyph above MaterialShape.")

    reusable_components = '''        LText {
            leftPadding: Theme.dp(4)
            role: "labelMedium"
            weight: 620
            color: Theme.primary
            text: sec.title
        }

    }

    // reusable grouped switch list (used for ungrouped bool options and collapsible groups)
    Component {
        id: boolListComp

        Column {
            id: boolList

            readonly property var items: boolList.parent && boolList.parent.listItems ? boolList.parent.listItems : []

            width: boolList.parent ? boolList.parent.width : body.width
            spacing: Theme.dp(2)

            Repeater {
                model: boolList.items

                Rectangle {
                    id: brow

                    required property var modelData
                    required property int index
                    readonly property bool value: menu.frame ? menu.frame.opt(brow.modelData.key) === true : brow.modelData.def === true
                    readonly property string hint: {
                        const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                        if (!bi || bi.optionHints === undefined || !bi.optionHints)
                            return "";
                        const h = bi.optionHints[brow.modelData.key];
                        return h !== undefined && h !== null ? String(h) : "";
                    }
                    readonly property string actionLabel: {
                        const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                        if (!bi || typeof bi.optionActionLabel !== "function")
                            return "";
                        return String(bi.optionActionLabel(brow.modelData.key) || "");
                    }

                    width: boolList.width
                    height: brow.hint !== "" ? Theme.dp(58) : Theme.dp(50)
                    topLeftRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                    topRightRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                    bottomLeftRadius: brow.index === boolList.items.length - 1 ? Theme.rad(18) : Theme.dp(4)
                    bottomRightRadius: brow.index === boolList.items.length - 1 ? Theme.rad(18) : Theme.dp(4)
                    color: Theme.withBlur(Theme.surfaceHigh)

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.dp(16)
                        anchors.right: actionBtn.visible ? actionBtn.left : bsw.left
                        anchors.rightMargin: Theme.dp(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.dp(1)

                        LText {
                            width: parent.width
                            role: "bodyMedium"
                            text: brow.modelData.label
                            elide: Text.ElideRight
                        }

                        LText {
                            visible: brow.hint !== ""
                            width: parent.width
                            role: "bodySmall"
                            color: Theme.subtext
                            text: brow.hint
                            elide: Text.ElideRight
                        }

                    }

                    Button {
                        id: actionBtn

                        visible: brow.actionLabel !== ""
                        anchors.right: bsw.left
                        anchors.rightMargin: Theme.dp(8)
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "tonal"
                        size: "xs"
                        text: brow.actionLabel
                        onClicked: {
                            const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                            if (bi && typeof bi.triggerOptionAction === "function")
                                bi.triggerOptionAction(brow.modelData.key);
                        }
                    }

                    Switch {
                        id: bsw

                        anchors.right: parent.right
                        anchors.rightMargin: Theme.dp(12)
                        anchors.verticalCenter: parent.verticalCenter
                        checked: brow.value
                        onToggled: (v) => {
                            if (menu.frame)
                                menu.frame.setOpt(brow.modelData.key, v);

                        }
                    }

                }

            }

        }

    }

    // reusable text input list with smart time formatting, 12/24h display, and Tab cycling
    Component {
        id: textListComp

        Column {
            id: textList

            readonly property var items: textList.parent && textList.parent.listItems ? textList.parent.listItems : []

            function focusTextAt(fromIdx, step) {
                const n = textRep.count;
                for (let offset = 1; offset <= n; offset++) {
                    const idx = (fromIdx + step * offset + n * 2) % n;
                    const it = textRep.itemAt(idx);
                    if (it && it.shown && it.field) {
                        it.field.input.forceActiveFocus();
                        it.field.input.selectAll();
                        return true;
                    }
                }
                return false;
            }

            function formatDisplayText(key, raw, focused) {
                const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                if (bi && typeof bi.formatOptionDisplay === "function")
                    return String(bi.formatOptionDisplay(key, raw, focused));
                return String(raw || "");
            }

            function formatTimeText(key, raw, prevRaw) {
                const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                if (bi && typeof bi.formatOptionInput === "function")
                    return String(bi.formatOptionInput(key, raw, prevRaw));
                const filtered = String(raw || "").replace(/[^0-9:]/g, "");
                let out = "";
                let seenColon = false;
                for (let i = 0; i < filtered.length; i++) {
                    const ch = filtered[i];
                    if (ch === ":") {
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
                    return parts[0].slice(0, 2) + ":" + (parts[1] || "").slice(0, 2);
                }
                const digits = out.slice(0, 4);
                return digits.length <= 2 ? digits : (digits.slice(0, digits.length - 2) + ":" + digits.slice(-2));
            }

            function commitTextOption(key, raw) {
                if (!menu.frame)
                    return "";
                const bi = menu.frame.bodyItem ? menu.frame.bodyItem : null;
                const val = (bi && typeof bi.normalizeOptionValue === "function")
                    ? String(bi.normalizeOptionValue(key, raw))
                    : String(raw || "").trim();
                menu.frame.setOpt(key, val);
                return val;
            }

            width: textList.parent ? textList.parent.width : body.width
            spacing: Theme.dp(6)

            Repeater {
                id: textRep

                model: textList.items

                Column {
                    id: trow

                    required property var modelData
                    required property int index
                    readonly property alias field: tfield
                    readonly property bool isTimeMode: trow.modelData.inputMode === "time"
                    readonly property string savedVal: menu.frame && menu.frame.opt(trow.modelData.key) !== undefined ? String(menu.frame.opt(trow.modelData.key)) : String(trow.modelData.def || "")
                    readonly property string displayVal: trow.isTimeMode
                        ? textList.formatDisplayText(trow.modelData.key, trow.savedVal, tfield.active)
                        : trow.savedVal
                    readonly property bool shown: {
                        if (trow.modelData.whenTrue)
                            return menu.frame ? menu.frame.opt(trow.modelData.whenTrue) === true : false;
                        if (trow.modelData.whenFalse)
                            return menu.frame ? menu.frame.opt(trow.modelData.whenFalse) !== true : true;
                        return true;
                    }

                    visible: trow.shown
                    width: textList.width
                    topPadding: Theme.dp(4)
                    spacing: Theme.dp(6)

                    TextField {
                        id: tfield

                        property bool _formatting: false
                        property string _prevText: ""
                        property bool _dirty: false

                        width: textList.width
                        variant: "outlined"
                        label: trow.modelData.label || ""
                        placeholder: trow.modelData.placeholder || ""
                        text: trow.displayVal
                        input.inputMethodHints: trow.isTimeMode ? Qt.ImhDigitsOnly : Qt.ImhNone
                        input.maximumLength: (trow.isTimeMode && tfield.active) ? 5 : 32767
                        input.validator: (trow.isTimeMode && tfield.active) ? timeVal : null

                        RegularExpressionValidator {
                            id: timeVal

                            regularExpression: /^[0-9:]{0,5}$/
                        }

                        onActiveChanged: {
                            if (!trow.isTimeMode)
                                return;
                            tfield._formatting = true;
                            if (active) {
                                tfield._dirty = false;
                                const ed = textList.formatDisplayText(trow.modelData.key, trow.savedVal, true);
                                tfield.text = ed;
                                tfield._prevText = ed;
                                Qt.callLater(() => {
                                    if (tfield.active)
                                        tfield.input.selectAll();
                                });
                            } else {
                                tfield.text = textList.formatDisplayText(trow.modelData.key, trow.savedVal, false);
                            }
                            tfield._formatting = false;
                        }

                        onTextEdited: {
                            tfield._dirty = true;
                            if (!trow.isTimeMode || tfield._formatting)
                                return;
                            const fmt = textList.formatTimeText(trow.modelData.key, tfield.text, tfield._prevText);
                            if (fmt !== tfield.text) {
                                tfield._formatting = true;
                                tfield.text = fmt;
                                tfield.input.cursorPosition = fmt.length;
                                tfield._formatting = false;
                            }
                            tfield._prevText = tfield.text;
                        }
                        Keys.onTabPressed: (event) => {
                            if (tfield._dirty || !trow.isTimeMode) {
                                const val = textList.commitTextOption(trow.modelData.key, tfield.text);
                                tfield._formatting = true;
                                tfield.text = textList.formatDisplayText(trow.modelData.key, val, false);
                                tfield._formatting = false;
                                tfield._dirty = false;
                            }
                            event.accepted = textList.focusTextAt(trow.index, 1);
                        }
                        Keys.onBacktabPressed: (event) => {
                            if (tfield._dirty || !trow.isTimeMode) {
                                const val = textList.commitTextOption(trow.modelData.key, tfield.text);
                                tfield._formatting = true;
                                tfield.text = textList.formatDisplayText(trow.modelData.key, val, false);
                                tfield._formatting = false;
                                tfield._dirty = false;
                            }
                            event.accepted = textList.focusTextAt(trow.index, -1);
                        }
                        onAccepted: {
                            const val = textList.commitTextOption(trow.modelData.key, tfield.text);
                            tfield._formatting = true;
                            tfield.text = textList.formatDisplayText(trow.modelData.key, val, false);
                            tfield._formatting = false;
                            tfield._dirty = false;
                            tfield.input.focus = false;
                        }
                        Connections {
                            target: tfield.input
                            function onEditingFinished() {
                                if (!tfield._dirty && trow.isTimeMode)
                                    return;
                                const val = textList.commitTextOption(trow.modelData.key, tfield.text);
                                tfield._formatting = true;
                                tfield.text = textList.formatDisplayText(trow.modelData.key, val, false);
                                tfield._formatting = false;
                                tfield._dirty = false;
                            }
                        }
                        Connections {
                            target: trow
                            function onDisplayValChanged() {
                                if (!tfield.active) {
                                    tfield._formatting = true;
                                    tfield.text = trow.displayVal;
                                    tfield._formatting = false;
                                }
                            }
                        }
                    }

                }

            }

        }

    }'''
    section_anchor = '''        LText {
            leftPadding: Theme.dp(4)
            role: "labelMedium"
            weight: 620
            color: Theme.primary
            text: sec.title
        }

    }'''
    if "id: boolListComp" not in mtext and section_anchor in mtext:
        backup_once(menu_qml)
        mtext = mtext.replace(section_anchor, reusable_components, 1)
        changed = True
        print("WidgetMenu.qml: added boolListComp and textListComp components.")

    options_body = '''                // options: switches, collapsible dropdown groups, sliders, and choices
                Section {
                    visible: menu.optionList.length > 0
                    title: I18n.tr("Options")

                    Loader {
                        property var listItems: menu.boolOptions

                        visible: menu.boolOptions.length > 0
                        active: menu.boolOptions.length > 0
                        width: body.width
                        sourceComponent: boolListComp
                    }

                    Loader {
                        property var listItems: menu.textOptions

                        visible: menu.textOptions.length > 0
                        active: menu.textOptions.length > 0
                        width: body.width
                        sourceComponent: textListComp
                    }

                    // collapsible option groups (e.g. Jamat timings, Extra timings)
                    Repeater {
                        model: menu.optionGroups

                        Column {
                            id: grp

                            required property var modelData
                            readonly property bool expanded: menu.isGroupExpanded(grp.modelData.id)

                            width: body.width
                            topPadding: Theme.dp(2)
                            spacing: Theme.dp(8)

                            Rectangle {
                                id: grpHeader

                                width: body.width
                                height: Theme.dp(46)
                                radius: grp.expanded ? Theme.rad(14) : Theme.rad(18)
                                color: Theme.withBlur(Theme.surfaceHigh)
                                border.width: grp.expanded ? 1 : 0
                                border.color: Theme.alpha(Theme.primary, 0.35)

                                LText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.dp(16)
                                    anchors.right: grpSummary.left
                                    anchors.rightMargin: Theme.dp(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "bodyMedium"
                                    weight: 560
                                    color: grp.expanded ? Theme.primary : Theme.text
                                    text: grp.modelData.label
                                    elide: Text.ElideRight
                                }

                                LText {
                                    id: grpSummary

                                    visible: grp.modelData.summary !== ""
                                    anchors.right: grpChevron.left
                                    anchors.rightMargin: Theme.dp(6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "labelSmall"
                                    color: Theme.subtext
                                    text: grp.modelData.summary
                                }

                                Icon {
                                    id: grpChevron

                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.dp(12)
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: grp.expanded ? "expand_more" : "chevron_right"
                                    size: Theme.dp(20)
                                    color: grp.expanded ? Theme.primary : Theme.subtext
                                }

                                StateLayer {
                                    radius: parent.radius
                                    onClicked: menu.toggleGroup(grp.modelData.id)
                                }

                            }

                            Column {
                                visible: grp.expanded
                                width: body.width
                                spacing: Theme.dp(6)

                                Loader {
                                    property var listItems: grp.modelData.topTextItems

                                    visible: grp.modelData.topTextItems.length > 0
                                    active: grp.expanded && grp.modelData.topTextItems.length > 0
                                    width: body.width
                                    sourceComponent: textListComp
                                }

                                Loader {
                                    property var listItems: grp.modelData.boolItems

                                    visible: grp.modelData.boolItems.length > 0
                                    active: grp.expanded && grp.modelData.boolItems.length > 0
                                    width: body.width
                                    sourceComponent: boolListComp
                                }

                                Loader {
                                    property var listItems: grp.modelData.subTextItems

                                    visible: grp.modelData.subTextItems.length > 0
                                    active: grp.expanded && grp.modelData.subTextItems.length > 0
                                    width: body.width
                                    sourceComponent: textListComp
                                }

                            }

                        }

                    }

                    // slider options (e.g. Visible rows)
                    Repeater {
                        model: menu.sliderOptions

                        Column {
                            id: srow

                            required property var modelData
                            readonly property var bounds: {
                                const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                                if (bi && typeof bi.sliderBounds === "function") {
                                    const b = bi.sliderBounds(srow.modelData.key);
                                    if (b)
                                        return b;
                                }
                                return {
                                    "from": srow.modelData.from !== undefined ? Number(srow.modelData.from) : 0,
                                    "to": srow.modelData.to !== undefined ? Number(srow.modelData.to) : 10,
                                    "step": srow.modelData.step !== undefined ? Number(srow.modelData.step) : 1
                                };
                            }
                            readonly property real rawVal: {
                                const v = menu.frame ? menu.frame.opt(srow.modelData.key) : srow.modelData.def;
                                const n = Number(v);
                                return isNaN(n) ? Number(srow.bounds.to) : n;
                            }
                            readonly property real clampedVal: Math.max(srow.bounds.from, Math.min(srow.bounds.to, srow.rawVal))
                            property real previewVal: srow.clampedVal

                            onClampedValChanged: {
                                if (!slCtrl.dragging)
                                    srow.previewVal = srow.clampedVal;
                            }

                            width: body.width
                            topPadding: Theme.dp(4)
                            spacing: Theme.dp(6)

                            Item {
                                width: body.width
                                height: Theme.dp(18)

                                LText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.dp(4)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "bodyMedium"
                                    text: srow.modelData.label
                                }

                                LText {
                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.dp(4)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "labelMedium"
                                    color: Theme.primary
                                    tabular: true
                                    text: Math.round(slCtrl.dragging ? slCtrl.live : srow.previewVal) + " / " + Math.round(srow.bounds.to)
                                }

                            }

                            Slider {
                                id: slCtrl

                                width: body.width
                                size: "xs"
                                from: srow.bounds.from
                                to: srow.bounds.to
                                stepSize: srow.bounds.step
                                value: srow.clampedVal
                                valueText: (v) => String(Math.round(v))
                                onMoved: (val) => {
                                    srow.previewVal = Math.round(val);
                                }
                                onReleased: (val) => {
                                    const rounded = Math.round(val);
                                    srow.previewVal = rounded;
                                    if (menu.frame)
                                        menu.frame.setOpt(srow.modelData.key, rounded);
                                }
                            }

                        }

                    }

                    Repeater {
                        model: menu.otherOptions'''
    if "model: menu.optionGroups" not in mtext:
        opt_sec_pat = re.compile(
            r'                // options: [^\n]+\n                Section \{\n                    visible: menu\.optionList\.length > 0\n.*?                    Repeater \{\n                        model: menu\.otherOptions',
            re.S,
        )
        new_mtext, count = opt_sec_pat.subn(options_body, mtext, count=1)
        if count:
            backup_once(menu_qml)
            mtext = new_mtext
            changed = True
            print("WidgetMenu.qml: upgraded options section with groups and sliders.")

    if changed:
        menu_qml.write_text(mtext, encoding="utf-8")
    else:
        print("WidgetMenu.qml: already up to date (skipped).")

# --- WidgetPanel.qml search keywords ---
panel_qml = lucid / "lucidwidgets" / "WidgetPanel.qml"
if panel_qml.exists():
    ptext = panel_qml.read_text(encoding="utf-8")
    if '"salah":' in ptext:
        print("WidgetPanel.qml: 'salah' keywords already present (skipped).")
    else:
        target = '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length")\n'
        if target in ptext:
            backup_once(panel_qml)
            replacement = (
                '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length"),\n'
                '        "salah": I18n.tr("prayer namaz salah adhan azan fajr dhuhr asr maghrib isha islamic hijri jamat iqamah masjid")\n'
            )
            ptext = ptext.replace(target, replacement, 1)
            panel_qml.write_text(ptext, encoding="utf-8")
            print("WidgetPanel.qml: added 'salah' search keywords.")
        else:
            print("WidgetPanel.qml: insertion marker not found (skipped).")
PY

    echo ""
    echo "Lucid integration complete!"
    echo "  Core:    $LUCID_CORE_DIR/SalahWidget.qml"
    echo "  Adapter: $LUCID_WIDGETS_DIR/SalahWidget.qml"
    echo ""
    echo "Add compact card:  qs ipc call widgets add salah card"
    echo "Add jamat card:    qs ipc call widgets add salah jamat"
    echo "Add minimal pill:  qs ipc call widgets add salah pill"
    echo "Right-click the card to configure Auto location, City/Country, Jamat timings, Extra timings, Visible rows, Hours, Calculation, and Asr juristic."
}

uninstall_lucid() {
    require_cmd python3

    rm -f "$LUCID_WIDGETS_DIR/SalahWidget.qml"
    rm -rf "$LUCID_CORE_DIR"

    python3 - "$LUCID_DIR" <<'PY'
import pathlib
import re
import shutil
import sys

lucid = pathlib.Path(sys.argv[1])

def restore_or(path: pathlib.Path, fn) -> None:
    bak = path.with_suffix(path.suffix + ".salah.bak")
    if bak.exists():
        shutil.copy2(bak, path)
        bak.unlink()
        print(f"{path.name}: restored from backup.")
    elif path.exists():
        fn(path)

def strip_widgets(path: pathlib.Path) -> None:
    text = path.read_text(encoding="utf-8")
    pattern = re.compile(r'    \}, \{\n        "id": "salah",.*?\n        "options": \[.*?\]\n    \}\]', re.S)
    new_text, count = pattern.subn("    }]", text, count=1)
    if count:
        path.write_text(new_text, encoding="utf-8")
        print("Widgets.qml: removed 'salah' entry.")

def strip_glyph(path: pathlib.Path) -> None:
    gtext = path.read_text(encoding="utf-8")
    new_gtext = gtext.replace('        "salah": "nightlight",\n', "").replace('        "salah": "mosque",\n', "")
    if new_gtext != gtext:
        path.write_text(new_gtext, encoding="utf-8")
        print("WidgetGlyph.qml: removed 'salah' glyph.")

def strip_panel(path: pathlib.Path) -> None:
    ptext = path.read_text(encoding="utf-8")
    new_ptext = re.sub(
        r'        "sun": I18n\.tr\("sunrise sunset daylight dawn dusk day length"\),\n        "salah": I18n\.tr\("[^"]+"\)\n',
        '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length")\n',
        ptext,
        count=1,
    )
    if new_ptext != ptext:
        path.write_text(new_ptext, encoding="utf-8")
        print("WidgetPanel.qml: removed 'salah' keywords.")

def strip_menu(path: pathlib.Path) -> None:
    mtext = path.read_text(encoding="utf-8")
    old_w = "    readonly property real panelW: Math.min(Theme.dp(392), menu.fieldW - menu.edge * 2)\n"
    new_w = "    readonly property real panelW: Theme.dp(320)\n"
    if old_w in mtext:
        path.write_text(mtext.replace(old_w, new_w, 1), encoding="utf-8")
        print("WidgetMenu.qml: restored panelW to Theme.dp(320).")

def strip_layer(path: pathlib.Path) -> None:
    ltext = path.read_text(encoding="utf-8")
    old = ' || (e.wtype === "salah" && e.wvariant === "jamat")'
    if old in ltext:
        path.write_text(ltext.replace(old, "", 1), encoding="utf-8")
        print("WidgetLayer.qml: removed salah keyboard focus entry.")

restore_or(lucid / "Widgets.qml", strip_widgets)
restore_or(lucid / "lucidwidgets" / "WidgetFrame.qml", lambda p: None)
restore_or(lucid / "lucidwidgets" / "WidgetGlyph.qml", strip_glyph)
restore_or(lucid / "lucidwidgets" / "WidgetLayer.qml", strip_layer)
restore_or(lucid / "lucidwidgets" / "WidgetMenu.qml", strip_menu)
restore_or(lucid / "lucidwidgets" / "WidgetPanel.qml", strip_panel)
PY

    echo "Removed Salah widget from Lucid."
}

case "${1:-}" in
    "")
        install_standalone
        ;;
    --lucid-install)
        install_lucid
        ;;
    --lucid-uninstall)
        uninstall_lucid
        ;;
    -h|--help)
        usage
        ;;
    *)
        echo "Unknown option: $1" >&2
        usage
        exit 1
        ;;
esac
