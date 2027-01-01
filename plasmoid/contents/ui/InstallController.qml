pragma ComponentBehavior: Bound

import QtQuick
import "Environment.js" as Environment
import "Transactions.js" as Transactions
import "Terminal.js" as Terminal
import "Release.js" as Release

Item {
    id: root

    visible: false
    required property RecommendationSource source
    property bool active: false
    property string preferredHelper: "paru"
    property var overviews: []
    property var environment: null
    property string phase: "idle"
    property string error: ""
    property var selection: null
    property var transaction: null
    property string target: ""
    property double started: 0
    property double completed: 0
    property bool refreshed: false
    property bool seenRunning: false
    property string ignoredReceipt: ""
    readonly property bool busy: ["checking", "launching", "running", "verifying"].includes(phase)
    readonly property bool bothHelpers: Boolean(environment?.paru && environment?.yay)
    readonly property string sourceLocation: environment?.source ?? "none"
    signal refreshRequested()

    function proposal(record) {
        if (!environment) {
            return null;
        }
        const info = Object.assign({}, environment, {status: source.support.status});
        if (source.support.records.some(r => r.state === "busy")) {
            info.running = true;
        }
        return Transactions.plan(info, record, preferredHelper);
    }

    function selectedRecord() {
        if (!selection) {
            return null;
        }
        return source.support.offers.find(record => record.modelId === selection.modelId && record.driverId === selection.driverId);
    }

    function prepare(record) {
        if (!active || busy) {
            return;
        }
        selection = record || null;
        target = selection?.driverId ?? "base";
        transaction = proposal(selection);
        phase = "confirm";
        error = transaction?.error ?? "";
        if (!environment) {
            inspect();
        }
    }

    function dismiss() {
        if (!busy) {
            selection = transaction = null;
            target = error = "";
            phase = "idle";
            ignoredReceipt = receiptKey(environment?.last);
        }
    }

    function confirm() {
        if (!active || phase !== "confirm" || !transaction?.command || transaction.error || !transaction.terminal) {
            return;
        }
        phase = "checking";
        deadline.restart();
        if (selection) {
            source.recheck();
        } else {
            inspect();
        }
    }

    function retry() {
        if (!active || busy) {
            return;
        }
        dismiss();
        source.refresh();
        inspect();
    }

    function fail(code) {
        deadline.stop();
        poll.stop();
        phase = "failed";
        error = code;
    }

    function inspect() {
        if (active && !runner.busy && !runner.inspect()) {
            fail("launcher_unavailable");
        }
    }

    function launch() {
        const record = selectedRecord();
        if (selection && (!record || record.modelId !== selection.modelId)) {
            fail("disconnected");
            return;
        }
        const next = proposal(record);
        if (!next || next.error || !next.terminal || transaction.command !== next.command
                || next.terminal !== transaction.terminal || next.driverId !== transaction.driverId) {
            transaction = next;
            phase = "confirm";
            error = next?.error || "plan_changed";
            return;
        }
        const argv = Terminal.launch(next);
        if (!argv.length || !runner.launch(argv)) {
            fail("terminal_failed");
            return;
        }
        started = Math.floor(Date.now() / 1000);
        completed = 0;
        refreshed = seenRunning = false;
        phase = "launching";
        error = "";
        poll.restart();
    }

    function receiptKey(last) {
        return last ? [last.driverId, last.code, last.time].join(":") : "";
    }

    function hasOverview(record) {
        return overviews.some(s => s?.device?.driverId === record.driverId
            && record.driverId + "/" + s.device.model === record.modelId && s.connected !== false
            && (s.sections?.length || s.quickControls?.length || s.metrics?.length));
    }

    function verifyResult() {
        if (phase !== "verifying" || !active) {
            return;
        }
        const records = source.support.records;
        const record = records.find(r => r.driverId === target);
        const elapsed = Date.now() - completed;
        if (target === "base" && source.support.status === "ready") {
            phase = "ready";
        } else if (record?.state === "bound" && hasOverview(record)) {
            phase = "ready";
        } else if (elapsed >= 5500) {
            if (!record && target !== "base" && source.support.status === "ready") {
                phase = "waiting";
            } else {
                fail(record && record.state !== "bound" ? record.reason : "recheck");
            }
        } else {
            if (elapsed >= 1000 && !refreshed && source.support.status === "ready" && !records.some(r => r.state === "busy")) {
                refreshed = true;
                refreshRequested();
            }
            poll.restart();
        }
    }

    function acceptInventory(data) {
        environment = data;
        if (phase === "checking") {
            deadline.stop();
            launch();
            return;
        }
        const last = data.last;
        const now = Date.now() / 1000;
        const fresh = last && last.time >= started && last.time <= now + 1 && receiptKey(last) !== ignoredReceipt
            && (target ? last.driverId === target : now - last.time < 600);
        if (data.running) {
            if (phase !== "launching" && phase !== "running") {
                target = "";
                transaction = selection = null;
                ignoredReceipt = receiptKey(last);
            }
            phase = "running";
            seenRunning = true;
            poll.restart();
        } else if (fresh && ["idle", "running", "launching"].includes(phase)) {
            ignoredReceipt = receiptKey(last);
            target = last.driverId;
            const pkg = Release.PACKAGES.find(p => (p.driverId || "base") === target);
            if (last.code !== 0) {
                fail(last.code === 130 || last.code === 129 ? "cancelled" : "install_failed");
            } else if (!pkg || !Transactions.installedAtTarget(data, pkg.package)
                       || transaction?.packages.some(name => !Transactions.installedAtTarget(data, name))) {
                fail("not_installed");
            } else {
                phase = "verifying";
                completed = Date.now();
                refreshed = false;
                source.refresh();
                poll.restart();
            }
        } else if (phase === "running" || phase === "launching") {
            if (seenRunning || now - started > 6) {
                fail(seenRunning ? "interrupted" : "terminal_failed");
            } else {
                poll.restart();
            }
        } else if (phase === "confirm") {
            prepare(selection);
        }
    }

    onPreferredHelperChanged: {
        if (phase === "confirm") {
            prepare(selection);
        }
    }
    onActiveChanged: {
        if (active) {
            Qt.callLater(inspect);
        } else {
            deadline.stop();
            poll.stop();
            environment = null;
            if (phase === "checking" || phase === "confirm") {
                phase = "idle";
                dismiss();
            } else if (phase === "verifying") {
                phase = "idle";
                ignoredReceipt = "";
            }
        }
    }

    InstallProcess {
        id: runner
        active: root.active
        onInventory: function (ok, text) {
            if (!root.active) {
                return;
            }
            const data = ok ? Environment.parse(text) : null;
            if (data) {
                root.acceptInventory(data);
            } else {
                root.fail("inspection_failed");
            }
        }
    }
    Connections {
        target: root.source.support
        function onObserved() {
            if (root.phase === "checking" && root.active) {
                root.inspect();
            }
        }
    }
    Timer {
        id: deadline
        interval: 5000
        onTriggered: root.fail("recheck")
    }
    Timer {
        id: poll
        interval: 450
        onTriggered: {
            if (root.phase === "verifying") {
                root.verifyResult();
            } else if (runner.busy) {
                restart();
            } else {
                root.inspect();
            }
        }
    }
}
