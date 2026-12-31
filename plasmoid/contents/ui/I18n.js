.pragma library
.import "Translations.js" as Translations

// Device names, controls, notices, and section labels come localized from the daemon.
const TRANSLATION_DOMAIN = "plasma_applet_io.github.open_audioctl.plasma";

function localeFallbackChain(rawName) {
    const parts = String(rawName || "").trim().split(/[.@]/)[0].split(/[-_]/);
    const language = parts[0].toLowerCase();
    if (!/^[a-z]{2,3}$/.test(language)) {
        return ["en"];
    }

    const normalized = [language];
    for (let i = 1; i < parts.length; i++) {
        const part = parts[i];
        if (/^[a-z]{4}$/i.test(part)) {
            normalized.push(part[0].toUpperCase() + part.slice(1).toLowerCase());
        } else if (/^(?:[a-z]{2}|\d{3})$/i.test(part)) {
            normalized.push(part.toUpperCase());
        }
    }

    const chain = [];
    while (normalized.length > 1) {
        chain.push(normalized.join("-"));
        normalized.pop();
    }
    chain.push(language);
    if (language !== "en") {
        chain.push("en");
    }
    return chain;
}

function fallbackText(enText, ruText) {
    const chain = localeFallbackChain(Qt.locale().name);
    for (const tag of chain) {
        const catalog = Translations.CATALOGS[tag];
        if (catalog && Object.prototype.hasOwnProperty.call(catalog, enText)) {
            return catalog[enText];
        }
        if (tag === "ru" && ruText) {
            return ruText;
        }
    }
    return enText;
}

function tr(i18ndFn, enText, ruText) {
    if (typeof i18ndFn === "function") {
        const translated = i18ndFn(TRANSLATION_DOMAIN, enText);
        if (translated && translated !== enText) {
            return translated;
        }
    }
    return fallbackText(enText, ruText);
}

function tr1(i18ndFn, enTemplate, ruTemplate, arg1) {
    const value = String(arg1);
    if (typeof i18ndFn === "function") {
        const translated = i18ndFn(TRANSLATION_DOMAIN, enTemplate, arg1);
        const enFilled = enTemplate.replace(/%1/g, () => value);
        if (translated && translated !== enFilled && translated !== enTemplate) {
            return translated;
        }
    }
    return fallbackText(enTemplate, ruTemplate).replace(/%1/g, () => value);
}

function sessionLocaleTag() {
    return localeFallbackChain(Qt.locale().name)[0];
}
