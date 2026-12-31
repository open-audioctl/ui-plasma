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
    property int cfg_middleClickAction: 0
    property alias cfg_wheelChangesMicWithShift: wheelChangesMicCheck.checked
    property alias cfg_volumeFeedback: volumeFeedbackCheck.checked
    property alias cfg_showHeadsetInTooltip: showHeadsetInTooltipCheck.checked

    function tr(enText, ruText) {
        return translations.tr(enText, ruText);
    }

    Kirigami.FormLayout {
        wideMode: false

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
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-output-devices"
            text: root.tr("One-click output device list", "Выбор устройства вывода в один клик")
        }

        QQC2.CheckBox {
            id: showMicrophoneCheck
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-microphone"
            text: root.tr("Compact microphone slider", "Компактный регулятор микрофона")
        }

        QQC2.CheckBox {
            id: showHeadsetArtworkCheck
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-headset-artwork"
            text: root.tr("Device artwork", "Изображения аудиоустройств")
        }

        QQC2.CheckBox {
            id: showInlineNoiseSettingsCheck
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-inline-noise"
            text: root.tr("Additional quick controls below primary switch", "Дополнительные настройки под переключателем")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: root.tr("Controls and tray icon", "Управление и значок в трее")
        }

        QQC2.ComboBox {
            id: middleClickCombo
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 32
            Layout.minimumWidth: 0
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
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-wheel-mic-shift"
            text: root.tr("Shift + wheel adjusts microphone", "Shift + колесо регулирует микрофон")
        }

        QQC2.CheckBox {
            id: volumeFeedbackCheck
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-volume-feedback"
            text: root.tr("Volume feedback sound", "Звуковой отклик при изменении громкости")
        }

        QQC2.CheckBox {
            id: showHeadsetInTooltipCheck
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            objectName: "cfg-show-headset-tooltip"
            text: root.tr("Show device metrics and status", "Показывать показатели и состояние устройства")
        }
    }
}
