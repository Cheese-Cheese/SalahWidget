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
    echo "Auto-location is enabled by default. To set a manual location, edit:"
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

    # 2. Idempotently register in Widgets.qml, WidgetGlyph.qml, WidgetMenu.qml, and WidgetPanel.qml
    python3 - "$LUCID_DIR" <<'PY'
import pathlib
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
if '"id": "salah"' in text:
    print("Widgets.qml: 'salah' entry already registered (skipped).")
else:
    entry = """    }, {
        "id": "salah",
        "name": I18n.tr("Salah"),
        "blurb": I18n.tr("Daily Islamic prayer times with live countdown and Hijri date."),
        "variants": [{
            "id": "card",
            "name": I18n.tr("Card"),
            "blurb": I18n.tr("Next prayer countdown over the full daily schedule."),
            "w": 300,
            "h": 340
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
        }]
    }]"""

    marker = '\n        "options": []\n    }]\n\n    // the full-width bars every preset stands on.'
    if marker in text:
        backup_once(widgets_qml)
        new_text = text.replace(marker, '\n        "options": []\n' + entry + '\n\n    // the full-width bars every preset stands on.', 1)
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
        new_text = text[:close_idx] + entry + text[close_idx + len("    }]"):]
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

# --- WidgetFrame.qml: expose loaded body item for optional menu subtitles ---
frame_qml = lucid / "lucidwidgets" / "WidgetFrame.qml"
if frame_qml.exists():
    ftext = frame_qml.read_text(encoding="utf-8")
    if "readonly property Item bodyItem:" in ftext:
        print("WidgetFrame.qml: bodyItem already exposed (skipped).")
    else:
        target = "    readonly property bool bare: body.item !== null && body.item.bare === true\n"
        if target in ftext:
            backup_once(frame_qml)
            frame_qml.write_text(
                ftext.replace(target, target + "    readonly property Item bodyItem: body.item\n", 1),
                encoding="utf-8",
            )
            print("WidgetFrame.qml: exposed bodyItem.")

