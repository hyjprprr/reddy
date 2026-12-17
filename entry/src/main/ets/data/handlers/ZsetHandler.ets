import { CangjieWireNode } from '../../cj/CangjieBridge';
import {
  PageRequest, ValueView, ValueRow, WriteOp, W_ADD, W_UPDATE, W_REMOVE, W_INCR, W_TTL,
  T_ZSET, T_GEO, SIZE_COUNT, ORDER_MEMBER
} from '../DataTypes';
import { at, intOf, itemsOf, textOf, numOf, errorText, isError, pairsOf, scoreText } from '../RespRead';
import { ValueHandler } from '../Handler';
import { decodeGeoScore, formatCoord, GeoPoint } from '../Detect';

/**
 * zset 视图。
 *
 * 两种排序维度对应两条命令路径：
 * - 按分值：`ZRANGE ... WITHSCORES`（可以带 `REV`）；
 * - 按成员：`ZRANGEBYLEX`，要求所有分值相同才有字典序意义，否则 Redis 的结果是未定义的。
 *   这一点不隐藏：成员排序时在 `note` 里说明前提，用户看到顺序不对时能知道原因。
 *
 * RESP2 与 RESP3 的 `WITHSCORES` 形状不同：前者是扁平 `[m1,s1,m2,s2]`，
 * 后者是嵌套 `[[m1,s1],[m2,s2]]`。只兼容一种，换个协议版本整个视图就错位。
 */
export class ZsetHandler extends ValueHandler {
  id(): string {
    return T_ZSET;
  }

