package reddy_engine.test

import reddy_engine.i18n.*
import reddy_engine.logCategoryLabel
import std.unittest.*
import std.unittest.testmacro.*

@Test
func testLocaleNormalizationAndMapping(): Unit {
    @Expect(normalizeLocale("  ZH_Hans_CN.UTF-8 "), "zh-hans-cn")
    @Expect(mapSystemLocale("zh-Hans-CN"), LANG_ZH_HANS)
    @Expect(mapSystemLocale("ZH_hans_sg"), LANG_ZH_HANS)
    @Expect(mapSystemLocale("zh-Hant-TW"), LANG_ZH_HANT)
    @Expect(mapSystemLocale("zh-TW"), LANG_ZH_HANT)
    @Expect(mapSystemLocale("ZH_hant_hk"), LANG_ZH_HANT)
    @Expect(mapSystemLocale("zh-MO"), LANG_ZH_HANT)
    @Expect(mapSystemLocale("zh-CN"), LANG_ZH_HANS)
    @Expect(mapSystemLocale("zh"), LANG_ZH_HANS)
    @Expect(mapSystemLocale("ja-JP"), LANG_JA)
    @Expect(mapSystemLocale("ko_KR"), LANG_KO)
    @Expect(mapSystemLocale("en-US"), LANG_EN)
    @Expect(mapSystemLocale("fr-FR"), LANG_EN)
    @Expect(mapSystemLocale(""), LANG_EN)
}

@Test
func testResolveLanguageSetting(): Unit {
    @Expect(resolveLanguage("system", "ja-JP"), LANG_JA)
    @Expect(resolveLanguage("system", "zh-Hant-TW"), LANG_ZH_HANT)
    @Expect(resolveLanguage("ko", "en-US"), LANG_KO)
    @Expect(resolveLanguage("", "fr-FR"), LANG_EN)
    // 非法存储值按 system 处理
    @Expect(resolveLanguage("fr", "zh-Hant-HK"), LANG_ZH_HANT)
}

@Test
func testTranslateFallbackAndFormat(): Unit {
    setLanguage(LANG_ZH_HANS)
    @Expect(tr("settings.language.title"), "语言")
    setLanguage(LANG_JA)
    @Expect(currentLanguage(), LANG_JA)
    @Expect(tr("settings.language.title"), "言語")
    @Expect(tf("settings.language.following", ["日本語"]), "システムに従う · 日本語")
    // 缺失键回退键名本身，不抛异常
    @Expect(tr("no.such.key"), "no.such.key")
    @Expect(tf("no.such.key", ["x"]), "no.such.key")
    @Expect(trIn(LANG_KO, "settings.language.title"), "언어")
    @Expect(trIn(LANG_EN, "settings.language.title"), "Language")
    @Expect(trIn("fr", "settings.language.title"), "Language")
    // 非法语言设置回落英文
    setLanguage("fr")
    @Expect(currentLanguage(), LANG_EN)
    @Expect(tr("settings.language.title"), "Language")
    setLanguage(LANG_ZH_HANS)
    @Expect(currentLanguage(), LANG_ZH_HANS)
}


@Test
func testLogCategoryLabelFollowsLanguage(): Unit {
    setLanguage(LANG_ZH_HANS)
    @Expect(logCategoryLabel("conn"), "连接")
    @Expect(logCategoryLabel("data"), "存储")
    @Expect(logCategoryLabel("ui"), "界面")
    @Expect(logCategoryLabel("other"), "应用")
    setLanguage(LANG_EN)
    @Expect(logCategoryLabel("conn"), "Connection")
    @Expect(logCategoryLabel("data"), "Data")
    @Expect(logCategoryLabel("ui"), "UI")
    @Expect(logCategoryLabel("other"), "App")
    setLanguage(LANG_ZH_HANS)
}
