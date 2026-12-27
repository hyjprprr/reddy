package reddy_engine.format

import std.collection.ArrayList

import reddy_engine.text.utf8Decode

/**
 * 字节与显示文本的编码适配层：hex / ASCII / UTF-8 / Base64 四种标准编码。
 *
 * ArkTS 侧这层是 `@ohos.buffer` / `util` 的薄壳；仓颉引擎侧不依赖平台 API，
 * 直接自实现同一套协议级标准，行为可在宿主单测逐条断言。
 */

let HEX_CHARS: Array<String> = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E", "F"]

/** 官方 hex 编码：每字节两位大写十六进制，无分隔符。 */
public func codecHex(bytes: Array<UInt8>): String {
    let sb = StringBuilder()
    for (b in bytes) {
        sb.append(HEX_CHARS[Int64(b >> 4)])
        sb.append(HEX_CHARS[Int64(b & 0xF)])
    }
    return sb.toString()
}

/**
 * ASCII 解码：每字节按 7 位 ASCII 处理，高位字节清零——
 * 这正是字节查看视图需要的语义。
 */
public func codecAscii(bytes: Array<UInt8>): String {
    let out = ArrayList<Rune>()
    for (b in bytes) {
        out.add(Rune(UInt32(Int64(b) & 0x7F)))
    }
    return String(out.toArray())
}

/** UTF-8 解码，非法字节序列给替换符。 */
public func codecUtf8(bytes: Array<UInt8>): String {
    return utf8Decode(bytes)
}

/** 标准 Base64 编码（标准字母表，带填充）。 */
public func codecBase64(bytes: Array<UInt8>): String {
    return base64Encode(bytes, true)
}

/**
 * 标准 Base64 解码；失败原因由 Base64Result.error 给出。
 * 对应 ArkTS 的 util.Base64Helper().decodeSync：官方解码器直通，
 * 不做 isBase64Text 的探测门槛（那是 Probe 判定用的，不是解码用的）。
 */
public func codecBase64Decode(text: String): Base64Result {
    return decodeBody(stripBase64Space(text), false)
}
