import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '../common/logger/Logger';

/**
 * 密码等凭据的存取。
 *
 * 用系统安全存储（asset）而不是 preferences：preferences 是明文文件，
 * 备份、日志、导出任意一条路径都会把它带出去；asset 由系统托管密钥，
 * 应用只拿得到一个引用标识。
 *
 * 别名规则固定为 `redis_easy.cred.<ref>`，让「配置里存 ref、安全存储里存密码」
 * 这两处永远能对上；改别名就等于让所有已保存的连接都变成无密码。
 */
const ALIAS_PREFIX: string = 'redis_easy.cred.';
const NOT_FOUND: number = 24000002;

const encoder: util.TextEncoder = new util.TextEncoder();

function aliasOf(ref: string): Uint8Array {
  return encoder.encodeInto(ALIAS_PREFIX + ref);
}

function decodeSecret(value: Uint8Array | undefined): string {
  if (value === undefined || value === null || value.length === 0) {
    return '';
  }
  return util.TextDecoder.create('utf-8').decodeToString(value);
}

/** 写入密码。空密码等价于删除，避免留下一条「存在但为空」的凭据。 */
export async function savePassword(ref: string, password: string): Promise<void> {
  if (ref.length === 0) {
    return;
  }
  await removePassword(ref);
  if (password.length === 0) {
    return;
  }
  const attrs: asset.AssetMap = new Map();
  attrs.set(asset.Tag.ALIAS, aliasOf(ref));
  attrs.set(asset.Tag.SECRET, encoder.encodeInto(password));
  // 首次解锁后可读：应用在后台被系统叫起来时也能完成重连，不必等用户再解锁一次
  attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
  try {
    await asset.add(attrs);
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    Logger.error('凭据写入失败：' + e.code.toString() + ' ' + e.message, 'data');
    throw err as Error;
  }
}

/**
 * 读取密码。
 *
 * 找不到一律返回空串而不是抛错：调用方（回填上次连接）没有「密码丢了」这种分支可走，
 * 它只关心能不能直接连上；把异常抛到界面只会变成一个用户看不懂的错误弹窗。
 */
export async function loadPassword(ref: string): Promise<string> {
  if (ref.length === 0) {
    return '';
  }
  const query: asset.AssetMap = new Map();
  query.set(asset.Tag.ALIAS, aliasOf(ref));
  query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
  try {
    const found: asset.AssetMap[] = await asset.query(query);
    if (found.length === 0) {
      return '';
    }
    const secret: Uint8Array | undefined = found[0].get(asset.Tag.SECRET) as Uint8Array | undefined;
    return decodeSecret(secret);
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    if (e.code !== NOT_FOUND) {
      Logger.warn('凭据读取失败：' + e.code.toString() + ' ' + e.message, 'data');
    }
    return '';
  }
}

/** 删除密码；不存在视为成功。 */
export async function removePassword(ref: string): Promise<void> {
  if (ref.length === 0) {
    return;
  }
  const query: asset.AssetMap = new Map();
  query.set(asset.Tag.ALIAS, aliasOf(ref));
  try {
    await asset.remove(query);
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    if (e.code !== NOT_FOUND) {
      Logger.warn('凭据删除失败：' + e.code.toString() + ' ' + e.message, 'data');
      throw err as Error;
    }
  }
}
