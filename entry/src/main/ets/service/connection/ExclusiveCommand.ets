import { RespValue, RespPush, RespArray, RespBulk, RespSimple } from '../../protocol/resp/RespValue';

/**
 * 独占命令的判定与推送帧解析。
 *
 * 单独放在这里而不是塞进 `Exclusive.ets`：本文件不依赖 socket，
 * 可以在 Node 里直接跑单测；而 `Exclusive.ets` 一旦 import 了 `RedisConnection`，
 * 就绑定了 `@ohos.net.socket`，只能在设备上验证。
 */

/** 会让连接进入「只能收推送、不能再跑普通命令」状态的命令。 */
const EXCLUSIVE_COMMANDS: string[] = [
  'SUBSCRIBE', 'PSUBSCRIBE', 'SSUBSCRIBE',
  'MONITOR',
  'BLPOP', 'BRPOP', 'BLMOVE', 'BLMPOP', 'BRPOPLPUSH',
  'WAIT'
];

export function isExclusiveCommand(args: string[]): boolean {
  if (args.length === 0) {
    return false;
  }
  return EXCLUSIVE_COMMANDS.indexOf(args[0].toUpperCase()) >= 0;
}

/** 一条订阅消息。`kind` 保留 `message` / `pmessage`，便于上层区分是否由模式匹配命中。 */
export class PushMessage {
  kind: string = '';
  channel: string = '';
  payload: string = '';
  /** pmessage 的命中模式；message 时为空。 */
  pattern: string = '';
}

/**
 * 从推送帧里取出订阅消息。
 *
 * RESP3 是 `>` 帧、RESP2 是普通数组，两种都要认。返回 null 表示这不是一条消息：
 * `subscribe`/`unsubscribe` 确认、`pong`、以及任何普通回复都属于这一类，
 * 把它们当消息显示，用户会在消息列表里看到 `subscribe` 这种噪音。
 */
export function parsePushFrame(value: RespValue): PushMessage | null {
  const items: RespValue[] | null = itemsOf(value);
  if (items === null || items.length < 3) {
    return null;
  }
  const kind: string = textOf(items[0]);
  const message: PushMessage = new PushMessage();
  message.kind = kind;
  if (kind === 'message') {
    message.channel = textOf(items[1]);
    message.payload = textOf(items[2]);
    return message;
  }
  if (kind === 'pmessage' && items.length >= 4) {
    // pmessage 的第二个字段是匹配到的模式，不是频道名；取错位置会让用户以为
    // 消息来自一个叫 `news.*` 的频道
    message.pattern = textOf(items[1]);
    message.channel = textOf(items[2]);
    message.payload = textOf(items[3]);
    return message;
  }
  return null;
}

function itemsOf(value: RespValue): RespValue[] | null {
  if (value instanceof RespPush) {
    return (value as RespPush).items;
  }
  if (value instanceof RespArray) {
    return (value as RespArray).items;
  }
  return null;
}

function textOf(value: RespValue): string {
  if (value instanceof RespBulk) {
    return (value as RespBulk).text();
  }
  if (value instanceof RespSimple) {
    return (value as RespSimple).text;
  }
  return '';
}
