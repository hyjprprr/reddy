/**
 * 写命令与高危命令的内置分类表。
 *
 * 只读护栏必须放在命令出口而不是界面：界面入口会随功能增长而增加，任何
 * 一处漏了禁用判断护栏就破了；而所有命令都经过连接对象的 execute，
 * 在那里拦才拦得住。集合内置于代码，MUST NOT 让用户增删——允许用户把
 * FLUSHALL 移出高危名单等于提供一个关掉安全气囊的开关。
 *
 * 本文件是纯逻辑，不引用 @kit，便于脱离设备逐条断言集合的正确性。
 */

/** 只读连接下必须在出口拦截的命令（大小写不敏感，按首词判定）。 */
export const WRITE_COMMANDS: string[] = [
  'SET', 'SETEX', 'PSETEX', 'SETNX', 'GETSET', 'GETDEL', 'GETEX', 'MSET', 'MSETNX', 'DEL', 'UNLINK',
  'EXPIRE', 'EXPIREAT', 'PEXPIRE', 'PEXPIREAT', 'PERSIST',
  'RENAME', 'RENAMENX', 'MOVE', 'COPY', 'SWAPDB', 'MIGRATE', 'RESTORE', 'REPLICAOF', 'SLAVEOF',
  'INCR', 'DECR', 'INCRBY', 'DECRBY', 'INCRBYFLOAT', 'APPEND', 'SETRANGE', 'BITFIELD', 'SETBIT',
  'BITOP',
  'HSET', 'HSETNX', 'HMSET', 'HDEL', 'HINCRBY', 'HINCRBYFLOAT',
  'RPUSH', 'LPUSH', 'RPUSHX', 'LPUSHX', 'LSET', 'LINSERT', 'LPOP', 'RPOP',
  'LREM', 'LTRIM', 'RPOPLPUSH', 'BRPOPLPUSH', 'BLPOP', 'BRPOP',
  'SADD', 'SREM', 'SMOVE', 'SPOP',
  'SINTERSTORE', 'SUNIONSTORE', 'SDIFFSTORE',
  'ZADD', 'ZINCRBY', 'ZREM', 'ZREMRANGEBYLEX', 'ZREMRANGEBYRANK', 'ZREMRANGEBYSCORE',
  'ZPOPMIN', 'ZPOPMAX', 'BZPOPMIN', 'BZPOPMAX',
  'ZINTERSTORE', 'ZUNIONSTORE', 'ZDIFFSTORE', 'ZRANGESTORE',
  'XADD', 'XDEL', 'XTRIM', 'XACK', 'XCLAIM', 'XAUTOCLAIM', 'XGROUP', 'XSETID', 'XREADGROUP',
  'PFADD', 'PFMERGE', 'GEOADD', 'GEOSEARCHSTORE', 'FLUSHDB', 'FLUSHALL',
  'EVAL', 'EVALSHA', 'FCALL', 'SHUTDOWN', 'DEBUG'
];

/** 高危集合：影响整个实例或服务可用性，默认策略下必须确认。 */
export const DANGEROUS_COMMANDS: string[] = [
  'FLUSHDB', 'FLUSHALL', 'SHUTDOWN', 'DEBUG', 'MIGRATE', 'SWAPDB', 'REPLICAOF', 'SLAVEOF'
];

/** 设置页只读展示的内置高危清单：可查看，不提供移除入口。 */
export const DANGEROUS_LABELS: string[] = [
  'FLUSHDB', 'FLUSHALL', 'SHUTDOWN', 'DEBUG', 'MIGRATE', 'SWAPDB', 'REPLICAOF', 'SLAVEOF',
  'CONFIG SET', 'CONFIG REWRITE', 'SCRIPT FLUSH', 'FUNCTION FLUSH'
];

