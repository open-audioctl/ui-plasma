import org.kde.plasma.configuration
import "../ui/I18n.js" as I18n

ConfigModel {
    ConfigCategory {
        name: I18n.tr(null, "General", "Общие")
        icon: "configure"
        source: "configGeneral.qml"
    }
    ConfigCategory {
        name: I18n.tr(null, "Devices and network", "Устройства и сеть")
        icon: "preferences-desktop-sound"
        source: "configDevices.qml"
    }
}
