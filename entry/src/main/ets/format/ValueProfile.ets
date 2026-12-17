import { cjValueProfileValue } from '../cj/CangjieBridge';

/**
 * 值编码 / 类型角标的展示模型。
 *
 * 判定规则在仓颉引擎的 `value_profile.cj` 中完成，这里只解析返回的 JSON；
 * 浮层打开时调用一次，不参与逐行渲染。
 */
export const ENC_UTF8: string = 'UTF-8';
export const ENC_BINARY: string = 'Binary';

export class ValueProfile {
  encoding: string = ENC_UTF8;
  type: string = '文本';
  typeKind: string = 'text';
  bytes: number = 0;
  note: string = '';
}

interface RawProfile {
  encoding: string;
  type: string;
  typeKind: string;
  bytes: number;
  note: string;
}

export function profileValue(text: string): ValueProfile {
  const result: ValueProfile = new ValueProfile();
  const raw: RawProfile = JSON.parse(cjValueProfileValue(text)) as RawProfile;
  result.encoding = raw.encoding;
  result.type = raw.type;
  result.typeKind = raw.typeKind;
  result.bytes = raw.bytes;
  result.note = raw.note;
  return result;
}

/** 角标合并文案：编码 · 类型，例如「UTF-8 · JSON」。 */
export function profileLabel(profile: ValueProfile): string {
  return profile.encoding + ' · ' + profile.type;
}
