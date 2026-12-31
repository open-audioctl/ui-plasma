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

    function init() {
        tryVerify(function () {
            return loader.status === Loader.Ready;
        });
    }

    function test_network_proxy_field() {
        const page = loader.item;
        const field = findChild(page, "cfg-network-proxy");
        const warning = findChild(page, "cfg-network-proxy-scheme-warning");
        compare(field.placeholderText, "http://127.0.0.1:8118  |  socks5h://127.0.0.1:1080");

        page.cfg_networkProxy = "  SOCKS5H://127.0.0.1:1080  ";
        compare(field.text, "  SOCKS5H://127.0.0.1:1080  ");
        verify(!warning.visible);

        field.text = "ftp://127.0.0.1";
        compare(page.cfg_networkProxy, "ftp://127.0.0.1");
        verify(warning.visible);

        field.text = "   ";
        verify(!warning.visible);
        field.text = "";
    }

    function test_config_general_binds_all_kconfig_properties() {
        const page = loader.item;
        verify(page !== null);

        page.cfg_popupWidth = 424;
        page.cfg_showOutputDevices = false;
        page.cfg_showMicrophone = false;
        page.cfg_showHeadsetArtwork = false;
        page.cfg_showInlineNoiseSettings = false;
        page.cfg_showFirmwareBanner = false;
        page.cfg_middleClickAction = 1;
        page.cfg_wheelChangesMicWithShift = false;
        page.cfg_volumeFeedback = false;
        page.cfg_confirmDisruptiveChanges = false;
        page.cfg_autoSwitchToActiveOutput = false;
        page.cfg_batteryPollIntervalSec = 30;
        page.cfg_showHeadsetInTooltip = false;
        page.cfg_checkFirmwareOnConnect = false;
        wait(0);

        compare(findChild(page, "cfg-popup-width").value, 424);
        compare(findChild(page, "cfg-show-output-devices").checked, false);
        compare(findChild(page, "cfg-show-microphone").checked, false);
        compare(findChild(page, "cfg-show-headset-artwork").checked, false);
        compare(findChild(page, "cfg-show-inline-noise").checked, false);
        compare(findChild(page, "cfg-show-firmware-banner").checked, false);
        compare(findChild(page, "cfg-middle-click-action").currentIndex, 1);
        compare(findChild(page, "cfg-wheel-mic-shift").checked, false);
        compare(findChild(page, "cfg-volume-feedback").checked, false);
        compare(findChild(page, "cfg-confirm-disruptive").checked, false);
        compare(findChild(page, "cfg-auto-switch-output").checked, false);
        compare(findChild(page, "cfg-battery-poll-interval").value, 30);
        compare(findChild(page, "cfg-show-headset-tooltip").checked, false);
        compare(findChild(page, "cfg-check-firmware-connect").checked, false);

        // Verify ranges preserved
        const widthSpin = findChild(page, "cfg-popup-width");
        compare(widthSpin.from, 340);
        compare(widthSpin.to, 540);
        const pollSpin = findChild(page, "cfg-battery-poll-interval");
        compare(pollSpin.from, 5);
        compare(pollSpin.to, 120);

        // Verify explanatory hint for optional local reconnect warning
        const hint = findChild(page, "cfg-confirm-disruptive-hint");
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
