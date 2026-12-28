pragma Singleton
import QtQuick

QtObject {
    function env(name) {
        if (name === "HOME")
            return "/tmp/salah-widget-test-home";
        return "";
    }
}
