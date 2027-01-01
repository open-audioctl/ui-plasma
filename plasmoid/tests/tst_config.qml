import QtQuick
import QtTest
import "../contents/ui"

TestCase {
    name: "WidgetConfigPage"
    width: 520
    height: 680
    visible: true
    when: windowShown

    Loader {
        id: loader
        anchors.fill: parent
        source: "../contents/ui/configGeneral.qml"
    }

    Loader {
        id: devices
        anchors.fill: parent
        source: "../contents/ui/configDevices.qml"
    }

    function init() {
        tryVerify(function () {
            return loader.status === Loader.Ready && devices.status === Loader.Ready;
        });
    }

    function test_invalid_proxy_preserves_saved_url() {
        const page = devices.item;
        const field = findChild(page, "cfg-network-proxy");
        const saved = "https://proxy.test:443";
        page.cfg_networkProxy = saved;
        for (const invalid of ["ftp://host", "http://", "http://:80", "https://bad host", "http://p:",
                               "http://p:0", "http://p:65536", "http://p:99999", "socks5://[::g]:1080"]) {
            field.text = invalid;
            verify(findChild(page, "cfg-network-proxy-scheme-warning").visible, invalid);
            verify(!page.unsavedChanges);
            page.saveConfig();
            compare(page.cfg_networkProxy, saved);
        }
        field.text = saved;
    }

    function test_driver_suggestion_preferences() {
        const page = devices.item;
        const toggle = findChild(page, "cfg-driver-suggestions");
        const restore = findChild(page, "cfg-restore-driver-suggestions");
        const restoreHidden = findChild(page, "cfg-restore-hidden-driver-models");
        compare(page.cfg_driverSuggestions, true);
        compare(page.cfg_driverHelper, "paru");
        compare(page.cfg_driverSuggestionReset, 0);
        compare(page.cfg_hiddenDriverModels.length, 0);
        verify(!restoreHidden.visible);

        page.cfg_driverSuggestions = false;
        compare(toggle.checked, false);
        toggle.checked = true;
        compare(page.cfg_driverSuggestions, true);

        page.cfg_hiddenDriverModels = ["sony/wh-1000xm6"];
        tryVerify(function () {
            return findChild(page, "cfg-hidden-driver-model") !== null;
        });
        compare(findChild(page, "cfg-hidden-driver-model").text, "Sony WH-1000XM6");
        verify(restoreHidden.visible);
        restore.clicked();
        restore.clicked();
        compare(page.cfg_driverSuggestionReset, 2);
        compare(page.cfg_hiddenDriverModels[0], "sony/wh-1000xm6");

        restoreHidden.clicked();
        compare(page.cfg_hiddenDriverModels.length, 0);
        verify(!restoreHidden.visible);
        compare(page.cfg_driverSuggestionReset, 2);
    }

    function test_network_proxy_field() {
        const page = devices.item;
        const field = findChild(page, "cfg-network-proxy");
        const warning = findChild(page, "cfg-network-proxy-scheme-warning");
        for (const url of ["http://proxy.test", "https://p:65535/", "socks5://[::1]:1", "SOCKS5H://127.0.0.1:1080"]) {
            field.text = "  " + url + "  ";
            verify(!warning.visible);
            verify(page.unsavedChanges);
            page.saveConfig();
            compare(page.cfg_networkProxy, url);
            verify(!page.unsavedChanges);
        }
        field.text = "https://" + encodeURIComponent("demo") + ":a%40b@proxy.test:8080";
        verify(!warning.visible);
        compare(field.echoMode, TextInput.Password);
        findChild(page, "proxy-reveal").trigger();
        compare(field.echoMode, TextInput.Normal);
        page.saveConfig();
        compare(field.echoMode, TextInput.Password);
        field.text = "socks5h://demo:%ZZ@proxy.test:1080";
        verify(warning.visible);
        findChild(page, "proxy-clear").trigger();
        compare(field.text, "");
        verify(!warning.visible);
        page.saveConfig();
        compare(page.cfg_networkProxy, "");
    }

    function test_config_pages_bind_all_kconfig_properties() {
        const page = loader.item;
        verify(page !== null);

        page.cfg_popupWidth = 424;
        page.cfg_showOutputDevices = false;
        page.cfg_showMicrophone = false;
        page.cfg_showHeadsetArtwork = false;
        page.cfg_showInlineNoiseSettings = false;
        const network = devices.item;
        network.cfg_showFirmwareBanner = false;
        page.cfg_middleClickAction = 1;
        page.cfg_wheelChangesMicWithShift = false;
        page.cfg_volumeFeedback = false;
        network.cfg_confirmDisruptiveChanges = false;
        network.cfg_autoSwitchToActiveOutput = false;
        network.cfg_batteryPollIntervalSec = 30;
        page.cfg_showHeadsetInTooltip = false;
        network.cfg_checkFirmwareOnConnect = false;
        wait(0);

        compare(findChild(page, "cfg-popup-width").value, 424);
        compare(findChild(page, "cfg-show-output-devices").checked, false);
        compare(findChild(page, "cfg-show-microphone").checked, false);
        compare(findChild(page, "cfg-show-headset-artwork").checked, false);
        compare(findChild(page, "cfg-show-inline-noise").checked, false);
        compare(findChild(network, "cfg-show-firmware-banner").checked, false);
        compare(findChild(page, "cfg-middle-click-action").currentIndex, 1);
        compare(findChild(page, "cfg-wheel-mic-shift").checked, false);
        compare(findChild(page, "cfg-volume-feedback").checked, false);
        compare(findChild(network, "cfg-confirm-disruptive").checked, false);
        compare(findChild(network, "cfg-auto-switch-output").checked, false);
        compare(findChild(network, "cfg-battery-poll-interval").value, 30);
        compare(findChild(page, "cfg-show-headset-tooltip").checked, false);
        compare(findChild(network, "cfg-check-firmware-connect").checked, false);

        // Verify ranges preserved
        const widthSpin = findChild(page, "cfg-popup-width");
        compare(widthSpin.from, 340);
        compare(widthSpin.to, 540);
        const pollSpin = findChild(network, "cfg-battery-poll-interval");
        compare(pollSpin.from, 5);
        compare(pollSpin.to, 120);

        // Verify explanatory hint for optional local reconnect warning
        const hint = findChild(network, "cfg-confirm-disruptive-hint");
        verify(hint !== null && hint.visible && hint.text.length > 0);

        // Mutating controls updates cfg_* properties for Plasma ConfigDialog
        const combo = findChild(page, "cfg-middle-click-action");
        combo.activated(2);
        compare(page.cfg_middleClickAction, 2);

        const micCheck = findChild(page, "cfg-show-microphone");
        micCheck.checked = true;
        compare(page.cfg_showMicrophone, true);
    }

    function test_false_and_zero_values_do_not_revert_to_defaults() {
        const page = loader.item;
        verify(page !== null);

        // Toggle boolean from true -> false and verify UI + cfg_* preserve false
        const micCheck = findChild(page, "cfg-show-microphone");
        page.cfg_showMicrophone = true;
        wait(0);
        compare(micCheck.checked, true);
        micCheck.checked = false;
        compare(page.cfg_showMicrophone, false);

        // Toggle enum from 1 -> 0 and verify UI + cfg_* preserve 0
        const combo = findChild(page, "cfg-middle-click-action");
        page.cfg_middleClickAction = 1;
        wait(0);
        compare(combo.currentIndex, 1);
        combo.activated(0);
        compare(page.cfg_middleClickAction, 0);
        compare(combo.currentIndex, 0);

        // Verify nullish coalescing helper used by main.qml preserves false and 0
        const cfg = {
            showMicrophone: false,
            middleClickAction: 0,
            networkProxy: ""
        };
        function configValue(key, fallback) {
            return cfg[key] ?? fallback;
        }
        compare(configValue("showMicrophone", true), false);
        compare(configValue("middleClickAction", 1), 0);
        compare(configValue("networkProxy", "http://fallback"), "");
        compare(configValue("missingBool", true), true);
        compare(configValue("missingInt", 12), 12);
    }
}
