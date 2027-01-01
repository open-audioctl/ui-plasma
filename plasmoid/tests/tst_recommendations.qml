import QtQuick
import QtTest
import "../contents/ui"
import "../contents/ui/Hid.js" as Hid
import "../contents/ui/Recommendations.js" as Rules

TestCase {
    id: testCase
    name: "DriverRecommendations"
    readonly property string receiver: "00001532:00000A61 1532 0a61 03 5-2.1"
    readonly property string receiverModel: "razer/hammerhead-v3-hyperspeed"

    Component {
        id: stateComponent
        SupportState { active: true }
    }

    function localState() {
        const state = createTemporaryObject(stateComponent, testCase);
        state.setStatus("absent", "");
        verify(state.acceptLocal(Hid.candidates(receiver), state.generation));
        compare(state.offers[0].modelId, receiverModel);
        return state;
    }

    function test_hid_requires_consistent_ancestors() {
        const rows = [receiver.replace(" 03 ", " 00 "), receiver.replace(" 03 ", " - "),
            receiver.replace(" 1532 ", " 9999 "), receiver.replace("0A61", "0A63"),
            receiver.replace("5-2.1", ""), receiver + " & invalid"];
        compare(Rules.suggest(Hid.candidates(rows.join("\n"))), []);
        compare(Rules.suggest(Hid.candidates(rows.concat(receiver, receiver).join("\n"))).length, 1);
        compare(Hid.candidates(receiver.repeat(1024)), []);
    }

    function test_later_survives_close_until_observed_disconnect() {
        const state = localState();
        state.defer(receiverModel);
        compare(state.offers, []);
        const old = state.generation;
        state.active = false;
        verify(!state.acceptLocal([], old));
        state.active = true;
        state.setStatus("absent", "");
        verify(!state.acceptLocal([], old));
        state.acceptLocal(Hid.candidates(receiver), state.generation);
        compare(state.offers, []);
        state.acceptLocal([], state.generation);
        state.acceptLocal(Hid.candidates(receiver), state.generation);
        compare(state.offers[0].modelId, receiverModel);
        state.hiddenIds = [receiverModel];
        state.defer(receiverModel);
        state.restore(receiverModel);
        compare(state.offers, []);
        state.hiddenIds = [];
        compare(state.offers.length, 1);
    }

    function test_authoritative_owner_replaces_local_until_restart() {
        const state = localState();
        const entry = Object.assign({}, state.records[0], {state: "bound", reason: "ready"});
        const snapshot = {schemaVersion: 1, ready: true, revision: 3, recommendations: [entry]};
        const first = state.generation;
        verify(state.acceptSnapshot(JSON.stringify(snapshot), first));
        verify(!state.acceptLocal([], first));
        verify(!state.acceptSnapshot(Object.assign({}, snapshot, {revision: 2, recommendations: []}), first));
        compare(state.records[0].state, "bound");
        state.reset();
        verify(!state.acceptSnapshot(snapshot, first));
        verify(state.acceptSnapshot({schemaVersion: 1, ready: false, revision: 0, recommendations: []}, state.generation));
        compare(state.status, "starting");
        const conflict = Object.assign({}, entry, {driverId: "unlisted"});
        verify(state.acceptSnapshot(Object.assign({}, snapshot, {revision: 1, recommendations: [conflict]}), state.generation));
        compare(state.status, "ready");
        compare(state.records, []);
    }
}
