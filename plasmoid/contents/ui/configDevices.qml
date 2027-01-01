import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "ProxyUrl.js" as ProxyUrl
import "Recommendations.js" as Recommendations
import "SupportText.js" as Texts

KCM.SimpleKCM {
    id: root

    readonly property ShellTranslations translations: ShellTranslations {}
    property alias cfg_autoSwitchToActiveOutput: autoSwitch.checked
    property alias cfg_batteryPollIntervalSec: poll.value
    property alias cfg_confirmDisruptiveChanges: confirm.checked
    property alias cfg_showFirmwareBanner: banner.checked
    property alias cfg_checkFirmwareOnConnect: checkUpdates.checked
    property string cfg_networkProxy: ""
    property alias cfg_driverSuggestions: suggestions.checked
    property var cfg_hiddenDriverModels: []
    property string cfg_driverHelper: "paru"
    property int cfg_driverSuggestionReset: 0

    property bool supportCheckRequested: false
    property bool prepareBaseAfterCheck: false
    readonly property bool supportChecking: supportCheckRequested &&
        (backend.support.status === "checking" || backend.support.status === "starting")

    onSupportCheckingChanged: {
        if (!supportChecking && prepareBaseAfterCheck && supportCheckRequested) {
            // Wait for the snapshot to publish its records before planning the transaction.
            Qt.callLater(function () {
                if (root.visible && root.supportCheckRequested && !root.supportChecking && root.prepareBaseAfterCheck) {
                    root.prepareBaseAfterCheck = false;
                    if (!installation.busy) {
                        installation.prepare(null);
                    }
                }
            });
        }
    }

    onVisibleChanged: {
        if (!visible) {
            prepareBaseAfterCheck = false;
            supportCheckRequested = false;
        }
    }

    Loader {
        id: busLoader
        active: root.visible && root.supportCheckRequested
        sourceComponent: AudioBus {
            active: true
            devicePaths: []
        }
    }

    RecommendationSource {
        id: backend
        active: root.visible && root.supportCheckRequested
        bus: busLoader.item as AudioBus
        localDiscoveryEnabled: false
    }

    InstallController {
        id: installation
        source: backend
        active: backend.active
        preferredHelper: root.cfg_driverHelper
    }

    // Plasma reads cfg_* after saveConfig(). Keep incomplete edits out of KConfig.
    readonly property bool unsavedChanges: !proxy.problem && proxy.text.trim() !== cfg_networkProxy
    function saveConfig() {
        if (!proxy.problem) {
            cfg_networkProxy = proxy.text.trim();
        }
        proxy.revealed = false;
    }

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    component SupportButton: QQC2.Button {
        id: control
        Layout.minimumWidth: 0
        contentItem: QQC2.Label {
            text: control.text
            font: control.font
            color: control.palette.buttonText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
        }
    }

    Kirigami.FormLayout {
        wideMode: false

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Devices", "Устройства")
        }

        QQC2.SpinBox {
            id: poll
            objectName: "cfg-battery-poll-interval"
            Kirigami.FormData.label: root.tr("Metrics poll interval while popup is open:", "Опрос при открытом окне:")
            from: 5
            to: 120
            stepSize: 5
            editable: true
            textFromValue: function (value) {
                return value + " " + root.tr("s", "с");
            }
            valueFromText: function (text) {
                const parsed = parseInt(text, 10);
                return isNaN(parsed) ? poll.value : parsed;
            }
        }

        QQC2.CheckBox {
            id: autoSwitch
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-auto-switch-output"
            text: root.tr("Automatically select device matching active audio output", "Выбирать устройство по активному аудиовыходу")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            QQC2.CheckBox {
                id: confirm
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                objectName: "cfg-confirm-disruptive"
                text: root.tr("Warn before changes that may reconnect the device", "Предупреждать о возможном разрыве связи")
            }

            QQC2.Label {
                objectName: "cfg-confirm-disruptive-hint"
                Layout.fillWidth: true
                Layout.leftMargin: confirm.indicator.width + confirm.spacing
                text: root.tr(
                    "Applies only to optional local reconnect warnings; controls that require mandatory confirmation always prompt.",
                    "Обязательные подтверждения останутся включёнными."
                )
                font: Kirigami.Theme.smallFont
                opacity: 0.78
                wrapMode: Text.Wrap
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: Texts.t("support")
        }

        QQC2.CheckBox {
            id: suggestions
            objectName: "cfg-driver-suggestions"
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            checked: true
            text: Texts.t("showSuggestions")
            contentItem: QQC2.Label {
                text: suggestions.text
                font: suggestions.font
                leftPadding: suggestions.mirrored ? 0 : suggestions.indicator.width + suggestions.spacing
                rightPadding: suggestions.mirrored ? suggestions.indicator.width + suggestions.spacing : 0
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
            }
        }

        SupportButton {
            objectName: "cfg-restore-driver-suggestions"
            text: Texts.t("restoreSuggestions")
            onClicked: root.cfg_driverSuggestionReset++
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            visible: (root.cfg_hiddenDriverModels?.length ?? 0) > 0

            QQC2.Label {
                text: Texts.t("hidden")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            Repeater {
                model: root.cfg_hiddenDriverModels ?? []
                delegate: QQC2.Label {
                    required property string modelData
                    objectName: "cfg-hidden-driver-model"
                    text: Recommendations.model(modelData)?.displayName ?? modelData
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }

            SupportButton {
                objectName: "cfg-restore-hidden-driver-models"
                text: Texts.t("restore")
                onClicked: root.cfg_hiddenDriverModels = []
            }
        }

        SupportButton {
            objectName: "cfg-check-driver-support"
            text: root.supportChecking ? Texts.t("loading")
                : root.supportCheckRequested ? Texts.t("checkAgain") : Texts.t("baseOnly")
            enabled: !root.supportChecking && !installation.busy
            onClicked: {
                root.prepareBaseAfterCheck = true;
                if (root.supportCheckRequested) {
                    backend.support.reset();
                    installation.retry();
                } else {
                    root.supportCheckRequested = true;
                }
            }
        }

        DriverOffers {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            visible: root.supportCheckRequested && !root.supportChecking
            installer: installation
            settingsMode: true
            onHelperChosen: function (helper) {
                root.cfg_driverHelper = helper;
            }
        }

        SupportButton {
            text: Texts.t("requestSupport")
            onClicked: Qt.openUrlExternally("https://github.com/open-audioctl/daemon/issues/new")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Network and updates", "Сеть и обновления")
        }

        QQC2.CheckBox {
            id: checkUpdates
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-check-firmware-connect"
            text: root.tr("Check for updates automatically when a device connects", "Автоматически проверять обновления при подключении")
        }

        QQC2.CheckBox {
            id: banner
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-firmware-banner"
            text: root.tr("Available update banner", "Баннер доступных обновлений")
        }

        ColumnLayout {
            Kirigami.FormData.label: root.tr("Update proxy URL:", "Прокси для обновлений:")
            Kirigami.FormData.buddyFor: proxy
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 32
            Layout.minimumWidth: 0
            spacing: Kirigami.Units.smallSpacing

            Kirigami.ActionTextField {
                id: proxy
                objectName: "cfg-network-proxy"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.cfg_networkProxy
                placeholderText: "socks5h://127.0.0.1:1080"
                readonly property string problem: ProxyUrl.problem(text)
                readonly property bool hasCredentials: text.includes("@") || /^\s*\w+:\/\/[^:/\[\]]+:[^\d]/.test(text)
                property bool revealed: false
                echoMode: hasCredentials && !revealed ? TextInput.Password : TextInput.Normal
                passwordMaskDelay: 0
                onHasCredentialsChanged: revealed = false
                onVisibleChanged: if (!visible) revealed = false
                rightActions: [
                    Kirigami.Action {
                        objectName: "proxy-reveal"
                        visible: proxy.hasCredentials
                        icon.name: proxy.revealed ? "visibility-off" : "visibility-on"
                        text: proxy.revealed ? root.tr("Hide proxy URL", "Скрыть адрес прокси") : root.tr("Show proxy URL", "Показать адрес прокси")
                        onTriggered: proxy.revealed = !proxy.revealed
                    },
                    Kirigami.Action {
                        objectName: "proxy-clear"
                        visible: proxy.text.length > 0
                        icon.name: "edit-clear"
                        text: root.tr("Clear proxy", "Очистить поле прокси")
                        onTriggered: proxy.clear()
                    }
                ]
            }

            QQC2.Label {
                objectName: "cfg-network-proxy-scheme-warning"
                Layout.fillWidth: true
                visible: proxy.problem.length > 0
                text: proxy.problem === "scheme"
                    ? root.tr("Start the URL with http://, https://, socks5://, or socks5h://.", "Начните адрес с http://, https://, socks5:// или socks5h://.")
                    : proxy.problem === "credentials"
                        ? root.tr("Use 1–255 bytes for each part of the login. Encode special characters with % escapes.", "Укажите логин и пароль длиной от 1 до 255 байт каждый. Кодируйте специальные символы через %.")
                        : root.tr("Enter a valid host and a port from 1 to 65535 if specified.", "Укажите корректный адрес и порт от 1 до 65535, если он задан.")
                color: Kirigami.Theme.negativeTextColor
                wrapMode: Text.Wrap
            }

            QQC2.Label {
                Layout.fillWidth: true
                visible: !proxy.problem
                text: proxy.hasCredentials
                    ? root.tr("Credentials are stored in plain text. Use HTTPS for a secure connection to the proxy.", "Учётные данные хранятся открытым текстом. Для защищённого соединения с прокси используйте HTTPS.")
                    : "HTTP · HTTPS · SOCKS5 · SOCKS5h\n" + root.tr("Leave empty to use environment settings or connect directly.", "Оставьте поле пустым для настроек окружения или прямого подключения.")
                font: Kirigami.Theme.smallFont
                opacity: 0.8
                wrapMode: Text.Wrap
            }
        }
    }
}
