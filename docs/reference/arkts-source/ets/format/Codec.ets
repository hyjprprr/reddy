/**
 * 字节 ↔ 显示文本的编码适配层。
 *
 * 值查看视图需要 hex / ascii / base64 / utf-8 四种标准编码。这些是协议级
 * 标准，不该在应用里手搓位运算——官方 `@ohos.buffer` 与 `util` 已覆盖，
 * 行为经过系统测试，也不会在 ASCII 高字节、URL-safe base64 这些边界上
 * 自己发明语义。
 *
 * 代价：format 层同时被 Node 单测以同一份源码加载，而 Node 没有 @ohos.*。
 * 因此这里保持极薄——只做「调用官方 API」的一层壳，verify-format.mjs
 * 在测试副本里把它替换成 Node 的 Buffer / util 等价实现，两边行为一致。
 */
import buffer from '@ohos.buffer';
import { util } from '@kit.ArkTS';

/** 官方 hex 编码：每字节两位大写十六进制，无分隔符。 */
export function codecHex(bytes: Uint8Array): string {
  return buffer.from(bytes).toString('hex').toUpperCase();
}

/**
 * 官方 ASCII 解码。buffer 的 'ascii' 会把每个字节按 7 位 ASCII 处理，
 * 高位字节不做 UTF-8 组合——这正是字节查看视图需要的语义。
 */
export function codecAscii(bytes: Uint8Array): string {
  return buffer.from(bytes).toString('ascii');
}

/** 官方 UTF-8 解码，非法字节序列由系统解码器给替换符。 */
export function codecUtf8(bytes: Uint8Array): string {
  return util.TextDecoder.create('utf-8').decodeToString(bytes);
}

/** 官方 Base64 编码（标准字母表，带填充）。 */
export function codecBase64(bytes: Uint8Array): string {
  return new util.Base64Helper().encodeToStringSync(bytes, util.Type.BASIC);
}

/** 官方 Base64 解码；失败时抛错由调用方转 reason。 */
export function codecBase64Decode(text: string): Uint8Array {
  return new util.Base64Helper().decodeSync(text);
}
