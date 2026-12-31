import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: typeof i18nd === "function" ? i18nd("plasma_applet_io.github.open_audioctl.plasma", "General") : "Общие"
        icon: "configure"
        source: "configGeneral.qml"
    }
}
