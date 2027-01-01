import QtQml
import "I18n.js" as I18n

QtObject {
    id: root

    // Debian 13 provides KI18n without the org.kde.ki18n QML module.
    readonly property var context: {
        const factory = Qt.createComponent("org.kde.ki18n", "KLocalizedQmlContext", Component.PreferSynchronous, root);
        return factory.status === Component.Ready ? factory.createObject(root, {translationDomain: I18n.TRANSLATION_DOMAIN}) : null;
    }

    function tr(enText, ruText) {
        return I18n.tr(function (domain, message) {
            return root.context?.i18nd(domain, message);
        }, enText, ruText);
    }

    function tr1(enTemplate, ruTemplate, arg1) {
        return I18n.tr1(function (domain, message, param1) {
            return root.context?.i18nd(domain, message, param1);
        }, enTemplate, ruTemplate, arg1);
    }
}
