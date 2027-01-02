package reddy_engine.test

import reddy_engine.*
import reddy_engine.i18n.tr
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*

func sessionList(): ArrayList<SettingValue> {
    return ArrayList<SettingValue>()
}

@Test
func testSettingsDefaultsComplete(): Unit {
    let defs = settingDefs()
    @Expect(defs.size, 17)
    @Expect(settingsDefaultValue(KEY_THEME), "system")
    @Expect(settingsDefaultValue(KEY_LANGUAGE), "system")
    @Expect(settingsDefaultValue(KEY_PROBE_BYTES), "4096")
    @Expect(settingsDefaultValue(KEY_VIEW_BYTES), "65536")
    @Expect(settingsDefaultValue(KEY_HARD_BYTES), "67108864")
    @Expect(settingsDefaultValue(KEY_REFRESH_INTERVAL), "0")
    @Expect(settingsDefaultValue(KEY_DANGER_CONFIRM), "always")
    @Expect(settingsDefaultValue("no.such.key"), "")
    @Expect(findDef("no.such.key").isNone(), true)
    @Expect(appearanceKeys().size, 4)
    @Expect(limitKeys().size, 3)
    let seen = ArrayList<String>()
    for (def in defs) {
        @Expect(def.scope == SCOPE_APP || def.scope == SCOPE_CONNECTION || def.scope == SCOPE_SESSION, true)
        @Expect(seen.contains(def.key), false)
        seen.add(def.key)
    }
}

@Test
func testSettingsThreeLayerResolution(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(resolveSettingValue(doc, KEY_THEME, "c1", session), "system")
    @Expect(applySettingUpdate(doc, KEY_THEME, "dark", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_THEME, "c1", session), "dark")
    @Expect(applySettingUpdate(doc, KEY_THEME, "light", "c1", session), true)
    @Expect(resolveSettingValue(doc, KEY_THEME, "c1", session), "light")
    @Expect(resolveSettingValue(doc, KEY_THEME, "c2", session), "dark")
    @Expect(followsApp(doc, KEY_THEME, "c1"), false)
    @Expect(followsApp(doc, KEY_THEME, "c2"), true)
    @Expect(applySettingUpdate(doc, KEY_THEME, "system", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_THEME, "c1", session), "light")
    @Expect(resolveSettingValue(doc, KEY_THEME, "c2", session), "system")
    clearSettingOverride(doc, KEY_THEME, "c1")
    @Expect(resolveSettingValue(doc, KEY_THEME, "c1", session), "system")
    @Expect(applySettingUpdate(doc, KEY_SESSION_EXEMPT, "true", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_SESSION_EXEMPT, "c1", session), "true")
    var inApp = false
    for (item in doc.app) {
        if (item.key == KEY_SESSION_EXEMPT) {
            inApp = true
        }
    }
    @Expect(inApp, false)
    let fresh = emptySettingsDocument()
    @Expect(resolveSettingValue(fresh, KEY_SESSION_EXEMPT, "c1", sessionList()), "false")
}

@Test
func testSettingsValidationKeepsOldValue(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(applySettingUpdate(doc, "no.key", "x", "", session), false)
    @Expect(applySettingUpdate(doc, KEY_THEME, "purple", "", session), false)
    @Expect(resolveSettingValue(doc, KEY_THEME, "", session), "system")
    @Expect(applySettingUpdate(doc, KEY_VIEW_BYTES, "abc", "", session), false)
    @Expect(applySettingUpdate(doc, KEY_PROBE_BYTES, "-1", "", session), false)
    @Expect(applySettingUpdate(doc, KEY_VIEW_BYTES, "100", "", session), false)
    @Expect(resolveSettingValue(doc, KEY_VIEW_BYTES, "", session), "65536")
    @Expect(applySettingUpdate(doc, KEY_VIEW_BYTES, "16384", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_VIEW_BYTES, "", session), "16384")
    @Expect(applySettingUpdate(doc, KEY_VIEW_BYTES, "8192", "c1", session), true)
    @Expect(resolveSettingValue(doc, KEY_VIEW_BYTES, "c1", session), "8192")
    @Expect(applySettingUpdate(doc, KEY_HARD_BYTES, "100", "c1", session), false)
    @Expect(resolveSettingValue(doc, KEY_HARD_BYTES, "c2", session), "67108864")
}

