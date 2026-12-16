# Spike 1.3: 任意命令拼装与结构化 RedisMessage（含 RESP3 类型标注）

- 状态: **完成（真机验证全绿）**
- 日期: 2026-12-13
- 工程位置: `C:\Users\Mi\AppData\Local\Huawei\DevEcoStudio26.0\deveco-code\v1\tmp\redis-hybrid-spike\`（在 spike 1.2 混编工程上扩展）
- 服务端: 用户本机真实 Redis（`hdc rport tcp:6379 tcp:6379` 反向转发，App 连 `127.0.0.1:6379`）

## 真机实测结果（UI 回显原文）

```
PING=PONG | SET=OK | GET=spike_value_from_cangjie | HSET=2 | MAP_SIZE=2 | RAW=Map{[f1:v1, f2:v2]} | RESP3_TYPE=MAPS
```

同一连接（`respVersion(3)`，即 HELLO 3 握手）依次完成：

1. 便捷 API 回归（PING/SET/GET）
2. **手工拼装命令**：`HSET spike:hash f1 v1 f2 v2`（多 field-value）→ 返回 `2`
3. **typed builder 解码**：`HGETALL` + `mapOfAnyBuilder` → `HashMap<String, Any>`（size=2）
4. **raw RedisMessage**：`HGETALL` 不经 builder 直接取 `RedisMessage` → `toString()=Map{[f1:v1, f2:v2]}`
5. **RESP3 类型标注**：`rawMsg.getType() == MAPS`（RESP3 `%` map 类型；RESP2 下 HGETALL 会是 `ARRAYS`）——类型标注真实生效

## 可行性结论

**可行**，且分两档：

### 第一档：标准命令任意拼装（无需 fork，306 个 CommandType 全覆盖）

redis-sdk 将命令名建模为**封闭枚举** `CommandType`（306 成员）：标准 Redis 命令 +
JSON/SEARCH(FT)/BLOOM(BF)/CUCKOO(CF)/TIMESERIES(TS) 模块命令。在此范围内可完全
以字符串拼装任意命令与参数：

```cangjie
let client = RedisClientBuilder.builder().host(h).port(p).respVersion(3).build()
let executor = client.getCommandExecutor()   // UnifiedRedisClient 公开方法

// 任意参数拼装
let cmd = ParameterizedRedisCommand<Int64>(
    CommandType.HSET,
    CommandArgs().key("spike:hash").add("f1").add("v1").add("f2").add("v2"),
    ResponseBuilderFactory.integerBuilder)
let n = executor.executeCommand(cmd)         // → Int64

// 取回结构化 RedisMessage（含 RESP3 类型标注）
let raw: RedisMessage = executor.executeCommand(
    RedisCommand(CommandType.HGETALL, CommandArgs().key("spike:hash")))
match (raw.getType()) {
    case RedisMessageType.MAPS => ...        // RESP3 map
    case RedisMessageType.ARRAYS => ...      // RESP2 flat array
    case _ => ...
}
```

关键 API（全部 public，无需改 SDK）：

- `UnifiedRedisClient.getCommandExecutor(): CommandExecutor`（redis_client.cj:87）
- `CommandExecutor.executeCommand(command: RedisCommand): RedisMessage`（原始消息，
  可 `getType()`/`toString()`/逐字段访问）
- `CommandExecutor.executeCommand<T>(command: ParameterizedRedisCommand<T>): T`
  （带 typed ResponseBuilder 解码）
- `CommandArgs`：`key(k)` / `add(String|Int64|Float64|Array<Byte>|ProtocolKeyword)` 链式拼装
- `ResponseBuilderFactory`：40+ 现成 builder（string/integer/bool/double/list/set/
  map/tuple/any/nillable 变体），`mapOfAnyBuilder` → `HashMap<String, Any>`，
  `listOfAnyBuilder` → `ArrayList<Any>`（递归归一化所有 RESP3 类型）
- `RedisMessageType`：RESP2+RESP3 全部 14 种类型建模（MAPS/SETS/BOOLEANS/DOUBLES/
  NULLS/BIG_NUMBERS/BULK_ERRORS/VERBATIM_STRINGS/PUSHES/...）
- RESP3 开关：`RedisClientBuilder.respVersion(3)`（或 `ProtocolVersion.RESP3`），
  握手自动发 `HELLO 3`；真机对真实 Redis 实测通过

### 第二档：枚举外未知命令（需 fork 小补丁，服务端裁决）

`CommandType` 是封闭枚举，`fromString` 对未知命令抛
`IllegalArgumentException("Unsupported command ...")`；`RedisCommand` 构造器只收
`CommandType`。因此**真正任意的未知命令名**（自定义 MODULE、未来新命令）无法直接
表达，需要 fork 补丁（改动面约 10 行）：

1. 新增 `public class RawCommandType <: ProtocolKeyword`（持任意命令名字符串）；
2. `RedisCommand` 加一个接受 `ProtocolKeyword` 作为命令名来源的构造器重载
   （现有 `commandTypeArg = BytesArg(commandType.getBytes())` 处替换来源即可）。

命令发出后由服务端裁决：已知则正常回复，未知则回 `-ERR unknown command`
（被 `ErrorRedisMessage` 捕获）。task 6.4 的"未知命令原样发送由服务端裁决"
依赖此补丁。

## 踩坑记录

- Cangjie 字符串插值 `${v}` 不接受 `Any`（`type incompatible in this compound
  assignment expression`）；展示结构化结果用 `RedisMessage.toString()`（各消息
  类均实现），勿手工迭代 `HashMap<String, Any>` 拼字符串。
- `HashMap` 需显式 `import std.collection.HashMap`（不在默认可见范围）。
- mock-redis.mjs 不支持 HELLO/RESP3；本 spike 切换到真实 Redis 后 RESP3 验证通过。

## 对 tasks 6.4（任意命令透传）的落地指引

1. fork 补丁按"第二档"两点实施；
2. 透传 API 入参：`(commandName: String, args: Array<String>)` → `RawCommandType` +
   `CommandArgs` 逐个 `add`；
3. 返回统一归一化：RESP3 类型 → DTO（MAPS→map、SETS→set、ARRAYS→list、
   INTEGERS→int、BULK_STRINGS→string、BOOLEANS→bool、DOUBLES→double、NULLS→null、
   错误→异常消息），供 ArkTS 控制台场景渲染。
