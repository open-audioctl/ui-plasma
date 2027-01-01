pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    visible: false
    property bool active: false
    property bool localDiscoveryEnabled: true
    property Sound sound
    property AudioBus bus
    readonly property alias support: state

    property var pending: null
    property string pendingOwner: ""
    property bool dirty: false

    SupportState {
        id: state
        active: root.active
    }

    LocalDiscovery {
        id: local
        active: root.active && root.localDiscoveryEnabled && (root.support.status === "absent" || root.support.status === "legacy")
        sound: root.sound
        onDiscovered: function (candidates) {
            root.support.acceptLocal(candidates, root.support.generation);
        }
    }

    Binding {
        target: root.bus
        property: "recommendationsActive"
        when: root.bus !== null
        value: root.active && root.support.status !== "legacy" && root.support.status !== "failed"
    }

    Connections {
        target: root.active ? root.bus : null

        function onOwnerChanged() {
            root.cancel();
            root.support.reset();
            if (root.bus.owner) {
                root.schedule();
            } else {
                // Losing a running service is not evidence that the base is absent.
                root.support.setStatus("failed", "owner_lost");
            }
        }

        function onRecommendationsChanged() {
            root.schedule();
        }
    }

    onActiveChanged: {
        cancel();
        schedule();
    }
    onBusChanged: {
        cancel();
        support.reset();
        schedule();
    }

    function cancel() {
        debounce.stop();
        deadline.stop();
        // Plasma cannot cancel an asyncCall. A reopen on the same owner waits
        // for its old read to drain, then requests a fresh snapshot.
        if (!pendingOwner || pendingOwner !== bus?.owner || pending?.isFinished) {
            pending = null;
        }
        dirty = false;
    }

    function recheck() {
        if (local.active) {
            local.refresh();
        } else {
            schedule();
        }
    }

    // Only explicit retries and new popup sessions may request service activation.
    function refresh() {
        if (!active || !bus) {
            return;
        }
        if (support.status === "failed" || support.status === "absent" || support.status === "legacy") {
            support.reset();
        }
        schedule();
    }

    function schedule() {
        if (!active || !bus) {
            return;
        }
        if (pending) {
            dirty = bus.registered;
            if (!deadline.running) {
                deadline.start();
            }
        } else if (!debounce.running) {
            debounce.start();
        }
    }

    // Let the owner's signal subscriptions settle before the first read.
    Timer {
        id: debounce
        interval: 50
        onTriggered: root.request()
    }

    Timer {
        id: deadline
        interval: 4000
        onTriggered: root.fail("timeout")
    }

    function fail(reason) {
        cancel();
        support.reset();
        support.setStatus("failed", reason);
    }

    function request() {
        if (!active || !bus) {
            return;
        }
        const generation = support.generation;
        const activating = !bus.registered;
        if (activating) {
            support.setStatus("starting", "");
        }
        const reply = activating ? bus.startService()
            : bus.call(bus.managerPath, bus.recommendationsInterface, "GetRecommendations", []);
        pendingOwner = bus.owner;
        pending = reply;
        if (!deadline.running) {
            deadline.start();
        }

        function current() {
            return root.active && generation === root.support.generation && reply === root.pending;
        }
        function receive() {
            if (!current()) {
                return;
            }
            if (activating && !reply.isError) {
                // Await the unique owner from AudioBus, even for an already
                // running service. The activation reply carries no owner ID.
                return;
            }
            root.pending = null;
            if (reply.isError) {
                const error = String(reply.error.name);
                root.cancel();
                if (activating && error === "org.freedesktop.DBus.Error.ServiceUnknown") {
                    root.support.setStatus("absent", "");
                } else if (!activating && (error === "org.freedesktop.DBus.Error.UnknownInterface"
                            || error === "org.freedesktop.DBus.Error.UnknownMethod")) {
                    root.support.setStatus("legacy", "");
                } else {
                    root.fail(error);
                }
                return;
            }
            if (!root.support.acceptSnapshot(String(reply.value), generation) && root.support.revision < 0) {
                root.fail("invalid_snapshot");
                return;
            }
            if (root.support.status !== "starting") {
                deadline.stop();
            }
            if (root.dirty) {
                root.dirty = false;
                root.schedule();
            }
        }
        function deliver() {
            if (!current()) {
                if (!activating && root.pending === reply) {
                    root.pending = null;
                    if (root.dirty) {
                        root.dirty = false;
                        root.schedule();
                    }
                }
                return;
            }
            // Legacy Plasma can miss a direct owner swap between polling ticks.
            if (!activating && !root.bus.supportsSignals) {
                root.bus.checkOwner(receive);
            } else {
                receive();
            }
        }
        if (reply.isFinished) {
            deliver();
        } else {
            reply.finished.connect(deliver);
        }
    }
}
