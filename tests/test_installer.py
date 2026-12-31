import os
import pathlib
import subprocess
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent
INSTALL_SH = str(REPO / "install.sh")


def make_mock_lucid(cfg: pathlib.Path, with_v1_salah: bool = False) -> dict[pathlib.Path, str]:
    (cfg / "lucidwidgets").mkdir(parents=True, exist_ok=True)
    if with_v1_salah:
        widgets_content = (
            '    }, {\n'
            '        "id": "fetch",\n'
            '        "options": []\n'
            '    }, {\n'
            '        "id": "salah",\n'
            '        "name": I18n.tr("Salah"),\n'
            '        "variants": [{\n'
            '            "id": "card",\n'
            '            "w": 300,\n'
            '            "h": 340\n'
            '        }],\n'
            '        "options": [{\n'
            '            "key": "city",\n'
            '            "type": "hidden",\n'
            '            "def": "Bengaluru"\n'
            '        }]\n'
            '    }]\n\n'
            '    // the full-width bars every preset stands on.\n'
        )
    else:
        widgets_content = (
            '    }, {\n'
            '        "id": "fetch",\n'
            '        "options": []\n'
            '    }]\n\n'
            '    // the full-width bars every preset stands on.\n'
        )
    (cfg / "Widgets.qml").write_text(widgets_content, encoding="utf-8")
    (cfg / "lucidwidgets" / "WidgetGlyph.qml").write_text('        "sun": "wb_sunny",\n', encoding="utf-8")
    (cfg / "lucidwidgets" / "WidgetFrame.qml").write_text(
        '    readonly property real bodyW: frame.resizing ? frame.resW / frame.safeZoom : Math.round(frame.bw * frame.sizeScale)\n'
        '    readonly property real bodyH: frame.resizing ? frame.resH / frame.safeZoom : Math.round(frame.bh * frame.sizeScale)\n'
        '    readonly property bool bare: body.item !== null && body.item.bare === true\n',
        encoding="utf-8",
    )
    (cfg / "lucidwidgets" / "WidgetLayer.qml").write_text(
        'if (!e.closing && (e.wtype === "notes" || e.wtype === "todo" || e.wtype === "github"))\n',
        encoding="utf-8",
    )
    (cfg / "lucidwidgets" / "WidgetMenu.qml").write_text(
        '    readonly property real panelW: Theme.dp(320)\n'
        '    readonly property var optionList: menu.frame ? Widgets.optionsFor(menu.frame.wtype, menu.frame.wvariant).filter((o) => {\n'
        '        return o.key !== "tone";\n'
        '    }) : []\n'
        '    readonly property var otherOptions: menu.optionList.filter((o) => {\n'
        '        return o.type !== "bool";\n'
        '    })\n'
        '    component Section: Column {\n'
        '        LText {\n'
        '            leftPadding: Theme.dp(4)\n'
        '            role: "labelMedium"\n'
        '            weight: 620\n'
        '            color: Theme.primary\n'
        '            text: sec.title\n'
        '        }\n\n'
        '    }\n'
        '                    MaterialShape {\n'
        '                        id: mark\n\n'
        '                        anchors.verticalCenter: parent.verticalCenter\n'
        '                        width: Theme.dp(42)\n'
        '                        height: Theme.dp(42)\n'
        '                        shape: "cookie9"\n'
        '                        color: Theme.primaryContainer\n\n'
        '                        WidgetGlyph {\n'
        '                            anchors.centerIn: parent\n'
        '                            name: menu.frame ? menu.frame.wtype : "clock"\n'
        '                            size: Theme.dp(20)\n'
        '                            color: Theme.fgPrimaryContainer\n'
        '                        }\n\n'
        '                    }\n'
        '                // options: switches as one grouped list, choices under their labels\n'
        '                Section {\n'
        '                    visible: menu.optionList.length > 0\n'
        '                    title: I18n.tr("Options")\n\n'
        '                    Column {\n'
        '                        visible: menu.boolOptions.length > 0\n'
        '                    }\n\n'
        '                    Repeater {\n'
        '                        model: menu.otherOptions\n',
        encoding="utf-8",
    )
    (cfg / "lucidwidgets" / "WidgetPanel.qml").write_text(
        '        "sun": I18n.tr("sunrise sunset daylight dawn dusk day length")\n',
        encoding="utf-8",
    )
    return {p: p.read_text(encoding="utf-8") for p in cfg.rglob("*.qml")}


