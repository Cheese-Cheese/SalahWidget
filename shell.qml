import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    PanelWindow {
        id: win

        anchors {
            top: true
            right: true
        }

        margins {
            top: 24
            right: 24
        }

        implicitWidth: widget.implicitWidth
        implicitHeight: widget.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        SalahWidget {
            id: widget

            anchors.fill: parent
        }
    }
}
