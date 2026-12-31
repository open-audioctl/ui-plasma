pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: bus

    readonly property string serviceName: "io.github.open_audioctl.Daemon"
    readonly property string managerPath: "/io/github/open_audioctl"
    readonly property string managerInterface: "io.github.open_audioctl.Manager1"
    readonly property string deviceInterface: "io.github.open_audioctl.Device1"

    required property bool active
    required property var devicePaths
    readonly property bool registered: serviceWatcher.registered

    signal pathsChanged(var paths)
    signal driversReloaded()
    signal overviewChanged(string path)
    signal sectionChanged(string path, string sectionId)
    signal assetChanged(string assetId)

    visible: false
    width: 0
    height: 0

    function call(path, iface, member, args) {
        if (!serviceWatcher.registered) {
            return null;
        }
        return DBus.SessionBus.asyncCall({
            service: serviceName,
            path: path,
            iface: iface,
            member: member,
            arguments: args
        });
    }

    DBus.DBusServiceWatcher {
        id: serviceWatcher
        busType: DBus.BusType.Session
        watchedService: bus.serviceName
    }

    DBus.Properties {
        id: managerProps
        busType: DBus.BusType.Session
        service: bus.serviceName
        path: bus.managerPath
        iface: bus.managerInterface
        onPropertiesChanged: function (_interfaceName, changedProperties) {
            if (!changedProperties) {
                return;
            }
            if (changedProperties.InstalledDrivers !== undefined) {
                bus.driversReloaded();
            }
            if (changedProperties.DevicePaths !== undefined) {
                bus.pathsChanged(changedProperties.DevicePaths);
            }
        }
        onRefreshed: {
            if (properties && properties.DevicePaths !== undefined) {
                bus.pathsChanged(properties.DevicePaths);
            }
        }
    }

    DBus.SignalWatcher {
        id: managerSignals
        enabled: serviceWatcher.registered
        busType: DBus.BusType.Session
        service: bus.serviceName
        path: bus.managerPath
        iface: bus.managerInterface

        function dbusDriversReloaded(_driverIds) {
            bus.driversReloaded();
        }
    }

    // Per-device Properties + SignalWatcher active only while UI is open.
    Instantiator {
        model: (bus.active && serviceWatcher.registered) ? bus.devicePaths : []

        delegate: QtObject {
            id: deviceWatcher
            required property string modelData

            property DBus.Properties devProps: DBus.Properties {
                busType: DBus.BusType.Session
                service: bus.serviceName
                path: deviceWatcher.modelData
                iface: bus.deviceInterface
                onPropertiesChanged: function (_iface, changed) {
                    if (!changed || !bus.active) {
                        return;
                    }
                    if (changed.Revision !== undefined || changed.Connected !== undefined || changed.Writable !== undefined) {
                        bus.overviewChanged(deviceWatcher.modelData);
                    }
                    if (changed.AssetId !== undefined && changed.AssetId) {
                        bus.assetChanged(String(changed.AssetId));
                    }
                }
            }

            property DBus.SignalWatcher devSignals: DBus.SignalWatcher {
                enabled: serviceWatcher.registered && bus.active
                busType: DBus.BusType.Session
                service: bus.serviceName
                path: deviceWatcher.modelData
                iface: bus.deviceInterface

                function dbusOverviewChanged() {
                    bus.overviewChanged(deviceWatcher.modelData);
                }
                function dbusSectionChanged(sectionId) {
                    if (!bus.active) {
                        return;
                    }
                    bus.sectionChanged(deviceWatcher.modelData, String(sectionId));
                }
            }
        }
    }
}
