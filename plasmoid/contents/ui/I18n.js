.pragma library

// Shell-only UI localization helper using KDE i18nd (explicit domain, zero missing-domain warnings),
// with Russian/English fallback when no compiled translation catalog is installed.
// Device names, controls, notices, and section labels always come localized from the daemon.

const TRANSLATION_DOMAIN = "plasma_applet_io.github.open_audioctl.plasma";

function isRussianLocale() {
    const name = String(Qt.locale().name || "").toLowerCase();
    return name === "ru" || name.startsWith("ru_") || name.startsWith("ru-");
}

function tr(i18ndFn, enText, ruText) {
    if (typeof i18ndFn === "function") {
        const translated = i18ndFn(TRANSLATION_DOMAIN, enText);
        if (translated && translated !== enText) {
            return translated;
        }
    }
    return (ruText && isRussianLocale()) ? ruText : enText;
}

function tr1(i18ndFn, enTemplate, ruTemplate, arg1) {
    if (typeof i18ndFn === "function") {
        const translated = i18ndFn(TRANSLATION_DOMAIN, enTemplate, arg1);
        const enFilled = enTemplate.replace("%1", String(arg1));
        if (translated && translated !== enFilled) {
            return translated;
        }
    }
    const base = (ruTemplate && isRussianLocale()) ? ruTemplate : enTemplate;
    return base.replace("%1", String(arg1));
}

function sessionLocaleTag() {
    const name = String(Qt.locale().name || "").trim();
    if (!name || name === "C" || name === "POSIX") {
        return "en";
    }
    return name;
}
