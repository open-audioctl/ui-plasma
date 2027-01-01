pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.workspace.dbus as DBus
import "Hid.js" as Hid
import "Recommendations.js" as Recommendations

Item {
    id: root

    property bool active: false
    property Sound sound
    signal discovered(var candidates)

    property int generation: 0
    property bool queued: false
    property var pending: null
    property var bluetooth: null
    property var usb: null
    property var devicePaths: []

    function refresh() {
        if (!active) {
            return;
        }
        if (deadline.running) {
            queued = true;
        } else if (!debounce.running) {
            debounce.start();
        }
    }

    onActiveChanged: {
        if (active) {
            refresh();
            return;
        }
        ++generation;
        debounce.stop();
        deadline.stop();
        poll.stop();
        queued = false;
        bluetooth = usb = null;
        devicePaths = [];
    }

    function scan() {
        poll.restart();
        ++generation;
        bluetooth = usb = null;
        deadline.start();
        if (!executable.readHid()) {
            usb = [];
        }
        if (!pending) {
            queryOwner();
        } else if (pending.expired) {
            acceptObjects(null);
        }
    }

    // Plasma exposes no cancellation for asyncCall. Keep one slot occupied
    // until the actual reply, even after the snapshot deadline or a reopen.
    function request(message, accept) {
        const epoch = generation;
        const reply = DBus.SystemBus.asyncCall(message);
        pending = { reply: reply, expired: false };
        function done() {
            const expired = root.pending.expired;
            root.pending = null;
            if (expired) {
                root.refresh();
                return;
            }
            if (!root.active || !deadline.running) {
                return;
            }
            if (epoch !== root.generation) {
                root.queryOwner();
                return;
            }
            accept(reply.isError ? null : reply.value);
        }
        if (reply.isFinished) {
            done();
        } else {
            reply.finished.connect(done);
        }
    }

    function queryOwner() {
        // Address the existing owner directly. Opening a mixer shouldn't
        // activate Bluetooth or direct an old request to a replacement.
        request({
            service: "org.freedesktop.DBus", path: "/org/freedesktop/DBus",
            iface: "org.freedesktop.DBus", member: "GetNameOwner",
            signature: "(s)", arguments: ["org.bluez"]
        }, owner => {
            // Subscribe after joining the system bus, before the snapshot.
            if (!events.item && typeof DBus.SignalWatcher !== "undefined") {
                events.setSource("LocalBluezSignals.qml", { discovery: root });
            }
            if (!owner) {
                acceptObjects(null);
                return;
            }
            request({
                service: String(owner), path: "/", iface: "org.freedesktop.DBus.ObjectManager",
                member: "GetManagedObjects", arguments: []
            }, acceptObjects);
        });
    }

    function acceptObjects(objects) {
        const paths = [];
        let count = 0;
        for (const path in objects) {
            const device = objects[path]["org.bluez.Device1"];
            if (++count > 2048 || (device && (paths.length >= 128 || device.UUIDs?.length > 256))) {
                objects = null;
                paths.length = 0;
                break;
            }
            if (device) {
                paths.push(path);
            }
        }
        if (events.item && (paths.length !== devicePaths.length || paths.some((path, i) => path !== devicePaths[i]))) {
            devicePaths = paths;
        }
        bluetooth = Recommendations.bluetoothCandidates(objects);
        publish();
    }

    function publish() {
        if (deadline.running && (bluetooth === null || usb === null)) {
            return;
        }
        deadline.stop();
        if (queued) {
            queued = false;
            refresh();
            return;
        }
        discovered((bluetooth ?? []).concat(usb ?? []));
    }

    Timer {
        id: debounce
        interval: 100
        onTriggered: root.scan()
    }
    Timer {
        id: deadline
        interval: 1250
        onTriggered: {
            if (root.pending) {
                root.pending.expired = true;
            }
            executable.cancel();
            root.publish();
        }
    }
    Timer {
        id: poll
        // HID can change without a Pulse card. Also covers Plasma 6.3,
        // which has no SignalWatcher for BlueZ property changes.
        interval: 1800
        onTriggered: root.refresh()
    }

    LocalExecutable {
        id: executable
        active: root.active
        onFinished: (exitCode, stdout) => {
            if (root.active && deadline.running) {
                root.usb = exitCode === 0 ? Hid.candidates(stdout) : [];
                root.publish();
            }
        }
    }
    Loader { id: events }

    // Pulse card and transport changes invalidate discovery. Their names
    // and USB product IDs alone cannot prove a Bluetooth or HID match.
    component AudioDevices: Instantiator {
        property bool microphone: false
        readonly property var audio: root.active ? root.sound : null
        model: audio ? (microphone ? audio.inputs : audio.outputs) : null
        onObjectAdded: root.refresh()
        onObjectRemoved: root.refresh()
        delegate: QtObject {
            required property var model
            readonly property var device: model.PulseObject
            readonly property var attrs: device?.properties ?? ({})
            readonly property string transport: [device?.cardIndex, attrs["device.bus"], attrs["device.id"],
                attrs["device.vendor.id"], attrs["device.product.id"], attrs["api.bluez5.codec"]].join(":")
            onTransportChanged: root.refresh()
        }
    }
    AudioDevices {}
    AudioDevices { microphone: true }
}
