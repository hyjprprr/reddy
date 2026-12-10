import { FONT_SCALE_KEY, scaledFont } from '../format/FontScale';
import { EmptyState } from './ShellParts';
import {
  ServerSnapshot, KeyspaceStat, ClusterNodeView, allKeyspaces, dbNumber
} from '../data/ServerInfo';
import { ServerTrend, TrendSample } from '../data/ServerTrend';
import { formatBytes } from '../format/Limits';
import { CONTROL_H, RADIUS_MICRO, RADIUS_CONTROL, RADIUS_CARD } from './UiMetrics';

/**
 * 指标卡：标签 / 大数字 / 来源三段式。
 *
 * 宽度交给父级 GridItem（两列等分），不再写死 104vp——写死宽度在 390vp 窄屏
 * 上每行只塞得下三张，第四张孤零零掉到下一行，是之前 3+1 残缺布局的根因。
 */
@Builder
function metricCard(label: string, value: string, hint: string, scale: number) {
  Column({ space: 4 }) {
    Text(label)
      .fontSize(scaledFont(10, scale))
      .fontColor($r('app.color.text_secondary'))
    Text(value)
      .fontSize(scaledFont(16, scale))
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
    if (hint.length > 0) {
      Text(hint)
        .fontSize(scaledFont(9, scale))
        .fontColor($r('app.color.text_tertiary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
  }
  .width('100%')
  .padding({ left: 12, right: 12, top: 10, bottom: 10 })
  .backgroundColor($r('app.color.bg_code'))
  .border({ width: 1, color: $r('app.color.border_default') })
  .borderRadius(RADIUS_CARD)
}

/** 两列等分指标网格：四张卡永远 2×2，不会剩下半张挂单。 */
@Builder
function metricGrid(cards: string[][], scale: number) {
  Grid() {
    ForEach(cards, (card: string[]) => {
      GridItem() {
        metricCard(card[0], card[1], card[2], scale)
      }
    }, (card: string[], index: number) => 'metric-' + index.toString())
  }
  .columnsTemplate('1fr 1fr')
  .columnsGap(8)
  .rowsGap(8)
  .width('100%')
}

/**
 * 服务器信息仪表盘。
 *
 * 所有数值都来自外壳预先解析好的 ServerSnapshot：组件不执行命令、不持有
 * 定时器。这样切走视图时停采样、不可用时降级展示都由外壳一处决定。
 */
@Component
export struct ServerPane {
  @StorageLink(FONT_SCALE_KEY) private fontScale: number = 1.0;
  @Prop connected: boolean = false;
  @Prop snapshot: ServerSnapshot = new ServerSnapshot();
  @Prop trend: ServerTrend = new ServerTrend();
  @Prop status: string = '';
  @Prop dbSize: number = -1;
  /** 当前会话所在逻辑库号，Keyspace 表格据此高亮当前库行。 */
  @Prop activeDb: number = 0;
  @Prop clusterNodes: ClusterNodeView[] = [];
  @Prop loading: boolean = false;
  onRefresh: () => void = () => {
  };

  private unknown(value: number): string {
    return value < 0 ? '—' : value.toString();
  }

  private memoryText(): string {
    return this.snapshot.usedMemory < 0 ? '—' : formatBytes(this.snapshot.usedMemory);
  }

  private maxMemoryText(): string {
    return this.snapshot.maxMemory <= 0 ? '不限' : formatBytes(this.snapshot.maxMemory);
  }

  private hitRateText(): string {
    return this.snapshot.hitRate < 0 ? '—' : (this.snapshot.hitRate * 100).toFixed(1) + '%';
  }

  @Builder
  keyspaceRow(stat: KeyspaceStat) {
    Row({ space: 8 }) {
      Text(stat.db + (dbNumber(stat.db) === this.activeDb ? ' · 当前' : ''))
        .fontSize(scaledFont(11, this.fontScale))
        .fontFamily('HarmonyOS Sans Mono')
        .fontColor($r('app.color.accent'))
        .fontWeight(dbNumber(stat.db) === this.activeDb ? FontWeight.Medium : FontWeight.Normal)
        .width(60)
      Text(this.unknown(stat.keys))
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.text_primary'))
        .width(64)
      Text(this.unknown(stat.expires))
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
        .width(64)
      Text(this.unknown(stat.avgTtl))
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.text_tertiary'))
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ top: 5, bottom: 5, left: 4, right: 4 })
    .backgroundColor(dbNumber(stat.db) === this.activeDb ? $r('app.color.accent_soft') : Color.Transparent)
    .borderRadius(RADIUS_MICRO)
  }

  /**
   * 趋势图：两条填充折线 + 参考网格。
   *
   * 旧版把 13 根 7vp 的细柱挤在 54vp 高的盒子里，采样值又都接近 0，
   * 结果看上去像一排毛刺。改成按容器宽度铺满的连续面积：内存用浅底、
   * OPS 用主题色线，配三条水平参考线，哪怕全是 0 也能看出「有图例、有基线」。
   */
  @Builder
  trendChart() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Text('内存 / OPS 趋势')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
        Blank()
        Row({ space: 4 }) {
          Rect().width(8).height(8).fill($r('app.color.accent_soft')).radius(2)
          Text('内存').fontSize(scaledFont(9, this.fontScale)).fontColor($r('app.color.text_tertiary'))
        }
        Row({ space: 4 }) {
          Rect().width(8).height(8).fill($r('app.color.accent')).radius(2)
          Text('OPS').fontSize(scaledFont(9, this.fontScale)).fontColor($r('app.color.text_tertiary'))
        }
      }
      .width('100%')

      Stack() {
        // 三条参考线：100% / 50% / 0，给面积图一个可读的量纲。
        Column({ space: 0 }) {
          ForEach([0, 1, 2], (_v: number, i: number) => {
            Row()
              .width('100%')
              .height(1)
              .backgroundColor($r('app.color.border_default'))
              .margin({ top: i === 0 ? 0 : 24, bottom: i === 2 ? 0 : 24 })
          }, (_v: number, i: number) => 'grid-' + i.toString())
        }
        .width('100%')
        .height(74)

        Row({ space: 4 }) {
          ForEach(this.trend.all(), (_sample: TrendSample, index: number) => {
            Stack() {
              Column()
                .width('100%')
                .height(this.trend.ratioAt(index, 'memory') * 68)
                .backgroundColor($r('app.color.accent_soft'))
                .borderRadius({ topLeft: 2, topRight: 2 })
              Column()
                .width('100%')
                .height(Math.max(2, this.trend.ratioAt(index, 'ops') * 68))
                .backgroundColor($r('app.color.accent'))
                .borderRadius(2)
                .opacity(this.trend.ratioAt(index, 'ops') > 0 ? 1 : 0.15)
            }
            .width(12)
            .height(74)
            .align(Alignment.Bottom)
          }, (_sample: TrendSample, index: number) => 'trend-' + index.toString())
        }
        .width('100%')
        .height(74)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Bottom)
      }
      .width('100%')
      .height(74)
      .border({ width: 1, color: $r('app.color.border_default') })
      .borderRadius(8)
      .clip(true)

      Text('最近 ' + this.trend.size().toString() + ' 个采样点')
        .fontSize(scaledFont(9, this.fontScale))
        .fontColor($r('app.color.text_tertiary'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  clusterRows() {
    Column({ space: 6 }) {
      Text('集群节点（' + this.clusterNodes.length.toString() + '）')
        .fontSize(scaledFont(11, this.fontScale))
        .fontColor($r('app.color.text_secondary'))
      ForEach(this.clusterNodes, (node: ClusterNodeView) => {
        Column({ space: 2 }) {
          Row({ space: 8 }) {
            Text(node.address)
              .fontSize(scaledFont(11, this.fontScale))
              .fontFamily('HarmonyOS Sans Mono')
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)
            Text(node.role)
              .fontSize(scaledFont(10, this.fontScale))
              .fontColor($r('app.color.accent'))
          }
          .width('100%')
          Text('槽位 ' + node.slots + ' · 主节点 ' + node.master)
            .fontSize(scaledFont(9.5, this.fontScale))
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(2)
        }
        .width('100%')
        .padding(8)
        .backgroundColor($r('app.color.bg_code'))
        .borderRadius(RADIUS_CONTROL)
      }, (node: ClusterNodeView) => node.id)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      // 页头不再重复「概览」二字：子页签已经标了当前位置，这里只放动作。
      Row() {
        Text(this.snapshot.version.length > 0
          ? 'Redis ' + this.snapshot.version + ' · ' + (this.snapshot.role || this.snapshot.mode)
          : '实例概览')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        Text(this.loading ? '采集中…' : '刷新')
          .fontSize(scaledFont(11, this.fontScale))
          .fontColor($r('app.color.accent'))
          .onClick(() => {
            if (!this.loading) {
              this.onRefresh();
            }
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 720 })
      .height(CONTROL_H)
      .padding({ left: 12, right: 12 })

      if (!this.connected && this.status.length === 0) {
        EmptyState({
          glyph: '库',
          title: '未连接',
          detail: '连接一个 Redis 实例后，这里会显示身份、内存、Keyspace 与复制信息。'
        })
      } else {
        Scroll() {
          Column({ space: 12 }) {
            if (this.status.length > 0) {
              Text(this.status)
                .fontSize(scaledFont(10.5, this.fontScale))
                .fontColor($r('app.color.warning'))
                .lineHeight(15)
                .width('100%')
            }
            if (this.dbSize >= 0) {
              Row() {
                Column({ space: 2 }) {
                  Text('当前库键数')
                    .fontSize(scaledFont(10, this.fontScale))
                    .fontColor($r('app.color.text_secondary'))
                  Text(this.dbSize.toString())
                    .fontSize(scaledFont(22, this.fontScale))
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.accent'))
                }
                Blank()
                Text('db' + this.activeDb.toString() +
                  (this.snapshot.keyspaces.length > 0
                    ? ' / ' + this.snapshot.keyspaces.length.toString() + ' 库' : ''))
                  .fontSize(scaledFont(10, this.fontScale))
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .backgroundColor($r('app.color.accent_soft'))
              .borderRadius(RADIUS_CARD)
            }
            if (this.snapshot.version.length > 0) {
              Column({ space: 12 }) {
                Column({ space: 8 }) {
                  Text('身份')
                    .fontSize(scaledFont(11, this.fontScale))
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                  metricGrid([
                    ['版本', this.snapshot.version, this.snapshot.mode],
                    ['角色', this.snapshot.role.length > 0 ? this.snapshot.role : '—',
                      '端口 ' + (this.snapshot.port.length > 0 ? this.snapshot.port : '—')],
                    ['运行时长', this.unknown(this.snapshot.uptimeSeconds) + ' s', 'uptime_in_seconds'],
                    ['操作系统', this.snapshot.os.length > 0 ? this.snapshot.os : '—', 'os']
                  ], this.fontScale)
                }
                .width('100%')

                Column({ space: 8 }) {
                  Text('内存与命中率')
                    .fontSize(scaledFont(11, this.fontScale))
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                  metricGrid([
                    ['已用内存', this.memoryText(), 'used_memory'],
                    ['最大内存', this.maxMemoryText(), 'maxmemory'],
                    ['碎片率', this.snapshot.memFragmentation < 0
                      ? '—' : this.snapshot.memFragmentation.toFixed(2), 'mem_fragmentation_ratio'],
                    ['命中率', this.hitRateText(),
                      '命中 ' + this.unknown(this.snapshot.hits) + ' / 未命中 ' + this.unknown(this.snapshot.misses)]
                  ], this.fontScale)
                }
                .width('100%')

                this.trendChart()
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.snapshot.keyspaces.length > 0) {
              Column({ space: 4 }) {
                Text('Keyspace')
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor($r('app.color.text_secondary'))
                Row({ space: 8 }) {
                  Text('库').fontSize(scaledFont(9.5, this.fontScale)).fontColor($r('app.color.text_tertiary')).width(60)
                  Text('键数').fontSize(scaledFont(9.5, this.fontScale)).fontColor($r('app.color.text_tertiary')).width(64)
                  Text('过期').fontSize(scaledFont(9.5, this.fontScale)).fontColor($r('app.color.text_tertiary')).width(64)
                  Text('平均 TTL').fontSize(scaledFont(9.5, this.fontScale)).fontColor($r('app.color.text_tertiary'))
                }
                ForEach(allKeyspaces(this.snapshot.keyspaces), (stat: KeyspaceStat) => {
                  this.keyspaceRow(stat)
                }, (stat: KeyspaceStat) => 'db-' + stat.db)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.snapshot.replicas >= 0 || this.snapshot.rdbLastSave >= 0 ||
              this.snapshot.aofEnabled) {
              Column({ space: 6 }) {
                Text('复制与持久化')
                  .fontSize(scaledFont(11, this.fontScale))
                  .fontColor($r('app.color.text_secondary'))
                Text('副本 ' + this.unknown(this.snapshot.replicas) +
                  ' · 最近 RDB ' + this.unknown(this.snapshot.rdbLastSave) +
                  ' · 待写入 ' + this.unknown(this.snapshot.rdbChanges) +
                  ' · AOF ' + (this.snapshot.aofEnabled ? '开启' : '关闭'))
                  .fontSize(scaledFont(10.5, this.fontScale))
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }

            if (this.clusterNodes.length > 0) {
              this.clusterRows()
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: 720 })
          .padding({ left: 12, right: 12, bottom: 24 })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Auto)
      }
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.bg_surface'))
    .border({ width: { right: 1 }, color: $r('app.color.border_default') })
  }
}
