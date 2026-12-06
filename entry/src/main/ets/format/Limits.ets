/**
 * 三级阈值与截断策略。
 *
 * 三个数字解决三种不同的问题，不能合并：
 * - **探测 4 KB**：判断类型只看头部，不值当为了识别一个 100 MB 的值先把它搬过来；
 * - **展示 64 KB**：一次渲染 64 KB 已经是几屏，再多用户也读不完，但内存与帧率会受影响；
 * - **硬上限 64 MB**：到这里是安全底线，超过就拒绝全量加载，只保留截断视图。
 *
 * 阈值集中在这个类里，设置页改的就是它的字段；散落在各处的 `65536` 迟早会互相打架。
 */

export function formatBytes(size: number): string {
  if (!Number.isFinite(size) || size < 0) {
    return '未知';
  }
  if (size < 1024) {
    return size.toString() + ' B';
  }
  if (size < 1024 * 1024) {
    const kb: number = size / 1024;
    return (kb < 10 ? kb.toFixed(1) : Math.round(kb).toString()) + ' KB';
  }
  const mb: number = size / (1024 * 1024);
  return (mb < 10 ? mb.toFixed(1) : Math.round(mb).toString()) + ' MB';
}

export class FormatLimits {
  /** 探测只读的头部字节数。 */
  probeBytes: number = 4096;
  /** 单次展示的字节上限。 */
  viewBytes: number = 64 * 1024;
  /** 全量加载的硬上限；超过即拒绝。 */
  hardBytes: number = 64 * 1024 * 1024;
  /** 解码链路最大层数。 */
  maxDecodeDepth: number = 3;
  /** 单层解码的输出上限，防解压炸弹。 */
  maxDecodeBytes: number = 16 * 1024 * 1024;

  static defaults(): FormatLimits {
    return new FormatLimits();
  }

  /** 阈值必须单调：探测 < 展示 ≤ 硬上限，否则「加载更多」会越过安全线。 */
  valid(): boolean {
    return this.probeBytes > 0 && this.probeBytes <= this.viewBytes &&
      this.viewBytes <= this.hardBytes && this.maxDecodeDepth >= 1;
  }
}

export class LoadPolicy {
  /** 是否允许「加载全部」。 */
  allowAll: boolean = true;
  /** 拒绝原因；允许时为空串。 */
  reason: string = '';
  /** 截断提示；未截断时为空串。 */
  hint: string = '';
}

/** 规格要求的提示语：`已截断，仅加载前 64 KB，共 460 KB`。 */
export function truncationHint(loaded: number, total: number): string {
  return '已截断，仅加载前 ' + formatBytes(loaded) + '，共 ' + formatBytes(total);
}

export function planLoad(total: number, limits: FormatLimits): LoadPolicy {
  const policy: LoadPolicy = new LoadPolicy();
  if (total > limits.hardBytes) {
    policy.allowAll = false;
    policy.reason = '值体积 ' + formatBytes(total) + ' 超过安全上限 ' +
      formatBytes(limits.hardBytes) + '，已拒绝全量加载';
    policy.hint = truncationHint(limits.viewBytes, total) + '（超过全量加载上限，只能分段查看）';
    return policy;
  }
  if (total > limits.viewBytes) {
    policy.hint = truncationHint(limits.viewBytes, total);
  }
  return policy;
}

/** 解码层数上限的提示语。 */
export function depthHint(maxDepth: number): string {
  return '已达到解码层数上限（' + maxDepth.toString() + ' 层），更内层的内容不再自动展开';
}
