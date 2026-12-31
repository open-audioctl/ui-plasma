import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    readonly property ShellTranslations translations: ShellTranslations {}

    property alias cfg_popupWidth: popupWidthSpin.value
    property alias cfg_showOutputDevices: showOutputDevicesCheck.checked
    property alias cfg_showMicrophone: showMicrophoneCheck.checked
    property alias cfg_showHeadsetArtwork: showHeadsetArtworkCheck.checked
    property alias cfg_showInlineNoiseSettings: showInlineNoiseSettingsCheck.checked
    property alias cfg_showFirmwareBanner: showFirmwareBannerCheck.checked
    property int cfg_middleClickAction: 0
    property alias cfg_wheelChangesMicWithShift: wheelChangesMicCheck.checked
    property alias cfg_volumeFeedback: volumeFeedbackCheck.checked
    property alias cfg_confirmDisruptiveChanges: confirmDisruptiveCheck.checked
    property alias cfg_autoSwitchToActiveOutput: autoSwitchCheck.checked
    property alias cfg_batteryPollIntervalSec: batteryPollSpin.value
    property alias cfg_showHeadsetInTooltip: showHeadsetInTooltipCheck.checked
    property alias cfg_checkFirmwareOnConnect: checkFirmwareOnConnectCheck.checked
    property alias cfg_networkProxy: networkProxyField.text

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Popup appearance", "Внешний вид окна")
        }

        QQC2.SpinBox {
            id: popupWidthSpin
            objectName: "cfg-popup-width"
            Kirigami.FormData.label: root.tr("Popup width:", "Ширина всплывающего окна:")
            from: 340
            to: 540
            stepSize: 16
            editable: true
            textFromValue: function (value) {
                return value + " px";
            }
            valueFromText: function (text) {
                const parsed = parseInt(text, 10);
                return isNaN(parsed) ? popupWidthSpin.value : parsed;
            }
        }

        QQC2.CheckBox {
            id: showOutputDevicesCheck
            objectName: "cfg-show-output-devices"
            Kirigami.FormData.label: root.tr("Sound tab:", "Вкладка «Звук»:")
            text: root.tr("One-click output device list", "Быстрый список устройств вывода (в 1 клик)")
        }

        QQC2.CheckBox {
            id: showMicrophoneCheck
            objectName: "cfg-show-microphone"
            text: root.tr("Compact microphone slider", "Компактный регулятор микрофона")
        }

        QQC2.CheckBox {
            id: showHeadsetArtworkCheck
            objectName: "cfg-show-headset-artwork"
            text: root.tr("Device artwork", "Изображения аудиоустройств")
        }

        QQC2.CheckBox {
            id: showInlineNoiseSettingsCheck
            objectName: "cfg-show-inline-noise"
            text: root.tr("Additional quick controls below primary switch", "Дополнительные быстрые настройки под основным переключателем")
        }

        QQC2.CheckBox {
            id: showFirmwareBannerCheck
            objectName: "cfg-show-firmware-banner"
            text: root.tr("Available update banner", "Баннер доступных обновлений")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Controls and tray icon", "Управление и значок в трее")
        }

        QQC2.ComboBox {
            id: middleClickCombo
            objectName: "cfg-middle-click-action"
            Kirigami.FormData.label: root.tr("Middle click on tray icon:", "Средняя кнопка по значку:")
            model: [
                root.tr("Mute / unmute output", "Вкл./выкл. звук вывода"),
                root.tr("Cycle primary device mode", "Переключить основной режим устройства"),
                root.tr("Mute / unmute microphone", "Вкл./выкл. микрофон")
            ]
            currentIndex: root.cfg_middleClickAction
            onActivated: function (index) {
                root.cfg_middleClickAction = index;
            }
        }

        QQC2.CheckBox {
            id: wheelChangesMicCheck
            objectName: "cfg-wheel-mic-shift"
            Kirigami.FormData.label: root.tr("Mouse wheel:", "Колесо мыши:")
            text: root.tr("Shift + wheel adjusts microphone", "Shift + колесо регулирует микрофон")
        }

        QQC2.CheckBox {
            id: volumeFeedbackCheck
            objectName: "cfg-volume-feedback"
            text: root.tr("Volume feedback sound", "Звуковой отклик при изменении громкости")
        }

        ColumnLayout {
            Kirigami.FormData.label: root.tr("Safety:", "Безопасность:")
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing / 2

            QQC2.CheckBox {
                id: confirmDisruptiveCheck
                objectName: "cfg-confirm-disruptive"
                text: root.tr("Warn before changes that may reconnect the device", "Предупреждать о возможном разрыве связи")
            }

            QQC2.Label {
                objectName: "cfg-confirm-disruptive-hint"
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                text: root.tr(
                    "Applies only to optional local reconnect warnings; controls that require mandatory confirmation always prompt.",
                    "Относится только к дополнительному локальному предупреждению о переподключении без обязательного подтверждения."
                )
                font: Kirigami.Theme.smallFont
                opacity: 0.72
                wrapMode: Text.WordWrap
            }
        }

        QQC2.CheckBox {
            id: autoSwitchCheck
            objectName: "cfg-auto-switch-output"
            text: root.tr("Automatically select device matching active audio output", "Автоматически выбирать устройство по активному выходу звука")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Monitoring and tooltip", "Мониторинг и подсказка")
        }

        QQC2.SpinBox {
            id: batteryPollSpin
            objectName: "cfg-battery-poll-interval"
            Kirigami.FormData.label: root.tr("Metrics poll interval while popup is open:", "Опрос показателей при открытом окне:")
            from: 5
            to: 120
            stepSize: 5
            editable: true
            textFromValue: function (value) {
                return value + " " + root.tr("s", "с");
            }
            valueFromText: function (text) {
                const parsed = parseInt(text, 10);
                return isNaN(parsed) ? batteryPollSpin.value : parsed;
            }
        }

        QQC2.CheckBox {
            id: showHeadsetInTooltipCheck
            objectName: "cfg-show-headset-tooltip"
            Kirigami.FormData.label: root.tr("Tooltip:", "Всплывающая подсказка:")
            text: root.tr("Show device metrics and status", "Показывать показатели и состояние устройства")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Network and updates", "Сеть и обновления")
        }

        QQC2.CheckBox {
            id: checkFirmwareOnConnectCheck
            objectName: "cfg-check-firmware-connect"
            Kirigami.FormData.label: root.tr("Updates:", "Обновления:")
            text: root.tr("Check for updates automatically when a device connects", "Автоматически проверять обновления при подключении")
        }

        QQC2.TextField {
            id: networkProxyField
            objectName: "cfg-network-proxy"
            Kirigami.FormData.label: root.tr("Update proxy URL:", "Прокси для обновлений:")
            placeholderText: "http://127.0.0.1:8118  |  socks5h://127.0.0.1:1080"
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            text: root.tr(
                "open-audioctld and its drivers use this optional HTTP, HTTPS, or SOCKS5 proxy to check for and download firmware updates. Leave empty to use system proxy environment variables or connect directly.",
                "open-audioctld и его драйверы используют этот необязательный прокси HTTP, HTTPS или SOCKS5 для проверки и загрузки обновлений прошивки. Оставьте поле пустым, чтобы использовать системные переменные окружения прокси или подключаться напрямую."
            )
            font: Kirigami.Theme.smallFont
            opacity: 0.72
            wrapMode: Text.WordWrap
        }

        QQC2.Label {
            objectName: "cfg-network-proxy-scheme-warning"
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            visible: {
                const url = networkProxyField.text.trim();
                return url.length > 0 && !/^(https?|socks5h?):\/\//i.test(url);
            }
            text: root.tr(
                "Start the URL with http://, https://, socks5://, or socks5h://.",
                "Начните адрес с http://, https://, socks5:// или socks5h://."
            )
            font: Kirigami.Theme.smallFont
            color: Kirigami.Theme.neutralTextColor
            wrapMode: Text.WordWrap
        }
    }
}
