pragma Singleton
import QtQuick

QtObject {
    property var commands: []

    function reset() {
        commands = [];
    }

    function record(cmd) {
        const next = commands.slice();
        next.push(cmd);
        commands = next;
    }
}
