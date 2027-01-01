pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

Item {
    id: bus

    readonly property string serviceName: "io.github.open_audioctl.Daemon"
    readonly property string managerPath: "/io/github/open_audioctl"
    readonly property string managerInterface: "io.github.open_audioctl.Manager1"
    readonly property string recommendationsInterface: "io.github.open_audioctl.Recommendations1"
    readonly property string deviceInterface: "io.github.open_audioctl.Device1"
    readonly property string propertiesInterface: "org.freedesktop.DBus.Properties"

    required property bool active
    required property var devicePaths
    property string owner: ""
    property int ownerGeneration: 0
    readonly property bool registered: owner.length > 0
    readonly property bool watching: active && registered
    property bool recommendationsActive: false
    property var activation: null
    readonly property bool supportsSignals: typeof DBus.SignalWatcher !== "undefined"

    signal ownerLeaving()
    signal managerChanged()
    signal driversReloaded()
    signal overviewChanged(string path)
    signal sectionChanged(string path, string sectionId)
    signal assetChanged(string assetId)
    signal recommendationsChanged()

    visible: false
    width: 0
    height: 0

    // Explicit input signatures avoid an asynchronous Introspect round trip. In
    // particular, CloseSession must never overtake the call opening the session.
    readonly property var signatures: ({
        GetAll: "(s)", GetAsset: "(s)", SetProxy: "(s)", GetOverview: "(s)",
        ReadSection: "(ss)", ReadMetrics: "(s)", SetControl: "(ssbs)", InvokeAction: "(ssbs)"
    })

    function call(path, iface, member, args) {
        if (!registered) {
            return null;
        }
        return DBus.SessionBus.asyncCall({
            service: owner,
            path: path,
            iface: iface,
            member: member,
            signature: signatures[member] || "",
            arguments: args
        });
    }

    function getAll(path, iface) {
        return call(path, propertiesInterface, "GetAll", [iface]);
    }

    // Opening the popup again can race an earlier activation. Keep one request
    // until the bus replies, even if its original caller has stopped waiting.
    function startService() {
        if (activation) {
            return activation;
        }
        const reply = DBus.SessionBus.asyncCall({
            service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus",
            iface: "org.freedesktop.DBus", member: "StartServiceByName",
            signature: "(su)", arguments: [serviceName, 0]
        });
        if (!reply.isFinished) {
            activation = reply;
            reply.finished.connect(function () { bus.activation = null; });
        }
        return reply;
    }

    function setOwner(next) {
        if (owner === next) {
            return;
        }
        if (registered) {
            ownerLeaving();
            ownerGeneration++;
            owner = "";
        }
        owner = next;
    }

    // DBusServiceWatcher only reports transitions between owned and unowned.
    // Resolve the unique name so a replacement cannot inherit pending calls.
    function checkOwner(ready) {
        if (!serviceWatcher.registered) {
            setOwner("");
            return;
        }
        const generation = ownerGeneration;
        const reply = DBus.SessionBus.asyncCall({
            service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus",
            iface: "org.freedesktop.DBus", member: "GetNameOwner",
            signature: "(s)", arguments: [serviceName]
        });
        function resolved() {
            if (generation !== ownerGeneration || !serviceWatcher.registered) {
                return;
            }
            if (reply.isError) {
                setOwner("");
                return;
            }
            const next = String(reply.value);
            if (owner !== next) {
                setOwner(next);
            } else if (ready) {
                ready();
            }
        }
        if (reply.isFinished) {
            resolved();
        } else {
            reply.finished.connect(resolved);
        }
    }

    DBus.DBusServiceWatcher {
        id: serviceWatcher
        busType: DBus.BusType.Session
        watchedService: bus.serviceName
        onRegisteredChanged: bus.checkOwner(null)
    }

    Loader {
        id: adapter
        // The name watcher can have a queued unregistration signal when the
        // service watcher fires. Disable subscriptions without deleting it.
        active: bus.supportsSignals || bus.watching
        Component.onCompleted: setSource(bus.supportsSignals ? "AudioBusSignals.qml" : "AudioBusPolling.qml", { bus: bus })
    }
}
