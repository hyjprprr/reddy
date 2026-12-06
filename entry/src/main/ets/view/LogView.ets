import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import common from '@ohos.app.ability.common';
import { curves } from '@kit.ArkUI';
import { LogCenter, LogEntry, logCategoryLabel } from '../common/logger/LogCenter';
import { Logger } from '../common/logger/Logger';

/** 级别着色：错误红、警告橙、信息主题色、调试灰。 */
function levelColor(level: string): Resource {
  if (level === 'E') {
    return $r('app.color.danger');
  }
  if (level === 'W') {
    return $r('app.color.warn');
  }
  if (level === 'D') {
    return $r('app.color.text_tertiary');
  }
  return $r('app.color.accent');
}

/** 过滤档：全部 + 四个分类。 */
class LogFilter {
  static readonly ALL: string = 'all';
  readonly key: string;
  readonly label: string;

  constructor(key: string, label: string) {
    this.key = key;
    this.label = label;
  }
}

const FILTERS: LogFilter[] = [
  new LogFilter(LogFilter.ALL, '全部'),
  new LogFilter('app', '应用'),
  new LogFilter('conn', '连接'),
  new LogFilter('data', '存储'),
  new LogFilter('ui', '界面')
];

/**
 * 设置页「日志」栏目：查看应用自身日志。
 *
 * 顶部为持久化开关、占用概览与刷新/清空操作；中部分类过滤；下方为日志流
 * （等宽字体）。进入栏目时自动加载一次，查看期间每 2 秒轮询增量，保证
 * 连接/命令产生的日志不用手动刷新也能看到。点击任意日志行弹出详情浮层，
 * 看完整时间与不被截断的消息内容。
 */
@Component
export struct LogView {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  /** 内容滚动边界上报：设置页用它决定「继续竖滑切栏目还是滚内容」。 */
  onEdge: (atTop: boolean, atBottom: boolean) => void = () => {
  };
  /** 持久化开关（与 LogCenter/LogStore 同步）。 */
  @State private persistOn: boolean = true;
  /** 当前过滤档 key。 */
  @State private filterKey: string = LogFilter.ALL;
  /** 展示中的日志行（已按过滤档筛选）。 */
  @State private rows: LogEntry[] = [];
  @State private total: number = 0;
  @State private fileKb: string = '0';
  /** 当前在详情浮层里查看的日志；null 表示浮层关闭。 */
  @State private selected: LogEntry | null = null;
  private pollTimer: number = -1;

  /** 过滤档高亮滑块：切换档位时从原位置滑到新位置。 */
  @State private fIndX: number = 0;
  @State private fIndW: number = 0;
  @State private fIndScale: number = 1;
  @State private fIndVisible: boolean = false;
  /** 各过滤片实测宽度（vp）：片宽随文字而定，不能硬编码。 */
  private chipW: Map<string, number> = new Map();
  /** 「先鼓后收」第二段动画句柄；连点时先清旧的再起新的。 */
  private fIndTimer: number = -1;
  /** 列表滚动边界：列表短到不满一屏时上下边界同时可达（默认 true）。 */
  private edgeTop: boolean = true;
  private edgeBottom: boolean = true;

  private reportEdge(): void {
    this.onEdge(this.edgeTop, this.edgeBottom);
  }

  aboutToAppear(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    this.persistOn = LogCenter.isPersistEnabled();
    this.reload();
    // 轻量轮询：日志查看不是高频页面，2s 足够「实时」的观感
    this.pollTimer = setInterval(() => this.reload(), 2000);
  }

  aboutToDisappear(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
    if (this.fIndTimer >= 0) {
      clearTimeout(this.fIndTimer);
      this.fIndTimer = -1;
    }
  }

  private reload(): void {
    const all: LogEntry[] = LogCenter.entries();
    this.total = all.length;
    this.fileKb = (LogCenter.fileBytes() / 1024).toFixed(1);
    if (this.filterKey === LogFilter.ALL) {
      this.rows = all;
    } else {
      // 先把状态变量取到局部：循环里反复读 this.filterKey 会拖慢长列表过滤
      const wanted: string = this.filterKey;
      const picked: LogEntry[] = [];
      for (let i: number = 0; i < all.length; i++) {
        if (all[i].category === wanted) {
          picked.push(all[i]);
        }
      }
      this.rows = picked;
    }
  }

