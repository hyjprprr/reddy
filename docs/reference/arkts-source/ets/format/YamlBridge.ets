/**
 * JSON ⇄ YAML 转换桥。
 *
 * 直接用 ohpm 中心仓的 `yaml@1.10.2`（snakeyaml 的 JS 移植）做双向转换，避免在
 * 应用里手搓一份 YAML 1.2 子集。两个方向都以「严格解析树 JsonNode」或普通 JS
 * 值为中介，不用库的 AST / 自定义 schema，因此不会执行 YAML 标签，也没有
 * 任意对象反序列化风险。
 */

import { parse, stringify } from 'yaml';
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

/**
 * YAML → JSON 文本。
 *
 * 先把 YAML 解析成普通 JS 值（core schema，不执行任何自定义标签），再用
 * JSON.stringify 输出缩进 JSON；调用方拿它走既有的严格 parseJson → JsonNode
 * 管线，和真正的 JSON 共用同一套树渲染 / 折叠 / 语义分色。
 *
 * 只有顶层是对象 / 数组才算「能格式化成 JSON」——YAML 标量（含空文档）返回
 * 空串，让视图保留自己的「无法按 JSON 展示」提示，而不是把 `"hello"` 当成树。
 */
export function yamlTextToJson(yaml: string): string {
  try {
    const value: Object = parse(yaml) as Object;
    if (value === null || typeof value !== 'object') {
      return '';
    }
    return JSON.stringify(value, null, 2);
  } catch (err) {
    return '';
  }
}
