import org.kde.ki18n as KI18n
import "I18n.js" as I18n

KI18n.KLocalizedQmlContext {
    id: i18nContext

    translationDomain: I18n.TRANSLATION_DOMAIN

    function tr(enText, ruText) {
        return I18n.tr(function (domain, message) {
            return i18nContext.i18nd(domain, message);
        }, enText, ruText);
    }

    function tr1(enTemplate, ruTemplate, arg1) {
        return I18n.tr1(function (domain, message, param1) {
            return i18nContext.i18nd(domain, message, param1);
        }, enTemplate, ruTemplate, arg1);
    }
}
