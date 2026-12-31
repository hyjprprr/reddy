package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_engine.{Subscription, parseSubscriptions, serializeSubscriptions}
import reddy_engine.format.base64Encode
import reddy_engine.text.utf8Encode

/*
 * 订阅意图按连接持久化。
 *
 * 连接标识用 profileIdentity（名称 + 地址 + 库），base64 后作为 Preferences
 * 的 key，避免 0x1F / 斜杠等字符写坏 XML。真正的订阅集合序列化沿用
 * engine 的 serializeSubscriptions，保证可回滚且与旧逻辑同源。
 */

let SUB_INTENT_STORE: String = "redis_easy_pubsub"
let SUB_INTENT_PREFIX: String = "subs."

func subscriptionStoreKey(profile: ConnProfile): String {
    let encoded = base64Encode(utf8Encode(profileIdentity(profile)), true)
    return SUB_INTENT_PREFIX + encoded.replace("+", "-").replace("/", "_").replace("=", "")
}

func loadSubscriptionsForKey(key: String): ArrayList<Subscription> {
    let out = ArrayList<Subscription>()
    if (key.size == 0) {
        return out
    }
    for (item in parseSubscriptions(readPreference(SUB_INTENT_STORE, key))) {
        out.add(item)
    }
    return out
}

func saveSubscriptionsForKey(key: String, items: Array<Subscription>): Unit {
    if (key.size == 0) {
        return
    }
    writePreference(SUB_INTENT_STORE, key, serializeSubscriptions(items))
}
