import QtQuick
import "Hid.js" as Hid
import "Environment.js" as Environment
import "Terminal.js" as Terminal

// Keep the optional import behind a component check. Callers select an
// operation, never a command line or device-supplied argument.
Item {
    id: root
    property bool active: false
    signal finished(int exitCode, string stdout)

    onActiveChanged: {
        if (!active) {
            cancel();
            engine.active = false;
        }
    }

    function readHid() {
        if (!active || !engine.available()) {
            return false;
        }
        engine.executor.connectSource(Hid.command);
        return true;
    }

    function inspectPackages() {
        if (!active || !engine.available()) {
            return false;
        }
        engine.executor.connectSource(Terminal.shellCommand(["timeout", "3s", "sh", "-c", Environment.inspectCommand]));
        return true;
    }

    function startTerminal(argv) {
        if (!active || !engine.available()) {
            return false;
        }
        engine.executor.connectSource(Terminal.shellCommand(["setsid", "-f", "--"].concat(argv)) + " </dev/null >/dev/null 2>&1");
        return true;
    }

    function cancel() {
        if (engine.executor) {
            engine.executor.connectedSources = [];
        }
    }

    Loader {
        id: engine
        readonly property var executor: item
        property bool checked: false
        active: false

        function available() {
            if (!checked) {
                checked = true;
                const component = Qt.createComponent("LocalExecutableEngine.qml");
                if (component.status === Component.Ready) {
                    sourceComponent = component;
                }
            }
            if (!sourceComponent) {
                return false;
            }
            active = true;
            if (!executor?.valid) {
                sourceComponent = null;
                return false;
            }
            return !executor.connectedSources.length;
        }
    }
    Connections {
        target: root.active ? engine.executor : null
        function onNewData(source, data) {
            engine.executor.disconnectSource(source);
            root.finished(data["exit code"], data.stdout);
        }
    }
}
