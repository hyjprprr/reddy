package ohos_app_cangjie_entry

import reddy_engine.format.ViewPreferences

/*
 * 值视图偏好持久化（对齐 ArkTS ViewPreferenceStore）：
 * 单独一个 preferences 文档 `redis_easy_view_prefs / view_prefs.v1`，与连接配置分开；
 * 清空连接配置不影响视图偏好，偏好损坏也回落空偏好不阻断打开键详情。
 */

let VIEW_PREF_STORE: String = "redis_easy_view_prefs"
let VIEW_PREF_KEY: String = "view_prefs.v1"

func loadViewPreferences(): ViewPreferences {
    return ViewPreferences.fromJson(readPreference(VIEW_PREF_STORE, VIEW_PREF_KEY))
}

func saveViewPreferences(prefs: ViewPreferences): Unit {
    writePreference(VIEW_PREF_STORE, VIEW_PREF_KEY, prefs.toJson())
}
