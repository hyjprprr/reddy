import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import pasteboard from '@ohos.pasteboard';
import { EmptyState } from './ShellParts';
import { ConsoleLine } from '../shell/ConsoleLine';
import { Logger } from '../common/logger/Logger';
import { DbEntry } from '../service/connection/DbSwitch';

/** KeyCode 枚举在部分 SDK 版本未随 ArkUI 全局导出，沿用 Shortcuts 的数值约定。 */
const KEY_DOWN: number = 1 << 11;
const KEY_UP: number = 1 << 12;

/** 终端：输出按类型着色/缩进，输入支持历史翻页与命令/键名补全。 */
@Component
export struct ConsolePane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop lines: ConsoleLine[] = [];
  @Prop connected: boolean = false;
  @Prop prompt: string = 'redis';
  @Prop busy: boolean = false;
  @Prop history: string[] = [];
  /**
   * 输入条下方的让位高度（vp）：由外壳按「dock 是否可见 / 键盘是否弹起」
   * 算好传进来。输入条自己不知道外面有没有悬浮导航，也不该知道。
   */
  @Prop bottomInset: number = 0;
  /** 提示符库胶囊：与顶栏全局选择器共用同一份条目和展开状态。 */
  @Prop dbEntries: DbEntry[] = [];
  @Prop dbPickerOpen: boolean = false;
  @Prop dbSwitchStatus: string = '';
  onPickDb: (db: number) => void = () => {
  };
  onToggleDbPicker: () => void = () => {
  };
  @State private input: string = '';
  @State private suggestions: string[] = [];
  /** -1 表示正在编辑新命令；>=0 指向 history 的下标。 */
  private historyIndex: number = -1;
  private draft: string = '';
  onSubmit: (text: string) => void = () => {
  };
  onComplete: (text: string) => string[] = () => [];

  /**
   * 提示符库面板高度随条目数伸缩：集群连接只有 db0 时不该留一大片空白，
   * 库多时封顶由 Scroll 接管。行高 26、行距 2、状态行 20、padding 与边框 14，
   * 与下方布局和顶栏面板保持一致。
   */
  private panelHeight(): number {
    const n: number = this.dbEntries.length;
    const listH: number = n <= 0 ? 0 : n * 26 + (n - 1) * 2;
    const statusH: number = this.dbSwitchStatus.length > 0 ? 20 : 0;
    return Math.min(statusH + listH + 14, statusH > 0 ? 226 : 220);
  }

  /**
   * 把焦点移到输入框，并因此弹起软键盘。
   *
   * 只在「用户刚点了一个补全候选」这种明确要继续打字的时刻调用：进终端页
   * 不自动抢焦点，否则键盘一进来就占掉半屏，用户连输出都看不见，也永远
   * 看不到输入条停在底部导航之上的默认态。
   *
   * 必须延后一帧：补全后组件树在更新，那一刻 `requestFocus` 找不到这个 id，
   * 调用会静默失败。
   */
  private requestFocus(): void {
    setTimeout(() => {
      try {
        focusControl.requestFocus('consoleInput');
      } catch (err) {
        // 起焦点失败只影响手感，不影响可用性：点一下输入框即可
      }
    }, 60);
  }

  private copyAll(): void {
    const parts: string[] = [];
    for (let i: number = 0; i < this.lines.length; i++) {
      parts.push(this.lines[i].text);
    }
    try {
      pasteboard.getSystemPasteboard().setDataSync(
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, parts.join('\n')));
      Logger.info('控制台输出已复制', 'ui');
    } catch (err) {
      Logger.warn('复制控制台输出失败：' + (err as Error).message, 'ui');
    }
  }

  private lineColor(line: ConsoleLine): ResourceColor {
    if (line.kind === 'err' || line.kind === 'note') {
      return $r('app.color.danger');
    }
    if (line.kind === 'cmd') {
      return $r('app.color.accent');
    }
    if (line.kind === 'meta' || line.kind === 'nil' || line.kind === 'empty') {
      return $r('app.color.text_tertiary');
    }
    return $r('app.color.text_primary');
  }

  private applySuggestion(candidate: string): void {
    const parts: string[] = this.input.split(/\s+/);
    if (parts.length <= 1) {
      this.input = candidate + ' ';
    } else {
      parts[parts.length - 1] = candidate;
      this.input = parts.join(' ') + ' ';
    }
    this.suggestions = [];
    setTimeout(() => this.requestFocus(), 0);
  }

  private handleHistory(up: boolean): void {
    if (this.history.length === 0) {
      return;
    }
    if (up) {
      if (this.historyIndex < 0) {
        this.draft = this.input;
        this.historyIndex = this.history.length - 1;
      } else if (this.historyIndex > 0) {
        this.historyIndex -= 1;
      }
      this.input = this.history[this.historyIndex];
    } else if (this.historyIndex >= 0) {
      if (this.historyIndex < this.history.length - 1) {
        this.historyIndex += 1;
        this.input = this.history[this.historyIndex];
      } else {
        this.historyIndex = -1;
        this.input = this.draft;
      }
    }
    this.suggestions = [];
  }

  build() {
    Column() {
      if (!this.connected) {
        EmptyState({
          glyph: '›_',
          title: '未连接',
          detail: '终端会把命令发到当前连接。先在左侧连接列表里连上一个实例。'
        })
      } else {
        Row({ space: 8 }) {
          Text('输出')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
          Blank()
          Text('复制全部')
            .fontSize(scaledFont(10.5, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.copyAll())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4 })

        Scroll() {
          Column({ space: 1 }) {
            ForEach(this.lines, (line: ConsoleLine) => {
              Text(line.text.length === 0 ? ' ' : line.text)
                .fontSize(scaledFont(line.kind === 'meta' ? 10.5 : 11, this.fontScale))
                .fontFamily('HarmonyOS Sans Mono')
                .fontColor(this.lineColor(line))
                .margin({ left: line.indent * 12 })
                .width('100%')
                .textAlign(TextAlign.Start)
            }, (line: ConsoleLine, index: number) => index.toString() + ':' + line.text.length.toString())
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 6, bottom: 10 })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)

        if (this.suggestions.length > 0) {
          Row({ space: 6 }) {
            ForEach(this.suggestions, (candidate: string) => {
              Text(candidate)
                .fontSize(scaledFont(10, this.fontScale))
                .fontColor($r('app.color.accent'))
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(4)
                .backgroundColor($r('app.color.accent_soft'))
                .onClick(() => this.applySuggestion(candidate))
            }, (candidate: string) => 'sug-' + candidate)
          }
          .width('100%')
          .padding({ left: 10, right: 10 })
        }

        Column() {
          // 提示符是可点胶囊：点开库列表，与顶栏全局选择器共用同一份状态
          if (this.dbPickerOpen) {
            // 与顶栏选择器一样给 16 库封顶：列表在面板内滚动，
            // 不能把输入条挤出屏幕，也不能让后面的库脱离面板背景裸奔。
            Column() {
              if (this.dbSwitchStatus.length > 0) {
                Text(this.dbSwitchStatus)
                  .fontSize(scaledFont(9, this.fontScale))
                  .fontColor($r('app.color.danger'))
                  .width('100%')
                  .height(20)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              }
              Scroll() {
                Column({ space: 2 }) {
                  ForEach(this.dbEntries, (entry: DbEntry) => {
                    Row({ space: 6 }) {
                      Circle()
                        .width(5)
                        .height(5)
                        .fill(entry.active
                          ? $r('app.color.accent') : $r('app.color.text_tertiary'))
                      Text(entry.label())
                        .fontSize(scaledFont(10, this.fontScale))
                        .fontColor(entry.active
                          ? $r('app.color.accent') : $r('app.color.text_primary'))
                        .layoutWeight(1)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      if (entry.keys >= 0) {
                        Text(entry.keys.toString())
                          .fontSize(scaledFont(9, this.fontScale))
                          .fontColor($r('app.color.text_tertiary'))
                      }
                    }
                    .width('100%')
                    .height(26)
                    .padding({ left: 8, right: 8 })
                    .backgroundColor(entry.active
                      ? $r('app.color.accent_soft') : Color.Transparent)
                    .borderRadius(5)
                    .onClick(() => this.onPickDb(entry.db))
                  }, (entry: DbEntry) => 'dbpick-' + entry.db.toString())
                }
                .width('100%')
              }
              .width('100%')
              .layoutWeight(1)
              .scrollBar(BarState.Auto)
            }
            .width('100%')
            .height(this.panelHeight())
            .padding(6)
            .backgroundColor($r('app.color.bg_surface'))
            .border({ width: 1, color: $r('app.color.border_default') })
            .borderRadius(8)
            .clip(true)
            .margin({ bottom: 6 })
          }
          Row({ space: 6 }) {
            Text(this.prompt + ' ›')
              .fontSize(scaledFont(11, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .fontColor($r('app.color.accent'))
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(5)
              .backgroundColor($r('app.color.accent_soft'))
              .onClick(() => this.onToggleDbPicker())
            TextInput({ text: this.input, placeholder: '输入命令，↑↓ 历史，Tab 补全' })
              .id('consoleInput')
              .layoutWeight(1)
              .height(34)
              .fontSize(scaledFont(11.5, this.fontScale))
              .placeholderFont({ size: 10.5, family: 'HarmonyOS Sans Mono' })
              .placeholderColor($r('app.color.text_secondary'))
              .fontFamily('HarmonyOS Sans Mono')
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(6)
              .onChange((value: string) => {
                this.input = value;
                this.historyIndex = -1;
                this.suggestions = this.onComplete(value);
              })
              .onKeyEvent((event: KeyEvent) => {
                if (event.type !== KeyType.Down) {
                  return false;
                }
                if (event.keyCode === KEY_UP) {
                  this.handleHistory(true);
                  return true;
                }
                if (event.keyCode === KEY_DOWN) {
                  this.handleHistory(false);
                  return true;
                }
                return false;
              })
              .onSubmit(() => {
                if (this.input.trim().length === 0 || this.busy) {
                  return;
                }
                this.onSubmit(this.input);
                this.input = '';
                this.suggestions = [];
                this.historyIndex = -1;
              })
          }
          .width('100%')
        }
        .width('100%')
        // 输入条是整页最后一行：底部补上外壳算好的让位高度，输入框才停在
        // 悬浮胶囊之上（键盘弹起时让位为 0，正好贴住键盘上沿）。
        .padding({ left: 10, right: 10, top: 6, bottom: 6 + this.bottomInset })
        .backgroundColor($r('app.color.bg_surface'))
        .border({ width: { top: 1 }, color: $r('app.color.border_default') })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_code'))
  }
}
