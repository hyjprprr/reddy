import { CangjieWireNode } from '../cj/CangjieBridge';
import { ValueHandler } from './Handler';
import {
  PageRequest, ValueView, WriteOp, T_STRING, T_HASH, T_LIST, T_SET, T_ZSET, T_STREAM,
  T_BITMAP, T_HLL, T_GEO, T_JSON, T_UNKNOWN, SIZE_UNKNOWN
} from './DataTypes';
import { isHllHead, looksBinary, looksLikeGeoScore } from './Detect';
import { StringHandler, JsonHandler } from './handlers/StringHandler';
import { HashHandler } from './handlers/HashHandler';
import { ListHandler } from './handlers/ListHandler';
import { SetHandler } from './handlers/SetHandler';
import { ZsetHandler, GeoHandler } from './handlers/ZsetHandler';
import { StreamHandler } from './handlers/StreamHandler';
import { BitmapHandler, HllHandler } from './handlers/BitmapHandler';

/** 判定逻辑类型所需的样本：只有少量字节与首个分值，绝不拉全量值。 */
export class TypeSample {
  /** string 的头部字节，用于认 `HYLL` 魔数与二进制特征。 */
  headBytes: Uint8Array | null = null;
  /** zset 前几个分值，仅用于「是否建议按 geo 查看」。 */
  scores: number[] = [];
}

/**
 * 类型注册表。
 *
 * 分派规则按「证据强度」排序，宁可不识别也不要识别错：
 * - `HYLL` 魔数 → HLL，这是唯一强证据；
 * - 含控制字节的 string → 位图（启发式，可能误判，因此界面允许切回文本）；
 * - geo 不自动判定。任何整数 zset 分值都能「解码」成经纬度，
 *   毫秒时间戳分值会被解成非洲西海岸的某个点——自动判定必然误伤。
 *   因此 geo 只能由用户显式切换，注册表只提供 `GEO` 的入口。
 */
export class HandlerRegistry {
  private readonly hasJson: boolean;
  private readonly stringHandler: StringHandler = new StringHandler();
  private readonly jsonHandler: JsonHandler = new JsonHandler();
  private readonly hashHandler: HashHandler = new HashHandler();
  private readonly listHandler: ListHandler = new ListHandler();
  private readonly setHandler: SetHandler = new SetHandler();
  private readonly zsetHandler: ZsetHandler = new ZsetHandler();
  private readonly geoHandler: GeoHandler = new GeoHandler();
  private readonly streamHandler: StreamHandler = new StreamHandler();
  private readonly bitmapHandler: BitmapHandler = new BitmapHandler();
  private readonly hllHandler: HllHandler = new HllHandler();
  private readonly unknownHandler: UnknownHandler = new UnknownHandler();

  constructor(hasJson: boolean) {
    this.hasJson = hasJson;
  }

  /**
   * 按 TYPE / 编码 / 样本分派。
   *
   * `override` 非空时直接采用（用户在详情页手动选择「按 geo 查看」或「按文本查看」）。
   * 手动选择优先于自动判定，是这类启发式识别唯一可靠的安全阀。
   */
  resolve(rawType: string, encoding: string, sample: TypeSample, override: string): ValueHandler {
    if (override.length > 0) {
      const chosen: ValueHandler | null = this.byId(override);
      if (chosen !== null) {
        return chosen;
      }
    }
    if (rawType === T_STRING) {
      if (sample.headBytes !== null && isHllHead(sample.headBytes)) {
        return this.hllHandler;
      }
      if (sample.headBytes !== null && looksBinary(sample.headBytes)) {
        return this.bitmapHandler;
      }
      return this.stringHandler;
    }
    if (rawType === T_HASH) {
      return this.hashHandler;
    }
    if (rawType === T_LIST) {
      return this.listHandler;
    }
    if (rawType === T_SET) {
      return this.setHandler;
    }
    if (rawType === T_ZSET) {
      return this.zsetHandler;
    }
    if (rawType === T_STREAM) {
      return this.streamHandler;
    }
    // KeyMetaReader 会把 TYPE 统一转小写，这里必须按小写匹配，
    // 否则 RedisJSON 的 ReJSON-RL 永远落到 unknown，用户看到「暂不支持」却无从下手。
    const lowered: string = rawType.toLowerCase();
    if (lowered === 'rejson-rl' || lowered === 'json' || lowered === 'rejson') {
      return this.hasJson ? this.jsonHandler : this.unknownHandler;
    }
    return this.unknownHandler;
  }

  /** 界面的视图切换只认这个：给什么 id 就出什么 handler，不再做类型推断。 */
  byId(id: string): ValueHandler | null {
    if (id === T_STRING) {
      return this.stringHandler;
    }
    if (id === T_JSON) {
      return this.jsonHandler;
    }
    if (id === T_HASH) {
      return this.hashHandler;
    }
    if (id === T_LIST) {
      return this.listHandler;
    }
    if (id === T_SET) {
      return this.setHandler;
    }
    if (id === T_ZSET) {
      return this.zsetHandler;
    }
    if (id === T_GEO) {
      return this.geoHandler;
    }
    if (id === T_STREAM) {
      return this.streamHandler;
    }
    if (id === T_BITMAP) {
      return this.bitmapHandler;
    }
    if (id === T_HLL) {
      return this.hllHandler;
    }
    return null;
  }

  /**
   * 是否值得提示「这个 zset 看起来像地理集合」。只提示，不自动切换。
   *
   * 加了 `1e9` 下限：普通 zset 的分值多是 1、2、100 这类小整数，
   * 它们同样能「解码」出合法经纬度，但那种提示只是噪声。
   * 即使如此仍会误报（毫秒时间戳分值约 1.7e12），所以它只是提示，用户点一下即可回到 zset 视图。
   */
  static geoSuggestion(sample: TypeSample): boolean {
    if (sample.scores.length === 0) {
      return false;
    }
    for (let i: number = 0; i < sample.scores.length; i++) {
      if (!looksLikeGeoScore(sample.scores[i]) || sample.scores[i] < 1000000000) {
        return false;
      }
    }
    return true;
  }
}

/**
 * 未知类型（含未安装模块的类型）的兜底。
 *
 * 不认识的类型仍然要能删、能看 TTL——否则模型键、Search 索引这类键在界面上
 * 就变成「点不动」，用户只能去命令行处理。读路径明确告知不支持，写路径拒绝。
 */
export class UnknownHandler extends ValueHandler {
  id(): string {
    return T_UNKNOWN;
  }

  label(): string {
    return '未知类型';
  }

  sizeKind(): string {
    return SIZE_UNKNOWN;
  }

  sizeCommand(key: string): string[] {
    return [];
  }

  readPlan(key: string, page: PageRequest): string[][] {
    return [['TYPE', key]];
  }

  decode(replies: CangjieWireNode[], page: PageRequest): ValueView {
    const view: ValueView = ValueView.empty(T_UNKNOWN);
    view.label = this.label();
    view.note = '暂不支持该类型的内容视图，可查看元信息或删除该键';
    return view;
  }

  writePlan(op: WriteOp): string[][] {
    return [];
  }
}