@Test
func testRefreshIntervalRules(): Unit {
    @Expect(REFRESH_PRESETS.size, 5)
    @Expect(REFRESH_PRESETS[0], 0)
    @Expect(REFRESH_PRESETS[4], 10)
    @Expect(REFRESH_MAX_SECONDS, 3600)
    @Expect(parseRefreshSeconds(""), 0)
    @Expect(parseRefreshSeconds("abc"), 0)
    @Expect(parseRefreshSeconds("-3"), 0)
    @Expect(parseRefreshSeconds("3601"), 0)
    @Expect(parseRefreshSeconds("1.5"), 0)
    @Expect(parseRefreshSeconds("45"), 45)
    @Expect(refreshLabel(0), "关闭")
    @Expect(refreshLabel(10), "10s")
    @Expect(refreshLabel(45), "45s")
    @Expect(isRefreshPreset(0), true)
    @Expect(isRefreshPreset(10), true)
    @Expect(isRefreshPreset(45), false)
    @Expect(countdownText(0, 0, false), tr("settings.countdown.manual"))
    @Expect(countdownText(5, 3, false), "3s")
    @Expect(countdownText(5, 3, true), tr("settings.countdown.paused"))
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(applySettingUpdate(doc, KEY_REFRESH_INTERVAL, "45", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_REFRESH_INTERVAL, "", session), "45")
    @Expect(applySettingUpdate(doc, KEY_REFRESH_INTERVAL, "9999", "", session), false)
    @Expect(resolveSettingValue(doc, KEY_REFRESH_INTERVAL, "", session), "45")
    @Expect(applySettingUpdate(doc, KEY_REFRESH_INTERVAL, "2.5", "", session), false)
    @Expect(applySettingUpdate(doc, KEY_REFRESH_INTERVAL, "0", "", session), true)
}

@Test
func testSettingsMigrationAndDamage(): Unit {
    let v1 = parseSettingsDocument("{\"theme.mode\":\"dark\",\"display.monoFont\":\"large\"}")
    @Expect(v1.damaged, false)
    @Expect(v1.doc.schemaVersion, 3)
    @Expect(resolveSettingValue(v1.doc, KEY_THEME, "", sessionList()), "dark")
    @Expect(resolveSettingValue(v1.doc, KEY_MONO_FONT, "", sessionList()), "large")
    let v2 = parseSettingsDocument("{\"schemaVersion\":2," + "\"app\":[{\"key\":\"theme.mode\",\"value\":\"light\"}]}")
    @Expect(v2.doc.schemaVersion, 3)
    @Expect(resolveSettingValue(v2.doc, KEY_THEME, "", sessionList()), "light")
    @Expect(v2.doc.connections.size, 0)
    let bad = parseSettingsDocument("{ broken json")
    @Expect(bad.damaged, true)
    @Expect(resolveSettingValue(bad.doc, KEY_THEME, "", sessionList()), "system")
    let future = parseSettingsDocument("{\"schemaVersion\":99,\"app\":[]}")
    @Expect(future.damaged, true)
    let empty = parseSettingsDocument("")
    @Expect(empty.damaged, false)
    let round = parseSettingsDocument(serializeSettings(v1.doc))
    @Expect(resolveSettingValue(round.doc, KEY_THEME, "", sessionList()), "dark")
    @Expect(serializeSettings(v1.doc).contains("session.confirmExempt"), false)
}

@Test
func testSettingsResetGroup(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(applySettingUpdate(doc, KEY_THEME, "dark", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_MONO_FONT, "large", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_DANGER_CONFIRM, "off", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_READ_ONLY, "true", "c1", session), true)
    resetSettingGroup(doc, appearanceKeys())
    @Expect(resolveSettingValue(doc, KEY_THEME, "", session), "system")
    @Expect(resolveSettingValue(doc, KEY_MONO_FONT, "", session), "medium")
    @Expect(resolveSettingValue(doc, KEY_DANGER_CONFIRM, "", session), "off")
    @Expect(resolveSettingValue(doc, KEY_READ_ONLY, "c1", session), "true")
}

@Test
func testSettingsSerializationRoundTrip(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(applySettingUpdate(doc, KEY_TIME_DISPLAY, "utc", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_READ_ONLY, "true", "c1", session), true)
    let text = serializeSettings(doc)
    @Expect(text.contains("\"schemaVersion\":3"), true)
    let parsed = parseSettingsDocument(text)
    @Expect(parsed.damaged, false)
    @Expect(resolveSettingValue(parsed.doc, KEY_TIME_DISPLAY, "", sessionList()), "utc")
    @Expect(resolveSettingValue(parsed.doc, KEY_READ_ONLY, "c1", sessionList()), "true")
}

