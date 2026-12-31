import QtQuick
import QtTest
import "../contents/ui"

TestCase {
    name: "BatteryPolling"
    property var requests: []
    property var receivedMetrics: []
    property var closedSessions: []

    BatteryPoll {
        id: poll
        interval: 25
        active: false
        generation: 1
        deviceIds: ["dev-1"]
        operationActiveIds: ({})
        onRequested: function (token) {
            requests.push(token);
        }
        onReceived: function (metrics, deviceId) {
            receivedMetrics.push({ deviceId: deviceId, metrics: metrics });
        }
        onCloseSessionRequested: function (deviceId) {
            closedSessions.push(deviceId);
        }
    }

    function init() {
        poll.active = false;
        requests = [];
        receivedMetrics = [];
        closedSessions = [];
        poll.deviceIds = ["dev-1"];
        poll.operationActiveIds = ({});
        poll.blocked = false;
        poll.generation++;
        poll.active = true;
    }

    function cleanup() {
        poll.active = false;
    }

    function test_recovers_without_reopening_and_preserves_zero_percent() {
        tryVerify(function () {
            return requests.length === 1;
        });
        compare(requests[0].deviceId, "dev-1");
        poll.finish(requests[0], null);
        compare(receivedMetrics.length, 0);
        verify(poll.errorText.length > 0);

        tryVerify(function () {
            return requests.length === 2;
        });
        poll.finish(requests[1], [
            { id: "bat", kind: "battery", shortLabel: "Bat", label: "Battery", valueText: "0%", percent: 0, state: "charging", charging: true, tooltip: "0% charging" }
        ]);
        compare(receivedMetrics.length, 1);
        compare(receivedMetrics[0].metrics[0].percent, 0);
        compare(poll.errorText, "");
    }

    function test_reopen_ignores_old_success_and_failure_and_closes_session() {
        tryVerify(function () {
            return requests.length === 1;
        });
        poll.active = false;
        compare(closedSessions, ["dev-1"]);

        poll.generation++;
        poll.active = true;
        tryVerify(function () {
            return requests.length === 2;
        });
        poll.finish(requests[0], [{ id: "bat", percent: 72 }]);
        poll.finish(requests[0], null);
        wait(80);
        compare(requests.length, 2);
        compare(receivedMetrics.length, 0);
        compare(poll.errorText, "");

        poll.finish(requests[1], [{ id: "bat", percent: 49 }]);
        compare(receivedMetrics.length, 1);
        compare(receivedMetrics[0].metrics[0].percent, 49);

        poll.active = false;
        compare(closedSessions, ["dev-1", "dev-1"]);
        wait(60);
        compare(requests.length, 2);
    }

    function test_no_overlapping_duplicates_and_skips_active_operation_device() {
        poll.active = false;
        requests = [];
        closedSessions = [];
        poll.deviceIds = ["dev-out", "dev-in"];
        poll.operationActiveIds = { "dev-out": true };
        poll.generation++;
        poll.active = true;

        // Only dev-in should be polled while dev-out has an active operation
        tryVerify(function () {
            return requests.length === 1;
        });
        compare(requests[0].deviceId, "dev-in");

        // Waiting multiple intervals without finishing MUST NOT issue a duplicate request for dev-in
        wait(85);
        compare(requests.length, 1);

        // Skipping on BUSY clears pending without error banner
        poll.skip(requests[0]);
        compare(poll.errorText, "");

        // Clearing operationActiveIds lets both devices poll
        poll.operationActiveIds = ({});
        tryVerify(function () {
            return requests.length === 3;
        });
        const polledIds = [requests[1].deviceId, requests[2].deviceId].sort();
        compare(polledIds, ["dev-in", "dev-out"]);

        // Closing popup calls CloseSession for every open device
        poll.active = false;
        compare(closedSessions.slice().sort(), ["dev-in", "dev-out"]);
    }
}
