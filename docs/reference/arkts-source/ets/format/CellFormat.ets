import { F_ASCII, F_BASE64, F_BINARY, F_HEX, F_JSON, F_TEXT, F_UNICODE, F_YAML } from './FormatTypes';
import { parseJson, JsonParseResult } from './JsonTree';

/**
 * 表格单元格的展示辅助。
 *
 * 真正的多视图渲染在仓颉引擎的 `cell_format.cj` 中完成（`renderCellFormat`）；
 * 这里只保留渲染路径上按行同步用到的视图清单与摘要，避免每个单元格跨一次语言边界。
 */

/** 查看浮层固定的视图栏：和探测候选分开，任何值都能切过去看。 */
export const CELL_VIEWS: string[] = [
  F_TEXT, F_ASCII, F_BINARY, F_JSON, F_UNICODE, F_YAML, F_HEX, F_BASE64
];

export function cellViewLabel(id: string): string {
  if (id === F_TEXT) {
    return '文本';
  }
  if (id === F_ASCII) {
    return 'ASCII';
  }
  if (id === F_BINARY) {
    return '二进制';
  }
  if (id === F_JSON) {
    return 'JSON 视图';
  }
  if (id === F_UNICODE) {
    return 'Unicode';
  }
  if (id === F_YAML) {
    return 'YAML';
  }
  if (id === F_HEX) {
    return 'Hex';
  }
  if (id === F_BASE64) {
    return 'Base64';
  }
  return id;
}

/** 多行文本压成一行摘要，避免表格单元格被换行撑高。 */
function oneLine(text: string): string {
  return text.split('\n').join('\\n').split('\r').join('');
}

/** 值是否值得给「查看结构」入口：文本证据不足时也给，反正能看十六进制。 */
export function cellHasStructure(text: string): boolean {
  const head: string = text.trimStart();
  if (head.length === 0) {
    return false;
  }
  return head.charAt(0) === '{' || head.charAt(0) === '[' ||
    head.indexOf('":') > 0 || head.indexOf('):') > 0;
}

/** 摘要：结构化值显示类型和成员数，别把 300 字符 JSON 铺在表格里。 */
export function cellSummary(text: string): string {
  const head: string = text.trimStart();
  if (head.length === 0) {
    return '（空）';
  }
  if (head.charAt(0) === '{' || head.charAt(0) === '[') {
    const parsed: JsonParseResult = parseJson(text);
    if (parsed.ok) {
      return head.charAt(0) === '{'
        ? '{ ' + parsed.node.size().toString() + ' 个字段 }'
        : '[ ' + parsed.node.size().toString() + ' 项 ]';
    }
  }
  return oneLine(text);
}
