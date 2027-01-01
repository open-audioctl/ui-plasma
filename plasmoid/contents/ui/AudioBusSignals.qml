pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: adapter
    required property AudioBus bus
    readonly property string owner: bus.owner

    DBus.SignalWatcher {
        enabled: adapter.bus.watching
        busType: DBus.BusType.Session
        service: "org.freedesktop.DBus"
        path: "/org/freedesktop/DBus"
        iface: "org.freedesktop.DBus"

        function dbusNameOwnerChanged(name, oldOwner, nextOwner) {
            if (adapter.bus.watching && String(name) === adapter.bus.serviceName && String(oldOwner) === adapter.owner) {
                adapter.bus.setOwner(String(nextOwner));
            }
        }
    }

    DBus.SignalWatcher {
        enabled: adapter.bus.watching
        busType: DBus.BusType.Session
        service: adapter.owner
        path: adapter.bus.managerPath
        iface: adapter.bus.propertiesInterface

        function dbusPropertiesChanged(iface, changed) {
            if (!adapter.bus.watching || String(iface) !== adapter.bus.managerInterface) {
                return;
            }
            if (changed.DevicePaths !== undefined || changed.InstalledDrivers !== undefined) {
                adapter.bus.managerChanged();
            }
        }
    }

    DBus.SignalWatcher {
        enabled: adapter.bus.watching
        busType: DBus.BusType.Session
        service: adapter.owner
        path: adapter.bus.managerPath
        iface: adapter.bus.managerInterface

        function dbusDriversReloaded() {
            if (adapter.bus.watching) {
                adapter.bus.driversReloaded();
            }
        }
    }

    DBus.SignalWatcher {
        enabled: adapter.bus.watching && adapter.bus.recommendationsActive
        busType: DBus.BusType.Session
        service: adapter.owner
        path: adapter.bus.managerPath
        iface: adapter.bus.recommendationsInterface

        function dbusRecommendationsChanged() {
            if (adapter.bus.watching && adapter.bus.recommendationsActive) {
                adapter.bus.recommendationsChanged();
            }
        }
    }

    Instantiator {
        model: adapter.bus.watching ? adapter.bus.devicePaths : []
        delegate: QtObject {
            id: watcher
            required property string modelData

            property DBus.SignalWatcher properties: DBus.SignalWatcher {
                busType: DBus.BusType.Session
                service: adapter.owner
                path: watcher.modelData
                iface: adapter.bus.propertiesInterface

                function dbusPropertiesChanged(iface, changed) {
                    if (String(iface) !== adapter.bus.deviceInterface) {
                        return;
                    }
                    if (changed.Revision !== undefined || changed.Connected !== undefined || changed.Writable !== undefined) {
                        adapter.bus.overviewChanged(watcher.modelData);
                    }
                    if (changed.AssetId !== undefined && String(changed.AssetId)) {
                        adapter.bus.assetChanged(String(changed.AssetId));
                    }
                }
            }

            property DBus.SignalWatcher signals: DBus.SignalWatcher {
                busType: DBus.BusType.Session
                service: adapter.owner
                path: watcher.modelData
                iface: adapter.bus.deviceInterface

                function dbusOverviewChanged() {
                    adapter.bus.overviewChanged(watcher.modelData);
                }
                function dbusSectionChanged(sectionId) {
                    adapter.bus.sectionChanged(watcher.modelData, String(sectionId));
                }
            }
        }
    }
}
