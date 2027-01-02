package reddy_engine.i18n

import std.collection.HashMap
import reddy_engine.core.trimWhitespace

/**
 * 应用语言常量与解析、文案取值核心（纯逻辑，不依赖系统 API）。
 * 生效语言由宿主解析后通过 setLanguage 传入；系统语言字符串由宿主从 system locale 读取。
 */
public let LANG_SYSTEM: String = "system"
public let LANG_ZH_HANS: String = "zh-Hans"
public let LANG_ZH_HANT: String = "zh-Hant"
public let LANG_JA: String = "ja"
public let LANG_KO: String = "ko"
public let LANG_EN: String = "en"
public let LANG_FALLBACK: String = "en"
public let SUPPORTED_LANGUAGES: Array<String> = ["system", "zh-Hans", "zh-Hant", "ja", "ko", "en"]

/** 是否为显式可选语言（不含 system）。 */
public func isExplicitLanguage(value: String): Bool {
    return value == LANG_ZH_HANS || value == LANG_ZH_HANT || value == LANG_JA || value == LANG_KO || value == LANG_EN
}

/** 规范化 locale：去首尾空白、忽略大小写、`_` 转 `-`、去掉 `.UTF-8` 等编码后缀。 */
public func normalizeLocale(locale: String): String {
    let trimmed = trimWhitespace(locale)
    if (trimmed.size == 0) {
        return ""
    }
    let lower = trimmed.toAsciiLower()
    let parts = lower.split(".")
    let base = if (parts.size > 0) { parts[0] } else { lower }
    return base.replace("_", "-")
}

/** 将系统 locale 映射到受支持语言；未识别与空值回退英文。 */
public func mapSystemLocale(locale: String): String {
    let tag = normalizeLocale(locale)
    if (tag.size == 0) {
        return LANG_FALLBACK
    }
    let parts = tag.split("-")
    if (parts.size == 0) {
        return LANG_FALLBACK
    }
    let lang = parts[0]
    if (lang == "zh") {
        var hant = false
        var i: Int64 = 1
        while (i < parts.size) {
            let part = parts[i]
            if (part.startsWith("hant") || part == "tw" || part == "hk" || part == "mo") {
                hant = true
            }
            i += 1
        }
        return if (hant) { LANG_ZH_HANT } else { LANG_ZH_HANS }
    }
    if (lang == "ja") {
        return LANG_JA
    }
    if (lang == "ko") {
        return LANG_KO
    }
    if (lang == "en") {
        return LANG_EN
    }
    return LANG_FALLBACK
}

/**
 * 解析生效语言：显式语言直接采用；system、空值或非法值均按系统语言解析。
 * 该函数不读取设备 API，调用方负责按兜底链提供 systemLocale。
 */
public func resolveLanguage(setting: String, systemLocale: String): String {
    let value = trimWhitespace(setting)
    if (isExplicitLanguage(value)) {
        return value
    }
    return mapSystemLocale(systemLocale)
}

class I18nRuntime {
    var language: String = LANG_ZH_HANS
    let tables = HashMap<String, HashMap<String, String>>()

    func table(lang: String): HashMap<String, String> {
        match (this.tables.get(lang)) {
            case Some(table) => return table
            case None => ()
        }
        let built = buildCatalog(lang)
        this.tables[lang] = built
        return built
    }
}

let RUNTIME = I18nRuntime()

func buildCatalog(language: String): HashMap<String, String> {
    if (language == LANG_ZH_HANS) {
        return catalogZhHans()
    }
    if (language == LANG_ZH_HANT) {
        return catalogZhHant()
    }
    if (language == LANG_JA) {
        return catalogJa()
    }
    if (language == LANG_KO) {
        return catalogKo()
    }
    if (language == LANG_EN) {
        return catalogEn()
    }
    return HashMap<String, String>()
}

/** 设置当前生效语言；非法值回退英文，不抛异常。 */
public func setLanguage(language: String): Unit {
    let value = trimWhitespace(language)
    RUNTIME.language = if (isExplicitLanguage(value)) { value } else { LANG_FALLBACK }
}

public func currentLanguage(): String {
    return RUNTIME.language
}

func lookup(language: String, key: String): ?String {
    return RUNTIME.table(language).get(key)
}

/** 按指定语言取文案，缺失依次从当前语言回退英文，再缺失返回键名本身。 */
public func trIn(language: String, key: String): String {
    let lang = if (isExplicitLanguage(language)) { language } else { LANG_FALLBACK }
    match (lookup(lang, key)) {
        case Some(value) => return value
        case None => ()
    }
    if (lang != LANG_FALLBACK) {
        match (lookup(LANG_FALLBACK, key)) {
            case Some(value) => return value
            case None => ()
        }
    }
    return key
}

public func tr(key: String): String {
    return trIn(RUNTIME.language, key)
}

func formatTemplate(template: String, args: Array<String>): String {
    var out = template
    var i: Int64 = 0
    while (i < args.size) {
        out = out.replace("{" + i.toString() + "}", args[i])
        i += 1
    }
    return out
}

public func tfIn(language: String, key: String, args: Array<String>): String {
    return formatTemplate(trIn(language, key), args)
}

public func tf(key: String, args: Array<String>): String {
    return formatTemplate(tr(key), args)
}


/** 语言名称（母语自称，随目录跨语言一致）；system 返回当前界面语言的「跟随系统」。 */
public func languageName(language: String): String {
    if (language == LANG_ZH_HANS) {
        return tr("settings.language.zhHans")
    }
    if (language == LANG_ZH_HANT) {
        return tr("settings.language.zhHant")
    }
    if (language == LANG_JA) {
        return tr("settings.language.ja")
    }
    if (language == LANG_KO) {
        return tr("settings.language.ko")
    }
    if (language == LANG_EN) {
        return tr("settings.language.en")
    }
    return tr("settings.language.system")
}
