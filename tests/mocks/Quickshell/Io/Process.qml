import QtQuick

QtObject {
    property var command: []
    property bool running: false
    property var stdout: null
    property var stderr: null

    signal exited(int exitCode, int exitStatus)

    onRunningChanged: {
        if (running) {
            ProcessRecorder.record(command);
            running = false;
        }
    }
}
