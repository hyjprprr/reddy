/**
 * 视图偏好记忆（纯逻辑部分）。
 *
 * 规则：**精确键优先，其次最长前缀**。用户把 `cache:page:home` 设成十六进制后，
 * 只影响这一个键；把 `cache:page:` 设为十六进制，才影响整组键。
 * 两条规则不能反过来——前缀应当只在该键没有单独选择时兜底，
 * 否则用户永远改不掉组内某个键。
 *
 * 上限 200 条：这是一个「顺手记住」的功能，不该无限增长吃掉存储。
 * 淘汰按插入顺序，最老的先走——偏好是最近用到的才有价值。
 */

import { parseJson, JsonParseResult, JsonNode, J_OBJECT } from './JsonTree';

const MAX_ENTRIES: number = 200;
const STORE_VERSION: number = 1;

export class ViewPreference {
  /** `key` 表示具体键，`prefix` 表示键前缀。 */
  scope: string = '';
  target: string = '';
  format: string = '';

  constructor(scope: string, target: string, format: string) {
    this.scope = scope;
    this.target = target;
    this.format = format;
  }
}

function escapeJson(text: string): string {
  let out: string = '';
  for (let i: number = 0; i < text.length; i++) {
    const ch: string = text.charAt(i);
    if (ch === '"') {
      out += '\\"';
    } else if (ch === '\\') {
      out += '\\\\';
    } else if (ch === '\n') {
      out += '\\n';
    } else if (ch === '\r') {
      out += '\\r';
    } else if (ch === '\t') {
      out += '\\t';
    } else if (text.charCodeAt(i) < 0x20) {
      const code: string = text.charCodeAt(i).toString(16);
      let padded: string = code;
      while (padded.length < 4) {
        padded = '0' + padded;
      }
      out += '\\u' + padded;
    } else {
      out += ch;
    }
  }
  return out;
}

export class ViewPreferences {
  private exact: Map<string, string> = new Map<string, string>();
  private prefixes: Map<string, string> = new Map<string, string>();

  /**
   * 解析某个键该用的视图；没有偏好时返回空串（由自动探测决定）。
   * 前缀匹配取最长的一条：`user:1001:` 比 `user:` 更具体。
   */
  resolve(key: string): string {
    const exact: string | undefined = this.exact.get(key);
    if (exact !== undefined) {
      return exact;
    }
    let best: string = '';
    let bestLength: number = -1;
    this.prefixes.forEach((format: string, prefix: string): void => {
      const bare: string = prefix.endsWith('*') ? prefix.substring(0, prefix.length - 1) : prefix;
      if (key.startsWith(bare) && bare.length > bestLength) {
        best = format;
        bestLength = prefix.length;
      }
    });
    return best;
  }

  rememberKey(key: string, format: string): void {
    this.write(this.exact, key, format);
  }

  /** `prefix` 传不带 `*` 的原始前缀，存储时统一补 `*` 以免与同名键冲突。 */
  rememberPrefix(prefix: string, format: string): void {
    const normalized: string = prefix.endsWith('*') ? prefix : prefix + '*';
    this.write(this.prefixes, normalized, format);
  }

  private write(store: Map<string, string>, target: string, format: string): void {
    if (format.length === 0) {
      store.delete(target);
      return;
    }
    // 重新插入以刷新淘汰顺序
    store.delete(target);
    store.set(target, format);
    while (store.size > MAX_ENTRIES) {
      let oldest: string = '';
      store.forEach((_format: string, target: string): void => {
        if (oldest.length === 0) {
          oldest = target;
        }
      });
      if (oldest.length === 0) {
        break;
      }
      store.delete(oldest);
    }
  }

  forgetKey(key: string): void {
    this.exact.delete(key);
  }

  entries(): ViewPreference[] {
    const out: ViewPreference[] = [];
    this.exact.forEach((format: string, key: string): void => {
      out.push(new ViewPreference('key', key, format));
    });
    this.prefixes.forEach((format: string, prefix: string): void => {
      out.push(new ViewPreference('prefix', prefix, format));
    });
    return out;
  }

  size(): number {
    return this.exact.size + this.prefixes.size;
  }

  toJson(): string {
    let exactPart: string = '';
    this.exact.forEach((format: string, key: string): void => {
      exactPart += (exactPart.length > 0 ? ',' : '') +
        '"' + escapeJson(key) + '":"' + escapeJson(format) + '"';
    });
    let prefixPart: string = '';
    this.prefixes.forEach((format: string, prefix: string): void => {
      prefixPart += (prefixPart.length > 0 ? ',' : '') +
        '"' + escapeJson(prefix) + '":"' + escapeJson(format) + '"';
    });
    return '{"version":' + STORE_VERSION.toString() + ',"exact":{' + exactPart +
      '},"prefix":{' + prefixPart + '}}';
  }

  /** 损坏的数据回退为空偏好：一个坏字段不该让用户连键都打不开。 */
  static fromJson(text: string): ViewPreferences {
    const prefs: ViewPreferences = new ViewPreferences();
    if (text.length === 0) {
      return prefs;
    }
    const parsed: JsonParseResult = parseJson(text);
    if (!parsed.ok || parsed.top !== J_OBJECT) {
      return prefs;
    }
    const root: JsonNode = parsed.node;
    for (let i: number = 0; i < root.keys.length; i++) {
      const key: string = root.keys[i];
      const child: JsonNode = root.children[i];
      if (key !== 'exact' && key !== 'prefix') {
        continue;
      }
      if (child.kind !== J_OBJECT) {
        continue;
      }
      for (let k: number = 0; k < child.keys.length; k++) {
        const target: string = child.keys[k];
        const value: JsonNode = child.children[k];
        if (value.kind !== 'string' || value.text.length === 0) {
          continue;
        }
        if (key === 'exact') {
          prefs.exact.set(target, value.text);
        } else {
          prefs.prefixes.set(target, value.text);
        }
      }
    }
    return prefs;
  }
}
