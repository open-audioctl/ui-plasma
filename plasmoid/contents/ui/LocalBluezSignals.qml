pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: root
    required property LocalDiscovery discovery

    DBus.SignalWatcher {
        enabled: root.discovery.active
        busType: DBus.BusType.System
        service: "org.freedesktop.DBus"
        path: "/org/freedesktop/DBus"
        iface: "org.freedesktop.DBus"

        function dbusNameOwnerChanged(name) {
            if (String(name) === "org.bluez") {
                root.discovery.refresh();
            }
        }
    }

    DBus.SignalWatcher {
        enabled: root.discovery.active
        busType: DBus.BusType.System
        service: "org.bluez"
        path: "/"
        iface: "org.freedesktop.DBus.ObjectManager"

        function dbusInterfacesAdded(path, interfaces) {
            if (interfaces["org.bluez.Device1"]) {
                root.discovery.refresh();
            }
        }
        function dbusInterfacesRemoved(path, interfaces) {
            if (interfaces.includes("org.bluez.Device1")) {
                root.discovery.refresh();
            }
        }
    }

    Instantiator {
        model: root.discovery.devicePaths
        delegate: DBus.SignalWatcher {
            required property string modelData
            enabled: root.discovery.active
            busType: DBus.BusType.System
            service: "org.bluez"
            path: modelData
            iface: "org.freedesktop.DBus.Properties"

            function dbusPropertiesChanged(iface, changed, invalidated) {
                if (String(iface) !== "org.bluez.Device1") {
                    return;
                }
                for (const key of ["Connected", "Blocked", "UUIDs", "Name", "Modalias"]) {
                    if (changed[key] !== undefined || invalidated.includes(key)) {
                        root.discovery.refresh();
                        return;
                    }
                }
            }
        }
    }
}