/** 第二个参数才决定写性质的命令（CONFIG GET 只读、CONFIG SET 写）。 */
export function isSubcommandWrite(args: string[]): boolean {
  const name: string = commandName(args);
  const sub: string = args.length > 1 ? args[1].trim().toUpperCase() : '';
  if (name === 'CONFIG') {
    return sub === 'SET' || sub === 'REWRITE';
  }
  if (name === 'SCRIPT') {
    return sub === 'FLUSH' || sub === 'LOAD' || sub === 'DELETE';
  }
  if (name === 'FUNCTION') {
    return sub === 'LOAD' || sub === 'DELETE' || sub === 'FLUSH' || sub === 'RESTORE';
  }
  if (name === 'SORT') {
    return args.some((part: string) => part.trim().toUpperCase() === 'STORE');
  }
  if (name === 'CLIENT') {
    return sub === 'SETNAME' || sub === 'SETINFO' || sub === 'NO-EVICT' || sub === 'NO-TOUCH' ||
      sub === 'UNPAUSE' || sub === 'UNBLOCK' || sub === 'TRACKING' || sub === 'KILL';
  }
  if (name === 'ACL') {
    return sub !== 'LIST' && sub !== 'GETUSER' && sub !== 'WHOAMI' && sub !== 'HELP' && sub !== 'CAT' &&
      sub !== 'GENPASS' && sub !== 'LOG' && sub !== 'DRYRUN';
  }
  if (name === 'MEMORY') {
    return sub === 'PURGE';
  }
  return false;
}

/** 带子命令的高危判定。 */
export function isSubcommandDangerous(args: string[]): boolean {
  const name: string = commandName(args);
  const sub: string = args.length > 1 ? args[1].trim().toUpperCase() : '';
  return (name === 'CONFIG' && (sub === 'SET' || sub === 'REWRITE')) ||
    (name === 'SCRIPT' && sub === 'FLUSH') ||
    (name === 'FUNCTION' && sub === 'FLUSH');
}

/**
 * 只读护栏的全局开关：只有一条命令出口会真正发往服务端，切换连接时由
 * 外壳按新连接的设置覆盖。各拓扑的路由都先过 assertWritable，包括
 * Sentinel 的直接路由器——它绕开了 RedisConnection.execute。
 */
let readOnlyGuard: boolean = false;

export function setReadOnlyGuard(enabled: boolean): void {
  readOnlyGuard = enabled;
}

export function assertWritable(args: string[]): void {
  if (readOnlyGuard && isWriteCommand(args)) {
    throw new Error('只读模式：已拦截写命令 ' + args[0]);
  }
}

/** 三档确认策略。 */
export const CONFIRM_ALWAYS: string = 'always';
export const CONFIRM_HIGH: string = 'high';
export const CONFIRM_OFF: string = 'off';

export function commandName(args: string[]): string {
  if (args.length === 0) {
    return '';
  }
  return args[0].trim().toUpperCase();
}

export function isWriteCommand(args: string[]): boolean {
  const name: string = commandName(args);
  if (name.length === 0) {
    return false;
  }
  return WRITE_COMMANDS.indexOf(name) >= 0 || isSubcommandWrite(args);
}

export function isDangerousCommand(args: string[]): boolean {
  const name: string = commandName(args);
  if (name.length === 0) {
    return false;
  }
  return DANGEROUS_COMMANDS.indexOf(name) >= 0 || isSubcommandDangerous(args);
}

/**
 * 是否需要二次确认：每次=所有写命令；仅高危=高危集合；关闭=不确认。
 * 会话豁免（本会话不再提示）优先级最高，重启后自动失效。
 */
export function needsConfirm(args: string[], strategy: string, sessionExempt: boolean): boolean {
  if (sessionExempt || strategy === CONFIRM_OFF) {
    return false;
  }
  if (isDangerousCommand(args)) {
    return true;
  }
  return strategy === CONFIRM_ALWAYS && isWriteCommand(args);
}

/** 确认文案里的受影响范围：FLUSHDB 类命令附带库号与当前键数。 */
export function confirmScope(args: string[], db: number, keyCount: number): string {
  const name: string = commandName(args);
  if (name === 'FLUSHALL') {
    return '全部逻辑库，共 ' + keyCount.toString() + ' 个键';
  }
  if (name === 'FLUSHDB') {
    return '当前库 db' + db.toString() + '，共 ' + keyCount.toString() + ' 个键';
  }
  if (name === 'CONFIG' || name === 'SHUTDOWN' || name === 'DEBUG' || name === 'SCRIPT') {
    return '实例全局状态，可能影响其他使用者或导致服务不可用';
  }
  return '当前连接与当前库';
}
