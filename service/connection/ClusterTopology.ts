import {
  RespValue, RespArray, RespBulk, RespInteger, RespErrorReply
} from '../../protocol/resp/RespValue.ts';
import { utf8Encode } from '../../protocol/resp/Utf8.ts';

/**
 * 集群拓扑：槽位计算、`CLUSTER SLOTS` 解析、重定向解析。
 *
 * 这些全部是纯函数/纯数据，不碰 socket，因此可以在 Node 里直接跑单测——
 * 槽位算错会表现为「某些键永远 MOVED」，在没有 3 主 3 从环境时，
 * 单测是唯一能提前发现这类错误的地方。
 */

export const SLOT_COUNT: number = 16384;

export class NodeAddress {
  host: string = '';
  port: number = 0;

  key(): string {
    return this.host + ':' + this.port.toString();
  }
}

export class SlotRange {
  start: number = 0;
  end: number = 0;
  host: string = '';
  port: number = 0;
}

export class Redirect {
  /** `'MOVED'` 或 `'ASK'`。 */
  kind: string = 'MOVED';
  slot: number = 0;
  host: string = '';
  port: number = 0;
}

/**
 * CRC16/XMODEM，与 Redis 的 `keyHashSlot` 完全一致。
 *
 * 必须按 UTF-8 字节算：`crc16("键")` 用 UTF-16 码元算出来的值和 Redis 不同，
 * 中文键会全部落到错误的节点上。
 */
export function crc16(text: string): number {
  const bytes: Uint8Array = utf8Encode(text);
  let crc: number = 0;
  for (let i: number = 0; i < bytes.length; i++) {
    crc ^= (bytes[i] & 0xff) << 8;
    for (let bit: number = 0; bit < 8; bit++) {
      crc = (crc & 0x8000) !== 0 ? ((crc << 1) ^ 0x1021) & 0xffff : (crc << 1) & 0xffff;
    }
  }
  return crc & 0xffff;
}

/**
 * 键所属槽位。支持 hash tag：`{user}:1` 与 `{user}:2` 同槽，
 * 这是集群里唯一能保证多键命令合法的写法，不算支持就等于不支持多键。
 */
export function slotOf(key: string): number {
  let hashed: string = key;
  const open: number = key.indexOf('{');
  if (open >= 0) {
    const close: number = key.indexOf('}', open + 1);
    if (close > open + 1) {
      hashed = key.substring(open + 1, close);
    }
  }
  return crc16(hashed) % SLOT_COUNT;
}

/** 命令是否携带键、键在第几个参数。返回 -1 表示「无键，随便找一台」。 */
export function keyIndex(args: string[]): number {
  if (args.length < 2) {
    return -1;
  }
  const name: string = args[0].toUpperCase();
  // 脚本按 numkeys 声明：EVAL <script> <numkeys> <key...>
  if (name === 'EVAL' || name === 'EVALSHA' || name === 'FCALL' || name === 'FCALL_RO') {
    if (args.length < 4) {
      return -1;
    }
    const numkeys: number = parseInt(args[2], 10);
    return isFinite(numkeys) && numkeys > 0 ? 3 : -1;
  }
  if (NO_KEY_COMMANDS.indexOf(name) >= 0) {
    return -1;
  }
  return 1;
}

/** 不需要键、也无法路由到特定节点的命令：交给入口节点执行。 */
const NO_KEY_COMMANDS: string[] = [
  'PING', 'INFO', 'DBSIZE', 'COMMAND', 'CLIENT', 'CLUSTER', 'CONFIG', 'SELECT',
  'SCAN', 'KEYS', 'RANDOMKEY', 'LASTSAVE', 'TIME', 'ECHO', 'WAIT', 'SLOWLOG',
  'MEMORY', 'DEBUG', 'ACL', 'SCRIPT', 'FUNCTION', 'FLUSHDB', 'FLUSHALL',
  'MONITOR', 'SUBSCRIBE', 'PSUBSCRIBE', 'UNSUBSCRIBE', 'PUNSUBSCRIBE',
  'PUBLISH', 'SPUBLISH', 'SSUBSCRIBE', 'SUNSUBSCRIBE', 'LATENCY'
];

/** 取命令的「路由键」；无键命令返回 null。 */
export function routeKey(args: string[]): string | null {
  const index: number = keyIndex(args);
  return index < 0 || index >= args.length ? null : args[index];
}

function asArray(value: RespValue): RespArray | null {
  return value instanceof RespArray ? value as RespArray : null;
}

function asText(value: RespValue): string {
  return value instanceof RespBulk ? (value as RespBulk).text() : '';
}

function asInt(value: RespValue): number {
  return value instanceof RespInteger ? (value as RespInteger).value : -1;
}

/**
 * 解析 `CLUSTER SLOTS`。
 *
 * 格式：`[[start, end, [ip, port, id], [replica...]], ...]`。
 * 副本节点不参与路由（只写主节点），解析时只取第三项。
 * 空 host 表示「与当前连接同地址」，这是集群在 NAT 下的常见返回，
 * 由调用方用入口地址兜底。
 */
