/**
 * 全局值浮层模型。
 *
 * 查看浮层与编辑浮层都属于整个应用，而不是第三栏的局部状态：它们必须能盖住
 * 顶栏、dock 与三栏分隔线，也要能从键页/值页的任意入口打开。把状态集中到一
 * 个 @Observed 对象里，交给根页面的 ValueOverlay 渲染，调用方只发请求，不持有
 * 浮层组件。
 */
import { FormatState, RichLine } from '../format/FormatTypes';
import { FormatReply, renderCellFormat } from '../format/FormatEngine';
import { nextRequestId } from '../cj/EngineAsync';
import { ValueProfile, profileValue } from '../format/ValueProfile';
import {
  EF_RAW, EditorFormatResult, formatForEdit, detectBaseFormat, serializeForSave,
  serializeForSaveStrict, BASE_COMPACT_JSON
} from '../format/EditorFormat';

export const OVERLAY_NONE: string = '';
export const OVERLAY_INSPECT: string = 'inspect';
export const OVERLAY_EDIT: string = 'edit';

/** 一次编辑请求。字段显式列出，避免把命令语义塞进动态对象。 */
export class ValueEditRequest {
  /** W_SET / W_ADD / W_UPDATE / W_REMOVE；空串表示整值覆盖。 */
  kind: string = '';
  title: string = '';
  key: string = '';
  field: string = '';
  value: string = '';
  lat: string = '';
  index: number = -1;
  rowId: string = '';
  needsField: boolean = false;
  needsIndex: boolean = false;
  needsLat: boolean = false;
  remove: boolean = false;
  structured: boolean = true;
  hint: string = '';
}

@Observed
export class ValueOverlayModel {
  visible: boolean = false;
  kind: string = OVERLAY_NONE;

  // ---- 查看浮层 ----
  inspectTitle: string = '';
  inspectRaw: string = '';
  inspectFormat: FormatState = new FormatState();
  inspectProfile: ValueProfile = new ValueProfile();
  inspectFolded: string[] = [];
  private inspectSeq: number = 0;

  // ---- 编辑浮层 ----
  editTitle: string = '';
  editKey: string = '';
  editKind: string = '';
  editField: string = '';
  editValue: string = '';
  editLat: string = '';
  editIndex: number = -1;
  editRowId: string = '';
  editOriginal: string = '';
  editDraft: string = '';
  editBase: string = BASE_COMPACT_JSON;
  editFormat: string = EF_RAW;
  editFormatHint: string = '';
  editNeedsField: boolean = false;
  editNeedsIndex: boolean = false;
  editNeedsLat: boolean = false;
  editRemove: boolean = false;
  editStructured: boolean = true;
  editHint: string = '';

  close(): void {
    this.visible = false;
    this.kind = OVERLAY_NONE;
  }

  // ---------------------------------------------------------------- 查看

  openInspect(title: string, raw: string): void {
    this.kind = OVERLAY_INSPECT;
    this.visible = true;
    this.inspectTitle = title;
    this.inspectRaw = raw;
    this.inspectProfile = profileValue(raw);
    this.inspectFolded = [];
    this.refreshInspect('', -1);
  }

  switchInspectFormat(id: string): void {
    this.inspectFolded = [];
    this.refreshInspect(id, this.inspectFormat.layer);
  }

  selectInspectLayer(layer: number): void {
    this.inspectFolded = [];
    this.refreshInspect('', layer);
  }

  private refreshInspect(format: string, layer: number): void {
    this.inspectSeq = this.inspectSeq + 1;
    const seq: number = this.inspectSeq;
    const requestId: string = nextRequestId('cell');
    renderCellFormat(requestId, this.inspectRaw, format, layer)
      .then((reply: FormatReply): void => {
        if (seq === this.inspectSeq && reply.ok) {
          this.inspectFormat = reply.state;
        }
      });
  }

  private isInspectFolded(path: string): boolean {
    return this.inspectFolded.indexOf(path) >= 0;
  }

  toggleInspectFold(path: string): void {
    if (this.isInspectFolded(path)) {
      this.inspectFolded = this.inspectFolded.filter((item: string) => item !== path);
    } else {
      this.inspectFolded = this.inspectFolded.concat([path]);
    }
  }

  inspectVisibleLines(): RichLine[] {
    return this.inspectFormat.lines.filter((line: RichLine) => {
      for (let i: number = 0; i < line.parents.length; i++) {
        if (this.isInspectFolded(line.parents[i])) {
          return false;
        }
      }
      return true;
    });
  }

  inspectFoldedAt(path: string): boolean {
    return this.isInspectFolded(path);
  }

  // ---------------------------------------------------------------- 编辑

  openEdit(req: ValueEditRequest): void {
    this.kind = OVERLAY_EDIT;
    this.visible = true;
    this.editTitle = req.title;
    this.editKey = req.key;
    this.editKind = req.kind;
    this.editField = req.field;
    this.editValue = req.value;
    this.editLat = req.lat;
    this.editIndex = req.index;
    this.editRowId = req.rowId;
    this.editOriginal = req.value;
    this.editDraft = req.value;
    this.editBase = detectBaseFormat(req.value);
    this.editFormat = EF_RAW;
    this.editFormatHint = '';
    this.editNeedsField = req.needsField;
    this.editNeedsIndex = req.needsIndex;
    this.editNeedsLat = req.needsLat;
    this.editRemove = req.remove;
    this.editStructured = req.structured;
    this.editHint = req.hint;
  }

  applyEditFormat(target: string): void {
    const source: string = target === EF_RAW ? this.editOriginal : this.editDraft;
    const result: EditorFormatResult = formatForEdit(source, target);
    this.editFormatHint = result.message;
    if (result.ok) {
      this.editDraft = result.text;
      this.editFormat = target;
    }
  }

  /**
   * 校验草稿能否按打开时的基线格式还原。格式化视图下若草稿解析失败，
   * 严格归一化会返回失败——此时拒绝保存，避免把 YAML 视图原样写进库。
   */
  canCommit(): boolean {
    if (this.editRemove) {
      return true;
    }
    const result: EditorFormatResult =
      serializeForSaveStrict(this.editDraft, this.editBase, this.editFormat);
    if (!result.ok) {
      this.editFormatHint = result.message;
      return false;
    }
    return true;
  }

  /** 保存时只提交纯文本，并按打开时探测的基线还原成原结构。 */
  commitText(): string {
    const result: EditorFormatResult =
      serializeForSaveStrict(this.editDraft, this.editBase, this.editFormat);
    return result.ok ? result.text : serializeForSave(this.editDraft, this.editBase);
  }
}