  /** 毫秒时间戳 → HH:MM:SS。 */
  private clock(time: number): string {
    const d: Date = new Date(time);
    const pad = (n: number): string => (n < 10 ? '0' + n : '' + n);
    return pad(d.getHours()) + ':' + pad(d.getMinutes()) + ':' + pad(d.getSeconds());
  }

  /** 毫秒时间戳 → YYYY-MM-DD HH:MM:SS（详情浮层里给出完整日期）。 */
  private fullTime(time: number): string {
    const d: Date = new Date(time);
    const pad = (n: number): string => (n < 10 ? '0' + n : '' + n);
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate())
      + ' ' + this.clock(time);
  }

  private togglePersist(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const next: boolean = !this.persistOn;
    LogCenter.setPersist(context, next);
    this.persistOn = next;
    Logger.info('日志持久化开关切换为 ' + next, 'app');
  }

  private clearAll(): void {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    LogCenter.clear(context);
    this.selected = null;
    this.reload();
  }

  /**
   * 把高亮滑块放到当前过滤档的位置：片宽由各片 onAreaChange 上报的实测
   * 宽度按顺序累加得到。animate 时滑块滑过去，途中先放大到 1.22 再弹回
   * （放大镜手感）；首帧或片子还没量好时直接就位，不播动画。
   */
  private syncFilterIndicator(animate: boolean): void {
    let x: number = 0;
    let w: number = 0;
    for (let i: number = 0; i < FILTERS.length; i++) {
      const cw: number | undefined = this.chipW.get(FILTERS[i].key);
      if (cw === undefined || cw <= 0) {
        // 还有片子没量好，等下一轮 onAreaChange 再就位
        return;
      }
      if (FILTERS[i].key === this.filterKey) {
        w = cw;
        break;
      }
      x += cw + 6;
    }
    if (w <= 0) {
      return;
    }
    if (!animate || !this.fIndVisible) {
      this.fIndX = x;
      this.fIndW = w;
      this.fIndScale = 1;
      this.fIndVisible = true;
      return;
    }
    if (this.fIndTimer >= 0) {
      clearTimeout(this.fIndTimer);
      this.fIndTimer = -1;
    }
    this.getUIContext().animateTo({ curve: curves.springMotion(0.30, 0.62) }, () => {
      this.fIndX = x;
      this.fIndW = w;
      this.fIndScale = 1.22;
    });
    this.fIndTimer = setTimeout(() => {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.34, 0.68) }, () => {
        this.fIndScale = 1;
      });
      this.fIndTimer = -1;
    }, 170);
  }

  /** 切换过滤档：列表增删行包进 animateTo，让行淡入淡出而不是硬蹦。 */
  private applyFilter(key: string): void {
    if (key === this.filterKey) {
      return;
    }
    this.getUIContext().animateTo({ duration: 180, curve: Curve.Friction }, () => {
      this.filterKey = key;
      this.reload();
    });
    // 高亮滑块滑到新档位：自带弹簧动画，与列表行的淡入淡出并行
    this.syncFilterIndicator(true);
  }

  /** 详情浮层的进出场：淡入淡出。 */
  private overlayTransition(): TransitionEffect {
    return TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.Friction });
  }

  build() {
    Stack() {
      Column() {
        // 持久化开关 + 占用概览 + 刷新/清空
        Column({ space: 8 }) {
          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text('持久化日志')
                .fontSize(scaledFont(13, this.fontScale))
                .fontColor($r('app.color.text_primary'))
              Text('开启后日志写入应用沙箱，重启后仍可查看')
                .fontSize(scaledFont(10.5, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.persistOn })
              .selectedColor($r('app.color.accent'))
              .onChange((on: boolean) => {
                if (on !== this.persistOn) {
                  this.togglePersist();
                }
              })
          }
          .width('100%')

          // 统计与操作同一行：刷新/清空贴着它们作用的对象，不再挤在过滤条目末尾
          Row({ space: 8 }) {
            Text(`缓冲 ${this.total} 条 · 落盘 ${this.fileKb} KB`)
              .fontSize(scaledFont(10.5, this.fontScale))
              .fontColor($r('app.color.text_tertiary'))
              .layoutWeight(1)

            Text('刷新')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.accent'))
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(6)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .onClick(() => this.reload())
            Text('清空')
              .fontSize(scaledFont(11, this.fontScale))
              .fontColor($r('app.color.danger'))
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(6)
              .backgroundColor($r('app.color.bg_surface_tertiary'))
              .onClick(() => this.clearAll())
          }
          .width('100%')
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_surface'))
        .border({ width: 1, color: $r('app.color.border_default') })

        // 分类过滤：滑动高亮垫在过滤片下面，切换档位时从原位置滑到新
        // 位置，途中先鼓一下再收回（放大镜手感）。选中的片让出灰底给
        // 滑块，未选中的保留灰底，滑块从它们底下经过时被自然遮挡。
        Stack({ alignContent: Alignment.Start }) {
          if (this.fIndVisible) {
            Column()
              .width(this.fIndW)
              .height(26)
              .borderRadius(13)
              .backgroundColor($r('app.color.accent_soft'))
              .border({ width: 1, color: $r('app.color.accent_border') })
              .position({ x: this.fIndX, y: 0 })
              .scale({ x: this.fIndScale, y: this.fIndScale })
              .hitTestBehavior(HitTestMode.None)
          }
          Row({ space: 6 }) {
            ForEach(FILTERS, (f: LogFilter) => {
              Text(f.label)
                .fontSize(scaledFont(11, this.fontScale))
                .height(26)
                .padding({ left: 10, right: 10 })
                .textAlign(TextAlign.Center)
                .borderRadius(13)
                .fontColor(this.filterKey === f.key
                  ? $r('app.color.accent') : $r('app.color.text_secondary'))
                .backgroundColor(this.filterKey === f.key
                  ? Color.Transparent : $r('app.color.bg_surface_tertiary'))
                .onClick(() => this.applyFilter(f.key))
                // 片底色与文字颜色随选中态平滑过渡
                .animation({ duration: 180, curve: Curve.Friction })
                // 上报实测宽度：滑块几何由此累加（片宽随文字而定）
                .onAreaChange((_o: Area, nv: Area) => {
                  this.chipW.set(f.key, nv.width as number);
                  this.syncFilterIndicator(false);
                })
            }, (f: LogFilter) => f.key)
            Blank()
          }
          .width('100%')
        }
        .width('100%')
        .margin({ top: 10 })

        // 日志流
        Column() {
          if (this.rows.length === 0) {
            Column({ space: 6 }) {
              Text('⌗')
                .fontSize(scaledFont(26, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
              Text('暂无日志')
                .fontSize(scaledFont(12, this.fontScale))
                .fontColor($r('app.color.text_secondary'))
              Text('连接实例、切换页面后这里会出现应用自身的运行日志')
                .fontSize(scaledFont(10.5, this.fontScale))
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding({ top: 40, bottom: 40 })
          } else {
            List() {
              ForEach(this.rows, (entry: LogEntry) => {
                ListItem() {
                  Row({ space: 6 }) {
                    Text(this.clock(entry.time))
                      .fontSize(scaledFont(9.5, this.fontScale))
                      .fontFamily('HarmonyOS Sans Mono')
                      .fontColor($r('app.color.text_tertiary'))
                    Text(entry.level)
                      .fontSize(scaledFont(9.5, this.fontScale))
                      .fontFamily('HarmonyOS Sans Mono')
                      .fontColor(levelColor(entry.level))
                      .width(14)
                    Text(logCategoryLabel(entry.category))
                      .fontSize(scaledFont(9.5, this.fontScale))
                      .fontColor($r('app.color.text_secondary'))
                      .padding({ left: 4, right: 4 })
                      .borderRadius(4)
                      .backgroundColor($r('app.color.bg_surface_tertiary'))
                    Text(entry.message)
                      .fontSize(scaledFont(10, this.fontScale))
                      .fontFamily('HarmonyOS Sans Mono')
                      .fontColor($r('app.color.text_primary'))
                      .layoutWeight(1)
                      .maxLines(3)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .width('100%')
                  .padding({ top: 4, bottom: 4, left: 8, right: 8 })
                  .borderRadius(6)
                  .border({ width: { bottom: 1 }, color: $r('app.color.border_default') })
                  .onClick(() => {
                    // 列表里消息最多三行、长内容被截断；点开看完整详情
                    this.selected = entry;
                  })
                  // 过滤切换时行的增删淡入淡出
                  .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.Friction }))
                }
              }, (entry: LogEntry, idx: number) => `${entry.time}_${idx}_${entry.message.length}`)
            }
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Auto)
            // 滚动边界上报：可见区间不到首/末行时对应边界不可达；
            // onReachStart/onReachEnd 回到边界时恢复
            .onScrollIndex((start: number, end: number) => {
              if (start > 0) {
                this.edgeTop = false;
              }
              if (end < this.rows.length - 1) {
                this.edgeBottom = false;
              }
              this.reportEdge();
            })
            .onReachStart(() => {
              this.edgeTop = true;
              this.reportEdge();
            })
            .onReachEnd(() => {
              this.edgeBottom = true;
              this.reportEdge();
            })
          }
        }
        .layoutWeight(1)
        .width('100%')
        .margin({ top: 8 })
        .borderRadius(12)
        .backgroundColor($r('app.color.bg_surface'))
        .border({ width: 1, color: $r('app.color.border_default') })
        .clip(true)
      }
      .width('100%')
      .height('100%')
      .padding(12)

      // 日志详情浮层：点击日志行弹出。Stack 让遮罩自然垫在卡片底下，
      // 点击遮罩关闭；卡片用空 onClick 挡住冒泡。
      if (this.selected !== null) {
        this.detailOverlay(this.selected)
      }
    }
    .width('100%')
    .height('100%')
  }

  /** 详情浮层：半透明遮罩 + 居中卡片（完整时间、级别/分类、完整消息）。 */
  @Builder
  detailOverlay(entry: LogEntry) {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => this.selected = null)

      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Text('日志详情')
            .fontSize(scaledFont(13, this.fontScale))
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
          Text('×')
            .fontSize(scaledFont(15, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .width(24)
            .height(24)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor($r('app.color.bg_surface_tertiary'))
            .onClick(() => this.selected = null)
        }
        .width('100%')

        Row({ space: 6 }) {
          Text(entry.level)
            .fontSize(scaledFont(10, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor(levelColor(entry.level))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(5)
            .backgroundColor($r('app.color.bg_surface_tertiary'))
          Text(logCategoryLabel(entry.category))
            .fontSize(scaledFont(10, this.fontScale))
            .fontColor($r('app.color.text_secondary'))
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(5)
            .backgroundColor($r('app.color.bg_surface_tertiary'))
          Text(this.fullTime(entry.time))
            .fontSize(scaledFont(10, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.text_tertiary'))
            .layoutWeight(1)
            .textAlign(TextAlign.End)
        }
        .width('100%')

        Scroll() {
          Text(entry.message)
            .fontSize(scaledFont(11, this.fontScale))
            .fontFamily('HarmonyOS Sans Mono')
            .fontColor($r('app.color.text_primary'))
            .width('100%')
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Auto)
        .align(Alignment.TopStart)
      }
      .width('86%')
      .constraintSize({ maxWidth: 420 })
      .height(340)
      .padding(14)
      .borderRadius(14)
      .backgroundColor($r('app.color.bg_surface'))
      .border({ width: 1, color: $r('app.color.border_default') })
      .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 8 })
      // 卡片上的点击不落到遮罩上（没有阻止冒泡的开关，用空 onClick 挡住）
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .transition(this.overlayTransition())
  }
}