def run_env(tmp_home: pathlib.Path) -> dict[str, str]:
    env = os.environ.copy()
    env["HOME"] = str(tmp_home)
    env["XDG_CONFIG_HOME"] = str(tmp_home / ".config")
    env["XDG_CACHE_HOME"] = str(tmp_home / ".cache")
    return env


def test_fresh_roundtrip() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        tmp_home = pathlib.Path(tmp)
        cfg = tmp_home / ".config" / "quickshell"
        originals = make_mock_lucid(cfg, with_v1_salah=False)
        env = run_env(tmp_home)

        # Fake qs in PATH for CI runners where quickshell isn't installed
        fake_bin = tmp_home / "bin"
        fake_bin.mkdir()
        fake_qs = fake_bin / "qs"
        fake_qs.write_text("#!/usr/bin/env bash\nexit 0\n", encoding="utf-8")
        fake_qs.chmod(0o755)
        env["PATH"] = f"{fake_bin}:{env['PATH']}"

        # 1. Standalone install must not touch Lucid
        subprocess.run([INSTALL_SH], env=env, check=True, stdout=subprocess.DEVNULL)
        assert (tmp_home / ".config" / "quickshell-salah-widget" / "SalahWidget.qml").exists()
        assert (tmp_home / ".config" / "quickshell-salah-widget" / "shell.qml").exists()
        for p, orig in originals.items():
            assert p.read_text(encoding="utf-8") == orig, f"Standalone install modified {p}"

        # 2. Lucid install applies all patches & creates backups
        subprocess.run([INSTALL_SH, "--lucid-install"], env=env, check=True, stdout=subprocess.DEVNULL)
        assert (cfg / "lucidsalah" / "SalahWidget.qml").exists()
        assert (cfg / "lucidwidgets" / "SalahWidget.qml").exists()
        assert '"id": "jamat"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"id": "pill"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"group": "extras"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"group": "jamat"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"key": "visibleRows"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"key": "hijriOffset"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"key": "jamatJumuah"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"inputMode": "time"' in (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"salah": "nightlight"' in (cfg / "lucidwidgets" / "WidgetGlyph.qml").read_text(encoding="utf-8")
        frame_txt = (cfg / "lucidwidgets" / "WidgetFrame.qml").read_text(encoding="utf-8")
        assert "bodyItem" in frame_txt
        assert "preferredHeight" in frame_txt
        assert 'e.wtype === "salah"' in (cfg / "lucidwidgets" / "WidgetLayer.qml").read_text(encoding="utf-8")
        menu_txt = (cfg / "lucidwidgets" / "WidgetMenu.qml").read_text(encoding="utf-8")
        assert "optionVisible" in menu_txt
        assert "id: boolListComp" in menu_txt
        assert "id: textListComp" in menu_txt
        assert "expandedGroups" in menu_txt
        assert "model: menu.optionGroups" in menu_txt
        assert "model: menu.sliderOptions" in menu_txt
        assert "trow.modelData.whenTrue" in menu_txt
        assert "formatOptionDisplay" in menu_txt
        assert "optionActionLabel" in menu_txt
        assert "focusTextAt" in menu_txt
        assert '"salah":' in (cfg / "lucidwidgets" / "WidgetPanel.qml").read_text(encoding="utf-8")

        # 3. Second Lucid install must be byte-for-byte idempotent
        after_first = {p: p.read_text(encoding="utf-8") for p in originals}
        subprocess.run([INSTALL_SH, "--lucid-install"], env=env, check=True, stdout=subprocess.DEVNULL)
        after_second = {p: p.read_text(encoding="utf-8") for p in originals}
        assert after_first == after_second, "Second --lucid-install was not idempotent!"

        # 4. Uninstall must restore every original file exactly
        subprocess.run([INSTALL_SH, "--lucid-uninstall"], env=env, check=True, stdout=subprocess.DEVNULL)
        assert not (cfg / "lucidsalah").exists()
        assert not (cfg / "lucidwidgets" / "SalahWidget.qml").exists()
        for p, orig in originals.items():
            assert p.read_text(encoding="utf-8") == orig, f"Uninstall failed to restore {p}"


def test_upgrade_from_v1() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        tmp_home = pathlib.Path(tmp)
        cfg = tmp_home / ".config" / "quickshell"
        make_mock_lucid(cfg, with_v1_salah=True)
        env = run_env(tmp_home)

        subprocess.run([INSTALL_SH, "--lucid-install"], env=env, check=True, stdout=subprocess.DEVNULL)
        wtxt = (cfg / "Widgets.qml").read_text(encoding="utf-8")
        assert '"id": "jamat"' in wtxt, "v1.0 entry was not upgraded with jamat variant"
        assert '"key": "reminderSound"' in wtxt, "v1.0 entry was not upgraded with reminderSound"
        assert '"inputMode": "time"' in wtxt, "v1.0 entry was not upgraded with inputMode: time"
        assert wtxt.count('"id": "salah"') == 1, "Upgrade duplicated the salah entry!"


def test_upgrade_menu_from_v1_1() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        tmp_home = pathlib.Path(tmp)
        cfg = tmp_home / ".config" / "quickshell"
        make_mock_lucid(cfg, with_v1_salah=True)
        # Simulate an older v1.0/v1.1 WidgetMenu patch lacking actionBtn, whenTrue, and formatOptionDisplay
        (cfg / "lucidwidgets" / "WidgetMenu.qml").write_text(
            '    readonly property real panelW: Math.min(Theme.dp(392), menu.fieldW - menu.edge * 2)\n'
            '    readonly property var boolOptions: menu.optionList.filter((o) => {\n'
            '        return o.type === "bool";\n'
            '    })\n'
            '    readonly property var textOptions: menu.optionList.filter((o) => {\n'
            '        return o.type === "text";\n'
            '    })\n'
            '    readonly property var otherOptions: menu.optionList.filter((o) => {\n'
            '        return o.type !== "bool" && o.type !== "text";\n'
            '    })\n'
            '    component Section: Column {\n'
            '        LText {\n'
            '            leftPadding: Theme.dp(4)\n'
            '            role: "labelMedium"\n'
            '            weight: 620\n'
            '            color: Theme.primary\n'
            '            text: sec.title\n'
            '        }\n\n'
            '    }\n'
            '                // options: switches as one grouped list, choices under their labels\n'
            '                Section {\n'
            '                    visible: menu.optionList.length > 0\n'
            '                    title: I18n.tr("Options")\n\n'
            '                    Repeater {\n'
            '                        model: menu.textOptions\n\n'
            '                        Column {\n'
            '                            id: trow\n'
            '                        }\n'
            '                    }\n\n'
            '                    Repeater {\n'
            '                        model: menu.otherOptions\n',
            encoding="utf-8",
        )
        env = run_env(tmp_home)

        subprocess.run([INSTALL_SH, "--lucid-install"], env=env, check=True, stdout=subprocess.DEVNULL)
        menu_txt = (cfg / "lucidwidgets" / "WidgetMenu.qml").read_text(encoding="utf-8")
        assert "id: boolListComp" in menu_txt, "WidgetMenu was not upgraded with boolListComp"
        assert "id: textListComp" in menu_txt, "WidgetMenu was not upgraded with textListComp"
        assert "expandedGroups" in menu_txt, "WidgetMenu was not upgraded with collapsible groups"
        assert "model: menu.sliderOptions" in menu_txt, "WidgetMenu was not upgraded with sliderOptions"
        assert "brow.actionLabel" in menu_txt, "Switch row was not upgraded with action button"
        assert "optionActionLabel" in menu_txt
        assert "formatOptionDisplay" in menu_txt, "textRep was not upgraded with formatOptionDisplay"
        assert "formatOptionInput" in menu_txt, "textRep was not upgraded with formatOptionInput"
        assert "trow.modelData.whenTrue" in menu_txt, "textRep was not upgraded with whenTrue"
        assert "focusTextAt" in menu_txt, "textRep was not upgraded with focusTextAt"

        # Second run must be byte-for-byte idempotent
        after_first = menu_txt
        subprocess.run([INSTALL_SH, "--lucid-install"], env=env, check=True, stdout=subprocess.DEVNULL)
        after_second = (cfg / "lucidwidgets" / "WidgetMenu.qml").read_text(encoding="utf-8")
        assert after_first == after_second, "Upgraded WidgetMenu.qml was not idempotent on second run!"


if __name__ == "__main__":
    test_fresh_roundtrip()
    print("installer test_fresh_roundtrip: PASS")
    test_upgrade_from_v1()
    print("installer test_upgrade_from_v1: PASS")
    test_upgrade_menu_from_v1_1()
    print("installer test_upgrade_menu_from_v1_1: PASS")