@Test
func testLogLimitAndConsoleState(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(validateSetting(doc, KEY_LOG_LIMIT, "0", "", session).ok, false)
    @Expect(validateSetting(doc, KEY_LOG_LIMIT, "99999", "", session).ok, false)
    @Expect(validateSetting(doc, KEY_LOG_LIMIT, "800", "", session).ok, true)
    @Expect(applySettingUpdate(doc, KEY_LOG_LIMIT, "800", "", session), true)
    @Expect(parseLogLimit(resolveSettingValue(doc, KEY_LOG_LIMIT, "", session)), 800)
    @Expect(parseLogLimit("bad"), LOG_LIMIT_DEFAULT)
    @Expect(applySettingUpdate(doc, KEY_CONSOLE_HISTORY, "PING" + "\n" + "INFO", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_CONSOLE_SHORTCUTS, "v1|PING:2:1", "", session), true)
    let parsed = parseSettingsDocument(serializeSettings(doc))
    @Expect(parsed.damaged, false)
    @Expect(resolveSettingValue(parsed.doc, KEY_CONSOLE_HISTORY, "", sessionList()),
        "PING" + "\n" + "INFO")
    @Expect(resolveSettingValue(parsed.doc, KEY_CONSOLE_SHORTCUTS, "", sessionList()), "v1|PING:2:1")
}


@Test
func testLanguageSettingIsAppOnly(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(resolveSettingValue(doc, KEY_LANGUAGE, "", session), "system")
    @Expect(applySettingUpdate(doc, KEY_LANGUAGE, "en", "", session), true)
    @Expect(resolveSettingValue(doc, KEY_LANGUAGE, "c1", session), "en")
    // 写入时传入 connId 也只落到 app 层
    @Expect(applySettingUpdate(doc, KEY_LANGUAGE, "ja", "c1", session), true)
    @Expect(resolveSettingValue(doc, KEY_LANGUAGE, "", session), "ja")
    for (conn in doc.connections) {
        @Expect(conn.values.size, 0)
    }
    // 手工注入的连接级/会话级同名覆盖均被忽略
    let conn = ConnectionSettings("c1")
    conn.values.add(SettingValue(KEY_LANGUAGE, "ko"))
    doc.connections.add(conn)
    let sessionOverride = ArrayList<SettingValue>()
    sessionOverride.add(SettingValue(KEY_LANGUAGE, "en"))
    @Expect(resolveSettingValue(doc, KEY_LANGUAGE, "c1", sessionOverride), "ja")
    // 非法存储值回落默认 system
    let bad = emptySettingsDocument()
    bad.app.add(SettingValue(KEY_LANGUAGE, "fr"))
    @Expect(resolveSettingValue(bad, KEY_LANGUAGE, "", session), "system")
    // 校验拒绝不在允许范围的值
    @Expect(applySettingUpdate(doc, KEY_LANGUAGE, "fr", "", session), false)
}

@Test
func testResetAppearanceKeepsLanguage(): Unit {
    let doc = emptySettingsDocument()
    let session = sessionList()
    @Expect(appearanceKeys().contains(KEY_LANGUAGE), false)
    @Expect(applySettingUpdate(doc, KEY_THEME, "dark", "", session), true)
    @Expect(applySettingUpdate(doc, KEY_LANGUAGE, "zh-Hant", "", session), true)
    resetSettingGroup(doc, appearanceKeys())
    @Expect(resolveSettingValue(doc, KEY_THEME, "", session), "system")
    @Expect(resolveSettingValue(doc, KEY_LANGUAGE, "", session), "zh-Hant")
}

@Test
func testLegacySettingsWithoutLanguageDefaultSystem(): Unit {
    let doc = parseSettingsDocument("{\"schemaVersion\":3,\"app\":[{\"key\":\"theme.mode\",\"value\":\"dark\"}],\"connections\":[]}")
    @Expect(doc.damaged, false)
    @Expect(resolveSettingValue(doc.doc, KEY_LANGUAGE, "", sessionList()), "system")
    @Expect(serializeSettings(doc.doc).contains("display.language"), false)
}
