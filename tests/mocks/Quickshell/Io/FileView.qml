import QtQuick

QtObject {
    property string path: ""
    property bool blockLoading: false
    property bool printErrors: false
    property string _content: ""

    signal loaded()
    signal loadFailed(var error)

    function text() {
        return _content;
    }

    function setText(val) {
        _content = String(val || "");
    }

    function reload() {
        loaded();
    }
}
