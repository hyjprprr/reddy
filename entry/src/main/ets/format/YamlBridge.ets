/**
 * JSON → YAML 转换桥。
 *
 * 直接用 ohpm 中心仓的 `yaml@1.10.2`（snakeyaml 的 JS 移植）做序列化，避免在
 * 应用里手搓一份 YAML 1.2 子集。这里只把已有的严格解析树 JsonNode 转成普通
 * JS 对象再交给库；不解析用户输入的 YAML，因此不存在任意标签反序列化风险。
 */

import { stringify } from 'yaml';
import { JsonNode, J_OBJECT, J_ARRAY, J_STRING, J_NUMBER, J_BOOLEAN } from './JsonTree';

/** 把解析树转成 yaml.stringify 能吃的普通对象。null 保留为 null。 */
function toPlain(node: JsonNode): Object | null {
  if (node.kind === J_OBJECT) {
    const out: Record<string, Object> = {};
    for (let i: number = 0; i < node.children.length; i++) {
      const value: Object | null = toPlain(node.children[i]);
      out[node.keys[i]] = value as Object;
    }
    return out;
  }
  if (node.kind === J_ARRAY) {
    const out: Object[] = [];
    for (let i: number = 0; i < node.children.length; i++) {
      const value: Object | null = toPlain(node.children[i]);
      out.push(value as Object);
    }
    return out;
  }
  if (node.kind === J_STRING) {
    return node.text;
  }
  if (node.kind === J_NUMBER) {
    return Number(node.text);
  }
  if (node.kind === J_BOOLEAN) {
    return node.text === 'true';
  }
  return null;
}

/** 生成 YAML 文本；失败时返回空串，让调用方显示可读提示。 */
export function jsonNodeToYaml(root: JsonNode): string {
  try {
    return stringify(toPlain(root) as Object);
  } catch (err) {
    return '';
  }
}
