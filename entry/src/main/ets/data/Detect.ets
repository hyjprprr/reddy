/**
 * 逻辑类型的判定规则。
 *
 * Redis 只有五种底层类型，界面却要呈现十种形态：bitmap 与 HyperLogLog 都是 string，
 * geo 是 zset。判定必须保守——把普通字符串误判成位图，用户看到的是一屏乱码方块，
 * 这比「没自动识别、需要手动切换」糟糕得多。因此每条规则都只认明确的证据：
 * HLL 认 `HYLL` 魔数，geo 认 geohash 分数落在有效经纬度范围内，bitmap 认控制字节
 * 或非法 UTF-8 序列（仅高位字节不算，合法中文不能被误伤）。
 */

import { hasInvalidUtf8 } from '../common/utils/Utf8Text';

const HLL_MAGIC: string = 'HYLL';

/** HyperLogLog 的头部固定为 `HYLL`，这是 Redis 的实现细节，但也是唯一可靠的信号。 */
export function isHllHead(bytes: Uint8Array): boolean {
  if (bytes.length < 4) {
    return false;
  }
  for (let i: number = 0; i < 4; i++) {
    if (bytes[i] !== HLL_MAGIC.charCodeAt(i)) {
      return false;
    }
  }
  return true;
}

/**
 * 是否像二进制。
 *
 * 两类证据：① 文本里几乎不会出现的控制字节（制表、换行、回车放行，
 * 高位字节放行，因为可能是 UTF-8 中文）；② 非法 UTF-8 序列。
 * 后者必须查——SETBIT 写出的位图常是 0xDB 0x6D 这类高位字节组合，
 * 单看字节值全是「可放行」范围，但拼不成合法 UTF-8，按文本解码就是乱码。
 * 含 NUL 一定不是文本。
 */
export function looksBinary(bytes: Uint8Array): boolean {
  if (bytes.length === 0) {
    return false;
  }
  for (let i: number = 0; i < bytes.length; i++) {
    const b: number = bytes[i];
    if (b === 0 || (b < 9) || (b > 13 && b < 32) || b === 127) {
      return true;
    }
  }
  return hasInvalidUtf8(bytes);
}

const GEO_LAT_MIN: number = -85.05112878;
const GEO_LAT_MAX: number = 85.05112878;
const GEO_LON_MIN: number = -180;
const GEO_LON_MAX: number = 180;
const GEO_BITS: number = 26;
const GEO_MAX_SCORE: number = 4503599627370496; // 2^52

export class GeoPoint {
  lon: number = 0;
  lat: number = 0;
  ok: boolean = false;
}

/**
 * 把 Redis 的 geohash 分值还原成经纬度。
 *
 * 分值是一个 52 位整数，由纬度、经度的 26 位交错而成。注意交错顺序：
 * Redis 的 `geohashEncode` 调用的是 `interleave64(lat_offset, long_offset)`，
 * 因此**偶数位是纬度、奇数位是经度**。反过来解会得到一组「看起来也合法」的坐标，
 * 但落在完全错误的位置——这类错误不会报错，只会静默指向错误的地方。
 *
 * 这里不能用 `>>`：JS 的位运算只有 32 位，52 位会被截断，必须用除法取位。
 */
export function decodeGeoScore(score: number): GeoPoint {
  const point: GeoPoint = new GeoPoint();
  if (!Number.isFinite(score) || score < 0 || score > GEO_MAX_SCORE) {
    return point;
  }
  const whole: number = Math.floor(score);
  let lonBits: number = 0;
  let latBits: number = 0;
  for (let i: number = 0; i < GEO_BITS; i++) {
    const latBit: number = Math.floor(whole / Math.pow(2, i * 2)) % 2;
    const lonBit: number = Math.floor(whole / Math.pow(2, i * 2 + 1)) % 2;
    latBits += latBit * Math.pow(2, i);
    lonBits += lonBit * Math.pow(2, i);
  }
  const cells: number = Math.pow(2, GEO_BITS);
  point.lon = GEO_LON_MIN + (lonBits + 0.5) / cells * (GEO_LON_MAX - GEO_LON_MIN);
  point.lat = GEO_LAT_MIN + (latBits + 0.5) / cells * (GEO_LAT_MAX - GEO_LAT_MIN);
  point.ok = true;
  return point;
}

/**
 * 分值是否像一个 geohash。
 *
 * 这不是证明，只是「值得自动按 geo 展示」的阈值：整数、在 52 位范围内、
 * 还原出的经纬度落在合法区间。普通 zset 的整数分值（如 100、2000）同样会命中 0,0 附近，
 * 因此调用方仍需允许用户手动切回 zset 视图——自动判定错误时要有退路。
 */
export function looksLikeGeoScore(score: number): boolean {
  if (!Number.isInteger(score) || score <= 0 || score > GEO_MAX_SCORE) {
    return false;
  }
  const point: GeoPoint = decodeGeoScore(score);
  return point.ok && point.lat >= GEO_LAT_MIN && point.lat <= GEO_LAT_MAX &&
    point.lon >= GEO_LON_MIN && point.lon <= GEO_LON_MAX;
}

/** 经纬度格式化为 6 位小数：Redis GEO 本身只有厘米级精度，再多位是假精确。 */
export function formatCoord(value: number): string {
  return value.toFixed(6);
}
