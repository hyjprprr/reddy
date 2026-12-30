package ohos_app_cangjie_entry

import std.collection.ArrayList
import reddy_logic.uicore.{uniqueCopyName, uniqueFolderCopyName}

/*
 * 连接档案层面的复制/排序/移动辅助（依赖 ConnProfile，位于本包）。
 * 命名与文件夹空壳规则来自 reddy_logic.uicore.conn_ops。
 */

/** 复制连接：属性全同、置顶（group=""）、名唯一 `<name>_Copy`，原对象不变。 */
func duplicateConnProfile(profile: ConnProfile, existingNames: ArrayList<String>): ConnProfile {
    let base = if (profile.name.size > 0) {
        profile.name
    } else {
        "${profile.host}:${profile.port}"
    }
    let name = uniqueCopyName(base, existingNames)
    return ConnProfile(name, profile.host, profile.port, profile.db, profile.password,
        group: "", topology: profile.topology, tlsEnabled: profile.tlsEnabled,
        masterName: profile.masterName, caPem: profile.caPem,
        credentialPending: profile.credentialPending)
}

/** 复制文件夹：仅返回空壳名，不复制其中的连接。 */
func duplicateFolderName(name: String, folders: ArrayList<String>): String {
    return uniqueFolderCopyName(name, folders)
}

/** 把 profiles 中下标 from 的项移动到下标 to（to 可为末尾 size），返回新列表。 */
func reorderConnProfileList(profiles: ArrayList<ConnProfile>, from: Int64, to: Int64): ArrayList<ConnProfile> {
    let next = ArrayList<ConnProfile>()
    let n = profiles.size
    if (from < 0 || from >= n) {
        for (item in profiles) {
            next.add(item)
        }
        return next
    }
    let target = if (to < 0) { 0 } else if (to > n) { n } else { to }
    var i: Int64 = 0
    while (i < n) {
        if (i == target) {
            next.add(profiles[from])
        }
        if (i != from) {
            next.add(profiles[i])
        }
        i += 1
    }
    if (target >= n) {
        next.add(profiles[from])
    }
    return next
}

/** 把 folders 中下标 from 的文件夹移动到下标 to，返回新列表。 */
func reorderFolderList(folders: ArrayList<String>, from: Int64, to: Int64): ArrayList<String> {
    let next = ArrayList<String>()
    let n = folders.size
    if (from < 0 || from >= n) {
        for (item in folders) {
            next.add(item)
        }
        return next
    }
    let moved = folders[from]
    let target = if (to < 0) { 0 } else if (to > n) { n } else { to }
    var i: Int64 = 0
    while (i < n) {
        if (i == target) {
            next.add(moved)
        }
        if (i != from) {
            next.add(folders[i])
        }
        i += 1
    }
    if (target >= n) {
        next.add(moved)
    }
    return next
}

/** 把连接移动到某文件夹（group 为空表示未分组/顶层）。 */
func moveConnProfileToGroup(profile: ConnProfile, group: String): Unit {
    profile.group = group
}