export function parseClusterSlots(reply: RespValue): SlotRange[] {
  const out: SlotRange[] = [];
  const list: RespArray | null = asArray(reply);
  if (list === null) {
    return out;
  }
  for (let i: number = 0; i < list.items.length; i++) {
    const row: RespArray | null = asArray(list.items[i]);
    if (row === null || row.items.length < 3) {
      continue;
    }
    const start: number = asInt(row.items[0]);
    const end: number = asInt(row.items[1]);
    const master: RespArray | null = asArray(row.items[2]);
    if (start < 0 || end < start || master === null || master.items.length < 2) {
      continue;
    }
    const range: SlotRange = new SlotRange();
    range.start = start;
    range.end = end;
    range.host = asText(master.items[0]);
    range.port = asInt(master.items[1]);
    if (range.port <= 0) {
      continue;
    }
    out.push(range);
  }
  return out;
}

/** 解析 `-MOVED 3999 host:port` / `-ASK 3999 host:port`。 */
export function parseRedirect(reply: RespValue): Redirect | null {
  if (!(reply instanceof RespErrorReply)) {
    return null;
  }
  const message: string = (reply as RespErrorReply).message.trim();
  let kind: string = '';
  let rest: string = '';
  if (message.startsWith('MOVED ')) {
    kind = 'MOVED';
    rest = message.substring(6);
  } else if (message.startsWith('ASK ')) {
    kind = 'ASK';
    rest = message.substring(4);
  } else {
    return null;
  }
  const space: number = rest.indexOf(' ');
  if (space <= 0) {
    return null;
  }
  const slot: number = parseInt(rest.substring(0, space), 10);
  if (!isFinite(slot) || slot < 0 || slot >= SLOT_COUNT) {
    return null;
  }
  const address: string = rest.substring(space + 1).trim();
  const colon: number = address.lastIndexOf(':');
  if (colon <= 0) {
    return null;
  }
  const port: number = parseInt(address.substring(colon + 1), 10);
  if (!isFinite(port) || port <= 0) {
    return null;
  }
  const redirect: Redirect = new Redirect();
  redirect.kind = kind;
  redirect.slot = slot;
  redirect.host = address.substring(0, colon);
  redirect.port = port;
  return redirect;
}

/**
 * 槽位表。
 *
 * 用三个平行数组而不是 16384 长度的数组：集群通常只有几十个区间，
 * 线性扫描几次比较远比每台设备常驻一个 16K 的数组划算，而且
 * `MOVED` 引起的局部改写在区间结构上更容易表达（劈开一段即可）。
 */
export class ClusterTable {
  private ranges: SlotRange[] = [];

  replace(ranges: SlotRange[]): void {
    const sorted: SlotRange[] = ranges.slice();
    sorted.sort((a: SlotRange, b: SlotRange) => a.start - b.start);
    this.ranges = sorted;
  }

  clear(): void {
    this.ranges = [];
  }

  size(): number {
    return this.ranges.length;
  }

  all(): SlotRange[] {
    return this.ranges;
  }

  /** 槽位对应的主节点；表里没有这段时返回 null（调用方回落到入口节点）。 */
  masterFor(slot: number): NodeAddress | null {
    for (let i: number = 0; i < this.ranges.length; i++) {
      const range: SlotRange = this.ranges[i];
      if (slot >= range.start && slot <= range.end) {
        const node: NodeAddress = new NodeAddress();
        node.host = range.host;
        node.port = range.port;
        return node;
      }
    }
    return null;
  }

  /**
   * 应用一条 MOVED：把该槽位改判到新地址。
   *
   * 只改这一个槽：MOVED 的语义就是「这个键的槽现在在那边」，
   * 顺手把整段都改过去会在迁移过程中把尚未搬完的槽也指错。
   */
  applyMoved(slot: number, host: string, port: number): void {
    for (let i: number = 0; i < this.ranges.length; i++) {
      const range: SlotRange = this.ranges[i];
      if (slot < range.start || slot > range.end) {
        continue;
      }
      if (range.start === slot && range.end === slot) {
        range.host = host;
        range.port = port;
        return;
      }
      const replacement: SlotRange[] = [];
      if (range.start < slot) {
        const left: SlotRange = new SlotRange();
        left.start = range.start;
        left.end = slot - 1;
        left.host = range.host;
        left.port = range.port;
        replacement.push(left);
      }
      const single: SlotRange = new SlotRange();
      single.start = slot;
      single.end = slot;
      single.host = host;
      single.port = port;
      replacement.push(single);
      if (range.end > slot) {
        const right: SlotRange = new SlotRange();
        right.start = slot + 1;
        right.end = range.end;
        right.host = range.host;
        right.port = range.port;
        replacement.push(right);
      }
      // 不用 splice(...spread)：改写成显式拼接，行为更可预测
      const next: SlotRange[] = [];
      for (let n: number = 0; n < i; n++) {
        next.push(this.ranges[n]);
      }
      for (let n: number = 0; n < replacement.length; n++) {
        next.push(replacement[n]);
      }
      for (let n: number = i + 1; n < this.ranges.length; n++) {
        next.push(this.ranges[n]);
      }
      this.ranges = next;
      return;
    }
    // 表里没有这个槽（刚扩容/表过期）：补一条单槽记录，下次仍会以 MOVED 修正
    const extra: SlotRange = new SlotRange();
    extra.start = slot;
    extra.end = slot;
    extra.host = host;
    extra.port = port;
    this.ranges.push(extra);
  }
}