  label(): string {
    return 'ZSet';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['ZCARD', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const start: number = page.offset;
    const stop: number = page.offset + page.limit - 1;
    if (page.order === ORDER_MEMBER) {
      return [
        ['ZCARD', key],
        ['ZRANGEBYLEX', key, '-', '+', 'LIMIT', start.toString(), page.limit.toString()]
      ];
    }
    const range: string[] = ['ZRANGE', key, start.toString(), stop.toString(), 'WITHSCORES'];
    if (page.desc) {
      range.push('REV');
    }
    return [['ZCARD', key], range];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_ZSET);
    view.label = this.label();
    view.columns = ['#', '成员', '分值'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const total: number = intOf(replies[0]);
    view.total = total;
    const range: CangjieWireNode | null = at(replies, 1);
    if (range === null) {
      return view;
    }
    if (isError(range)) {
      view.note = errorText(range);
      return view;
    }
    const items: CangjieWireNode[] = itemsOf(range);

    if (page.order === ORDER_MEMBER) {
      for (let i: number = 0; i < items.length; i++) {
        const member: string = textOf(items[i]);
        view.rows.push(new ValueRow(member, [(page.offset + i + 1).toString(), member, ''], true));
      }
      view.note = '按成员字典序；该顺序仅在全部成员分值相同时有定义';
    } else {
      const pairs: CangjieWireNode[][] = this.withScores(items);
      for (let i: number = 0; i < pairs.length; i++) {
        const member: string = textOf(pairs[i][0]);
        const score: string = scoreText(numOf(pairs[i][1]));
        const rank: number = page.desc ? total - page.offset - i : page.offset + i + 1;
        view.rows.push(new ValueRow(member, [rank.toString(), member, score], true));
      }
      if (page.desc) {
        view.note = '按分值倒序';
      }
    }
    view.hasMore = page.offset + view.rows.length < total;
    view.cursor = view.hasMore ? (page.offset + view.rows.length).toString() : '';
    return view;
  }

  /** 把两种应答形状统一成 `[成员, 分值]` 列表。 */
  withScores(items: CangjieWireNode[]): CangjieWireNode[][] {
    if (items.length > 0 && items[0].t === 'array') {
      const nested: CangjieWireNode[][] = [];
      for (let i: number = 0; i < items.length; i++) {
        const pair: CangjieWireNode[] = itemsOf(items[i]);
        if (pair.length >= 2) {
          nested.push([pair[0], pair[1]]);
        }
      }
      return nested;
    }
    return pairsOf(items);
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD || op.kind === W_UPDATE) {
      return op.score.length > 0 ? [['ZADD', op.key, op.score, op.field]] : [];
    }
    if (op.kind === W_INCR) {
      return [['ZINCRBY', op.key, op.value, op.field]];
    }
    if (op.kind === W_REMOVE) {
      return [['ZREM', op.key, op.field]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }
}

/**
 * geo 视图（底层是 zset）。
 *
 * 只把分值解成经纬度列表，不渲染任何在线底图：地图瓦片涉及坐标偏移与合规问题，
 * 而这里要回答的问题只是「这个成员在哪儿」，坐标数字足够且不会误导。
 * geohash 是有损的（约 0.6 米），界面固定显示 6 位小数，不假装更精确。
 */
export class GeoHandler extends ValueHandler {
  id(): string {
    return T_GEO;
  }

  label(): string {
    return 'Geo（底层 zset）';
  }

  sizeKind(): string {
    return SIZE_COUNT;
  }

  sizeCommand(key: string): string[] {
    return ['ZCARD', key];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    const start: number = page.offset;
    const stop: number = page.offset + page.limit - 1;
    return [
      ['ZCARD', key],
      ['ZRANGE', key, start.toString(), stop.toString(), 'WITHSCORES']
    ];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_GEO);
    view.label = this.label();
    view.columns = ['成员', '经度', '纬度'];
    if (isError(replies[0])) {
      view.note = errorText(replies[0]);
      return view;
    }
    const total: number = intOf(replies[0]);
    view.total = total;
    const range: CangjieWireNode | null = at(replies, 1);
    if (range === null) {
      return view;
    }
    if (isError(range)) {
      view.note = errorText(range);
      return view;
    }
    const pairs: CangjieWireNode[][] = new ZsetHandler().withScores(itemsOf(range));
    for (let i: number = 0; i < pairs.length; i++) {
      const member: string = textOf(pairs[i][0]);
      const point: GeoPoint = decodeGeoScore(numOf(pairs[i][1]));
      if (!point.ok) {
        view.rows.push(new ValueRow(member, [member, '—', '—'], false));
        continue;
      }
      view.rows.push(new ValueRow(member, [member, formatCoord(point.lon), formatCoord(point.lat)], true));
    }
    view.hasMore = page.offset + view.rows.length < total;
    view.cursor = view.hasMore ? (page.offset + view.rows.length).toString() : '';
    view.note = '经纬度为服务端 geohash 解码结果，不加载在线底图';
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    if (op.kind === W_ADD || op.kind === W_UPDATE) {
      // value 承载经度、lat 承载纬度：GEOADD 的参数顺序是 经度 纬度 成员
      return op.value.length > 0 && op.lat.length > 0
        ? [['GEOADD', op.key, op.value, op.lat, op.field]] : [];
    }
    if (op.kind === W_REMOVE) {
      return [['ZREM', op.key, op.field]];
    }
    if (op.kind === W_TTL) {
      return [op.ttlSeconds > 0 ? ['EXPIRE', op.key, op.ttlSeconds.toString()] : ['PERSIST', op.key]];
    }
    return [];
  }

  /**
   * 半径查询。
   *
   * `FROMMEMBER` 而不是 `FROMLONLAT`：用户从列表里点某个成员，语义就是「以它为中心」。
   * 显式 `ASC`：默认顺序不保证，界面要显示「最近的在最前」就必须写出来。
   */
  searchPlan(key: string, member: string, radiusKm: number): string[][] {
    return [['GEOSEARCH', key, 'FROMMEMBER', member, 'BYRADIUS',
      radiusKm.toString(), 'km', 'ASC', 'WITHCOORD']];
  }

  /** 解 `GEOSEARCH ... WITHCOORD`：`[[成员, [经度, 纬度]], …]`。 */
  decodeSearch(replies: CangjieWireNode[]): ValueView {
    const view: ValueView = ValueView.empty(T_GEO);
    view.label = 'Geo 半径查询';
    view.columns = ['成员', '经度', '纬度'];
    const reply: CangjieWireNode | null = at(replies, 0);
    if (reply === null) {
      return view;
    }
    if (isError(reply)) {
      view.note = errorText(reply);
      return view;
    }
    const items: CangjieWireNode[] = itemsOf(reply);
    for (let i: number = 0; i < items.length; i++) {
      const pair: CangjieWireNode[] = itemsOf(items[i]);
      if (pair.length < 2) {
        continue;
      }
      const member: string = textOf(pair[0]);
      const coord: CangjieWireNode[] = itemsOf(pair[1]);
      if (coord.length < 2) {
        continue;
      }
      view.rows.push(new ValueRow(member, [member, formatCoord(numOf(coord[0])),
        formatCoord(numOf(coord[1]))], false));
    }
    view.total = view.rows.length;
    view.note = '按距离升序，仅展示坐标，不加载在线底图';
    return view;
  }
}
