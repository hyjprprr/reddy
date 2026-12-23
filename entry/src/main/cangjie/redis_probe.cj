package ohos_app_cangjie_entry

import std.convert.*

/**
 * 端口文本解析：非法或越界返回 0，由调用方按「端口无效」处理。
 */
func parsePortText(text: String): UInt16 {
    try {
        return UInt16.parse(text.trimAscii())
    } catch (err: Exception) {
        return 0
    }
}
