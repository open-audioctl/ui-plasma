pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property bool active: false
    property bool busy: false
    signal inventory(bool ok, string text)

    function inspect() {
        if (!active || busy || !query.inspectPackages()) {
            return false;
        }
        busy = true;
        deadline.restart();
        return true;
    }

    function launch(argv) {
        return active && argv.length > 0 && terminal.startTerminal(argv);
    }

    onActiveChanged: {
        if (!active) {
            deadline.stop();
            busy = false;
        }
    }

    Timer {
        id: deadline
        interval: 4500
        onTriggered: {
            query.cancel();
            root.busy = false;
            root.inventory(false, "");
        }
    }

    LocalExecutable {
        id: query
        active: root.active
        onFinished: (code, text) => {
            deadline.stop();
            root.busy = false;
            root.inventory(code === 0 && text.length < 65536, text);
        }
    }

    LocalExecutable {
        id: terminal
        active: root.active
    }
}
