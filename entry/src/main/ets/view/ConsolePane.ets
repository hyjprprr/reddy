import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import pasteboard from '@ohos.pasteboard';
import { EmptyState } from './ShellParts';
import { ConsoleLine } from '../shell/ConsoleLine';
import { Logger } from '../common/logger/Logger';
import { DbEntry } from '../service/connection/DbSwitch';

/** KeyCode 枚举在部分 SDK 版本未随 ArkUI 全局导出，沿用 Shortcuts 的数值约定。 */
const KEY_DOWN: number = 1 << 11;
const KEY_UP: number = 1 << 12;

/** 明确不带参数的指令：点快捷项时不补尾随空格，其余一律补空格等待输入。 */
const NO_ARG_COMMANDS: string[] = [
  'PING', 'DBSIZE', 'FLUSHDB', 'FLUSHALL', 'SAVE', 'BGSAVE', 'LASTSAVE', 'QUIT'
];

/** 终端：输出按类型着色/缩进，输入支持历史翻页与命令/键名补全。 */
@Component
export struct ConsolePane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** 新行走 @Watch 下一帧贴底；立即滚会停在倒数第二行（新行还没进布局树）。 */
  @Prop @Watch('onLinesChanged') lines: ConsoleLine[] = [];
  @Prop connected: boolean = false;
  @Prop prompt: string = 'redis';
  @Prop busy: boolean = false;
  @Prop history: string[] = [];
  /**
   * 输入条下方的让位高度（vp）：由外壳按「dock 是否可见 / 键盘是否弹起」
   * 算好传进来。输入条自己不知道外面有没有悬浮导航，也不该知道。
   */
  @Prop @Watch('onInsetChanged') bottomInset: number = 0;
  /** 提示符库胶囊：与顶栏全局选择器共用同一份条目和展开状态。 */
  @Prop dbEntries: DbEntry[] = [];
  @Prop dbPickerOpen: boolean = false;
  @Prop dbSwitchStatus: string = '';
  /** 按频次统计的 Top 5 指令；空输入时显示在建议行。 */
  @Prop shortcuts: string[] = [];
  /** 输出区滚动控制器，只在输出追加/高度变化后贴底。 */
  private outputScroller: Scroller = new Scroller();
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

  // 库面板已与顶栏合并到根页面的 DropdownPanel，两入口共用同一份几何。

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

  /**
   * 贴底必须等一帧：@Watch 触发时新行还没进布局树，此刻 scrollEdge 会停在
   * 倒数第二行。无动画是正确的——终端跟尾要的是立刻到位，不是优雅地迟到。
   */
  private scrollToBottom(delay: number = 0): void {
    setTimeout(() => {
      try {
        this.outputScroller.scrollEdge(Edge.Bottom);
      } catch (err) {
        // 输出区尚未挂载（首次渲染）时忽略，下一行会再触发
      }
    }, delay);
  }

  private onLinesChanged(): void {
    this.scrollToBottom();
  }

  /**
   * 键盘弹起/收起改变输出区高度后再贴底。@Watch 触发时键盘动画才开始，
   * 此刻布局高度还在变，一次 0 延迟滚动会停在半路；分两拍滚（动画中与结束后）
   * 才能稳稳落在真正的底部。
   */
  private onInsetChanged(): void {
    this.scrollToBottom(120);
    this.scrollToBottom(380);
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
    if (line.kind === 'err') {
      return $r('app.color.danger');
    }
    if (line.kind === 'note') {
      // 截断/取消提示是说明，不是错误；红色只留给真正的 err。
      return $r('app.color.text_secondary');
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

  /**
   * 快捷指令只填入输入框，绝不直接下发——FLUSHDB 这类点一下就跑等于埋地雷。
   * 带参指令补一个尾随空格，光标停在参数位；无参指令填完整名字。
   */
  private applyShortcut(name: string): void {
    this.input = NO_ARG_COMMANDS.indexOf(name) >= 0 ? name : name + ' ';
    this.suggestions = [];
    this.historyIndex = -1;
    setTimeout(() => this.requestFocus(), 0);
  }

  /** 建议行的数据源：空输入给快捷指令，输入中给补全候选，都没有就隐藏。 */
  private suggestionItems(): string[] {
    return this.input.length === 0 ? this.shortcuts : this.suggestions;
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
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
          Blank()
          Text('复制全部')
            .fontSize(scaledFont(11, this.fontScale))
            .fontColor($r('app.color.accent'))
            .onClick(() => this.copyAll())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4 })

        Scroll(this.outputScroller) {
          Column({ space: 1 }) {
            ForEach(this.lines, (line: ConsoleLine) => {
              Text(line.text.length === 0 ? ' ' : line.text)
                .fontSize(scaledFont(line.kind === 'meta' ? 11 : 12, this.fontScale))
                .fontFamily('HarmonyOS Sans Mono')
                .fontColor(this.lineColor(line))
                .margin({ left: line.indent * 12 })
                .width('100%')
                .textAlign(TextAlign.Start)
            }, (line: ConsoleLine, index: number) => index.toString() + ':' + line.text.length.toString())
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 12 })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .align(Alignment.Top)

        if (this.suggestionItems().length > 0) {
          Scroll() {
            Row({ space: 4 }) {
              ForEach(this.suggestionItems(), (item: string) => {
                Text(item)
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontFamily('HarmonyOS Sans Mono')
                  .fontColor($r('app.color.accent'))
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                  .borderRadius(4)
                  .backgroundColor($r('app.color.accent_soft'))
                  .flexShrink(0)
                  .onClick(() => {
                    if (this.input.length === 0) {
                      this.applyShortcut(item);
                    } else {
                      this.applySuggestion(item);
                    }
                  })
              }, (item: string) => 'sug-' + item)
            }
            .width('100%')
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
          .padding({ left: 12, right: 12 })
        }

        Column() {
          // 提示符是可点胶囊：面板本体由根页面的 DropdownPanel 统一渲染，
          // 这里只保留触发点与 id，供外壳量锚点。
          Row({ space: 8 }) {
            Text(this.prompt)
              .id('console-db-trigger')
              .fontSize(scaledFont(12, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .fontColor($r('app.color.accent'))
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(4)
              .backgroundColor($r('app.color.accent_soft'))
              .onClick(() => this.onToggleDbPicker())
            TextInput({ text: this.input, placeholder: '输入命令，↑↓ 历史，Tab 补全' })
              .id('consoleInput')
              .layoutWeight(1)
              .height(36)
              .fontSize(scaledFont(12, this.fontScale))
              .placeholderFont({ size: 11, family: 'HarmonyOS Sans Mono' })
              .placeholderColor($r('app.color.text_secondary'))
              .fontFamily('HarmonyOS Sans Mono')
              .backgroundColor($r('app.color.bg_code'))
              .borderRadius(8)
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
        .padding({ left: 12, right: 12, top: 8, bottom: 8 + this.bottomInset })
        .backgroundColor($r('app.color.bg_surface'))
        .border({ width: { top: 1 }, color: $r('app.color.border_default') })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_code'))
  }
}