# --- WidgetMenu.qml: wider sheet, sibling badge glyph, option subtitles, and text option fields ---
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

    old_other = '''    readonly property var otherOptions: menu.optionList.filter((o) => {
        return o.type !== "bool";
    })'''
    new_other = '''    readonly property var textOptions: menu.optionList.filter((o) => {
        return o.type === "text";
    })
    readonly property var otherOptions: menu.optionList.filter((o) => {
        return o.type !== "bool" && o.type !== "text";
    })'''
    if old_other in mtext:
        backup_once(menu_qml)
        mtext = mtext.replace(old_other, new_other, 1)
        changed = True
        print("WidgetMenu.qml: added textOptions filter.")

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

    if "brow.hint" not in mtext:
        old_bool = '''                                readonly property bool value: menu.frame ? menu.frame.opt(brow.modelData.key) === true : brow.modelData.def === true

                                width: body.width
                                height: Theme.dp(50)
                                topLeftRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                                topRightRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                                bottomLeftRadius: brow.index === menu.boolOptions.length - 1 ? Theme.rad(18) : Theme.dp(4)
                                bottomRightRadius: brow.index === menu.boolOptions.length - 1 ? Theme.rad(18) : Theme.dp(4)
                                color: Theme.withBlur(Theme.surfaceHigh)

                                LText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.dp(16)
                                    anchors.right: bsw.left
                                    anchors.rightMargin: Theme.dp(10)
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "bodyMedium"
                                    text: brow.modelData.label
                                    elide: Text.ElideRight
                                }'''
        new_bool = '''                                readonly property bool value: menu.frame ? menu.frame.opt(brow.modelData.key) === true : brow.modelData.def === true
                                readonly property string hint: {
                                    const bi = menu.frame && menu.frame.bodyItem ? menu.frame.bodyItem : null;
                                    if (!bi || bi.optionHints === undefined || !bi.optionHints)
                                        return "";
                                    const h = bi.optionHints[brow.modelData.key];
                                    return h !== undefined && h !== null ? String(h) : "";
                                }

                                width: body.width
                                height: brow.hint !== "" ? Theme.dp(58) : Theme.dp(50)
                                topLeftRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                                topRightRadius: brow.index === 0 ? Theme.rad(18) : Theme.dp(4)
                                bottomLeftRadius: brow.index === menu.boolOptions.length - 1 ? Theme.rad(18) : Theme.dp(4)
                                bottomRightRadius: brow.index === menu.boolOptions.length - 1 ? Theme.rad(18) : Theme.dp(4)
                                color: Theme.withBlur(Theme.surfaceHigh)

                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.dp(16)
                                    anchors.right: bsw.left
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

                                }'''
        if old_bool in mtext:
            backup_once(menu_qml)
            mtext = mtext.replace(old_bool, new_bool, 1)
            changed = True
            print("WidgetMenu.qml: added optional switch subtitle hint.")

    if "model: menu.textOptions" not in mtext:
        anchor_rep = '''                    Repeater {
                        model: menu.otherOptions'''
        text_rep = '''                    Repeater {
                        id: textRep

                        model: menu.textOptions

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

                        Column {
                            id: trow

                            required property var modelData
                            required property int index
                            readonly property alias field: tfield
                            readonly property string savedVal: menu.frame && menu.frame.opt(trow.modelData.key) !== undefined ? String(menu.frame.opt(trow.modelData.key)) : String(trow.modelData.def || "")
                            readonly property bool shown: {
                                if (!trow.modelData.whenFalse)
                                    return true;
                                return menu.frame ? menu.frame.opt(trow.modelData.whenFalse) !== true : true;
                            }

                            visible: trow.shown
                            width: body.width
                            topPadding: Theme.dp(4)
                            spacing: Theme.dp(6)

                            TextField {
                                id: tfield

                                width: body.width
                                variant: "outlined"
                                label: trow.modelData.label || ""
                                placeholder: trow.modelData.placeholder || ""
                                text: trow.savedVal
                                Keys.onTabPressed: (event) => {
                                    if (menu.frame)
                                        menu.frame.setOpt(trow.modelData.key, tfield.text.trim());
                                    event.accepted = textRep.focusTextAt(trow.index, 1);
                                }
                                Keys.onBacktabPressed: (event) => {
                                    if (menu.frame)
                                        menu.frame.setOpt(trow.modelData.key, tfield.text.trim());
                                    event.accepted = textRep.focusTextAt(trow.index, -1);
                                }
                                onAccepted: {
                                    if (menu.frame)
                                        menu.frame.setOpt(trow.modelData.key, tfield.text.trim());
                                    tfield.input.focus = false;
                                }
                                Connections {
                                    target: tfield.input
                                    function onEditingFinished() {
                                        if (menu.frame)
                                            menu.frame.setOpt(trow.modelData.key, tfield.text.trim());
                                    }
                                }
                                Connections {
                                    target: trow
                                    function onSavedValChanged() {
                                        if (!tfield.active)
                                            tfield.text = trow.savedVal;
                                    }
                                }
                            }

                        }

                    }

                    Repeater {
                        model: menu.otherOptions'''
        if anchor_rep in mtext:
            backup_once(menu_qml)
            mtext = mtext.replace(anchor_rep, text_rep, 1)
            changed = True
            print("WidgetMenu.qml: added text field option renderer.")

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
                '        "salah": I18n.tr("prayer namaz salah adhan azan fajr dhuhr asr maghrib isha islamic hijri")\n'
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
    echo "Add it via Edit Mode widget picker, or run:"
    echo "  qs ipc call widgets add salah card"
    echo "Right-click the card to configure Auto location, City/Country, Hours, Calculation, and Asr juristic."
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
    old = '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length"),\n        "salah": I18n.tr("prayer namaz salah adhan azan fajr dhuhr asr maghrib isha islamic hijri")\n'
    new = '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length")\n'
    if old in ptext:
        path.write_text(ptext.replace(old, new, 1), encoding="utf-8")
        print("WidgetPanel.qml: removed 'salah' keywords.")

def strip_menu(path: pathlib.Path) -> None:
    mtext = path.read_text(encoding="utf-8")
    old_w = "    readonly property real panelW: Math.min(Theme.dp(392), menu.fieldW - menu.edge * 2)\n"
    new_w = "    readonly property real panelW: Theme.dp(320)\n"
    if old_w in mtext:
        path.write_text(mtext.replace(old_w, new_w, 1), encoding="utf-8")
        print("WidgetMenu.qml: restored panelW to Theme.dp(320).")

restore_or(lucid / "Widgets.qml", strip_widgets)
restore_or(lucid / "lucidwidgets" / "WidgetFrame.qml", lambda p: None)
restore_or(lucid / "lucidwidgets" / "WidgetGlyph.qml", strip_glyph)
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
