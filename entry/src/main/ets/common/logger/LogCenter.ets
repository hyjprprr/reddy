import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import common from '@ohos.app.ability.common';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { LogStore } from '../../storage/LogStore';

const DOMAIN: number = 0x0A01;
const TAG: string = 'reddy';

/** 内存缓冲上限：足够回溯最近的问题，又不至于在列表页一次渲染几千行。 */
const MAX_BUFFER: number = 400;
/** 单个日志文件上限（字节），超过后轮转成 app.old，再超直接覆盖。 */
const MAX_FILE_BYTES: number = 256 * 1024;

/** 日志分类：应用=生命周期与全局，连接=TCP/握手/断线，存储=配置与凭据，界面=视图与交互。 */
export type LogCategory = 'app' | 'conn' | 'data' | 'ui';

export const LOG_CATEGORIES: LogCategory[] = ['app', 'conn', 'data', 'ui'];

export function logCategoryLabel(category: string): string {
  if (category === 'conn') {
    return '连接';
  }
  if (category === 'data') {
    return '存储';
  }
  if (category === 'ui') {
    return '界面';
  }
  return '应用';
}

/** 单条日志：时间为毫秒时间戳，消息已经过 Logger 的脱敏管线。 */
export class LogEntry {
  time: number = 0;
  level: string = 'I';
  category: string = 'app';
  message: string = '';
}

/**
 * 应用自身日志中心。
 *
 * Logger 的每条输出除了进 hilog，还会记录到这里：
 * 1) 常驻内存环形缓冲（400 条），供设置页「日志」栏目即时查看；
 * 2) 持久化开关（默认开）开启时按行 JSON 追加到 `filesDir/logs/app.log`，
 *    超 256KB 轮转为 app.old；应用启动时把文件尾部加载回内存，重启后仍能看到上次的日志。
 * 持久化关闭只停止「继续写文件」，已落盘内容保留，用「清空」显式删除。
 */
export class LogCenter {
  private static buffer: LogEntry[] = [];
  private static persistEnabled: boolean = true;
  private static dir: string = '';
  private static initialized: boolean = false;

  /** 应用启动时调用：读持久化开关、加载文件尾部到内存缓冲。 */
  static init(context: common.UIAbilityContext): void {
    if (LogCenter.initialized) {
      return;
    }
    LogCenter.initialized = true;
    LogCenter.dir = context.filesDir + '/logs';
    LogCenter.persistEnabled = LogStore.load(context);
    try {
      if (!fs.accessSync(LogCenter.dir)) {
        fs.mkdirSync(LogCenter.dir, true);
      }
      LogCenter.loadFrom('app.old');
      LogCenter.loadFrom('app.log');
      LogCenter.trimBuffer();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, '%{public}s', '日志文件加载失败：' + (err as Error).message);
    }
  }

  /** Logger 统一入口：先写设备日志（hilog 自带级别），再进内存缓冲与文件。 */
  static record(level: string, category: string, message: string): void {
    if (category !== 'conn' && category !== 'data' && category !== 'ui' && category !== 'app') {
      category = 'app';
    }
    const entry: LogEntry = new LogEntry();
    entry.time = Date.now();
    entry.level = level;
    entry.category = category;
    entry.message = message;
    LogCenter.buffer.push(entry);
    if (LogCenter.buffer.length > MAX_BUFFER) {
      LogCenter.buffer.shift();
    }
    if (LogCenter.initialized && LogCenter.persistEnabled) {
      LogCenter.append(entry);
    }
  }

  /** 当前内存缓冲快照（旧→新）。 */
  static entries(): LogEntry[] {
    return LogCenter.buffer.slice();
  }

  static isPersistEnabled(): boolean {
    return LogCenter.persistEnabled;
  }

  /** 切换持久化：开=后续日志落盘；关=停止落盘（已落盘内容保留）。 */
  static setPersist(context: common.UIAbilityContext, enabled: boolean): void {
    LogCenter.persistEnabled = enabled;
    LogStore.save(context, enabled);
    hilog.info(DOMAIN, TAG, '%{public}s', '日志持久化' + (enabled ? '开启' : '关闭'));
  }

  /** 清空：内存缓冲与落盘文件全部删除，从零开始记。 */
  static clear(context: Context): void {
    LogCenter.buffer = [];
    try {
      const old: string = LogCenter.dir + '/app.old';
      const cur: string = LogCenter.dir + '/app.log';
      if (fs.accessSync(old)) {
        fs.unlinkSync(old);
      }
      if (fs.accessSync(cur)) {
        fs.unlinkSync(cur);
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, '%{public}s', '日志清空失败：' + (err as Error).message);
    }
  }

  /** 日志文件总占用（字节）；目录不存在或读取失败返回 0。 */
  static fileBytes(): number {
    let total: number = 0;
    try {
      if (fs.accessSync(LogCenter.dir + '/app.log')) {
        total += fs.statSync(LogCenter.dir + '/app.log').size;
      }
      if (fs.accessSync(LogCenter.dir + '/app.old')) {
        total += fs.statSync(LogCenter.dir + '/app.old').size;
      }
    } catch (err) {
      return total;
    }
    return total;
  }

  private static append(entry: LogEntry): void {
    try {
      const path: string = LogCenter.dir + '/app.log';
      let stat: fs.Stat | null = null;
      try {
        stat = fs.statSync(path);
      } catch (err) {
        // 文件还不存在，视为 0 字节
      }
      if (stat !== null && stat.size > MAX_FILE_BYTES) {
        // 轮转：app.log → app.old（旧的 app.old 直接被覆盖）
        const oldPath: string = LogCenter.dir + '/app.old';
        if (fs.accessSync(oldPath)) {
          fs.unlinkSync(oldPath);
        }
        fs.renameSync(path, oldPath);
      }
      const file: fs.File = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.APPEND);
      fs.writeSync(file.fd, JSON.stringify(entry) + '\n');
      fs.closeSync(file);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, '%{public}s', '日志写入失败：' + (err as Error).message);
    }
  }

  /** 把指定文件的行 JSON 解析进内存缓冲（乱码/损坏行跳过）。 */
  private static loadFrom(fileName: string): void {
    const path: string = LogCenter.dir + '/' + fileName;
    if (!fs.accessSync(path)) {
      return;
    }
    const stat: fs.Stat = fs.statSync(path);
    if (stat.size <= 0) {
      return;
    }
    const file: fs.File = fs.openSync(path, fs.OpenMode.READ_ONLY);
    const stat2: fs.Stat = fs.statSync(file.fd);
    const buf: ArrayBuffer = new ArrayBuffer(stat2.size);
    fs.readSync(file.fd, buf);
    fs.closeSync(file);
    const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
    const text: string = decoder.decodeToString(new Uint8Array(buf));
    const lines: string[] = text.split('\n');
    for (let i: number = 0; i < lines.length; i++) {
      const line: string = lines[i].trim();
      if (line.length === 0) {
        continue;
      }
      try {
        const parsed: LogEntry = JSON.parse(line) as LogEntry;
        if (typeof parsed.time === 'number' && typeof parsed.message === 'string') {
          LogCenter.buffer.push(parsed);
        }
      } catch (err) {
        // 半截行（崩溃/轮转边界）直接跳过
      }
    }
  }

  private static trimBuffer(): void {
    while (LogCenter.buffer.length > MAX_BUFFER) {
      LogCenter.buffer.shift();
    }
  }
}
