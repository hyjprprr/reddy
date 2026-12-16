# cangjie-redis-engine Specification

## Purpose

定义仓颉侧 Redis 引擎的行为契约：为 ArkTS 外壳提供会话级的 Redis 连接管理与数据访问能力，覆盖 Standalone/Sentinel/Cluster 三种拓扑的连接生命周期、命令执行、游标式键浏览、订阅与控制台任意命令透传。

## Requirements

### Requirement: 会话生命周期管理

引擎 SHALL 支持创建、断开 Redis 会话，并向外部暴露连接状态（空闲、连接中、已连接、重连中、失败）。状态发生变迁时 SHALL 通过事件通知外部。

#### Scenario: 建立连接成功
- **WHEN** 外部以有效连接参数请求建立会话
- **THEN** 状态依次经历「连接中」并到达「已连接」，外部收到对应状态变迁事件

#### Scenario: 服务器不可达
- **WHEN** 目标地址无法建立 TCP 连接
- **THEN** 状态到达「失败」，外部收到携带原因的错误事件，会话资源被释放

#### Scenario: 主动断开
- **WHEN** 外部请求断开已连接的会话
- **THEN** 底层连接关闭，状态回到「空闲」，未完成的命令以错误形式返回

### Requirement: 三种拓扑的连接

引擎 SHALL 支持 Standalone、Sentinel、Cluster 三种拓扑。Sentinel 模式下 master 发生切换时 SHALL 自动跟随新 master；Cluster 模式下命令命中错误槽位（MOVED/ASK 重定向）SHALL 对外部透明处理，最终返回目标节点的响应。

#### Scenario: Sentinel master 切换
- **WHEN** 当前 master 实例下线，哨兵完成主从切换
- **THEN** 引擎自动连接新 master，外部无需重新建会话，状态变迁为「重连中」后回到「已连接」

#### Scenario: Cluster 槽位重定向
- **WHEN** 命令被执行到非负责节点，服务端返回 MOVED 重定向
- **THEN** 引擎向正确节点重发命令并返回其响应，外部无感知重定向过程

### Requirement: 命令执行

引擎 SHALL 执行外部提交的命令请求并返回结构化结果（成功值、错误、超时三类终态）。命令超时与连接故障 SHALL 以错误形式返回而非阻塞外部调用。

#### Scenario: 命令超时
- **WHEN** 命令在配置的等待时间内未收到响应
- **THEN** 该命令以超时错误返回，外部可继续提交后续命令

#### Scenario: 服务端返回错误回复
- **WHEN** Redis 对命令返回错误类型回复
- **THEN** 结果以结构化错误返回，错误文本与原回复一致

### Requirement: SCAN 游标式键浏览

引擎 SHALL 提供基于 SCAN 的游标式分页浏览：以游标与请求条数入参，返回下一游标与本批键名列表。扫描 SHALL 不阻塞同一会话上的其他命令。

#### Scenario: 增量扫描
- **WHEN** 外部以上一轮返回的游标继续请求下一批
- **THEN** 返回新的游标与键名列表，两批之间可并发执行其他命令

### Requirement: 逻辑库切换

引擎 SHALL 支持切换逻辑库，切换成功后同一会话上的后续命令均作用于新逻辑库。

#### Scenario: 切换逻辑库
- **WHEN** 外部请求切换到有效索引的逻辑库
- **THEN** 后续命令在新逻辑库上生效；请求无效索引时返回错误且当前逻辑库不变

### Requirement: 订阅与断线恢复

引擎 SHALL 支持频道精确订阅与模式订阅，订阅意图（频道与模式列表）在连接断开重连后 SHALL 自动恢复。收到订阅消息时 SHALL 以事件推送给外部。

#### Scenario: 断线后订阅自动恢复
- **WHEN** 已订阅频道的连接断开后重连成功
- **THEN** 引擎按既有订阅意图自动重新订阅，恢复期间的消息以订阅回执确认后继续接收

#### Scenario: 模式订阅消息
- **WHEN** 有消息发布到匹配已订阅模式的频道
- **THEN** 外部收到携带模式、频道与消息体的事件

### Requirement: 任意命令透传

引擎 SHALL 接受外部提交的原始命令文本（命令名与参数列表），执行后返回结构化结果，并标注每个结果片段的 RESP 类型，供控制台呈现。未知的命令名 SHALL 原样发送给服务端，由服务端裁决。

#### Scenario: 未知命令
- **WHEN** 外部透传一个引擎未内置的命令名
- **THEN** 命令被原样发送，服务端的错误回复以结构化错误返回

#### Scenario: 结果类型标注
- **WHEN** 透传命令返回复合结构（如 Map、Set、Push 类型）
- **THEN** 结果片段携带对应 RESP 类型标注，控制台可区分呈现

### Requirement: 只读模式

引擎 SHALL 支持只读模式开关。开启后，对数据有修改作用的命令 SHALL 被引擎拒绝并返回明确的只读错误，不发送到服务端。

#### Scenario: 只读模式拒绝写命令
- **WHEN** 只读模式开启，外部提交写类型命令
- **THEN** 命令被本地拒绝并返回只读错误，服务端未收到该命令

### Requirement: 协议版本

引擎 SHALL 同时支持 RESP2 与 RESP3 协议版本，可按连接参数选择。

#### Scenario: 选择 RESP3
- **WHEN** 连接参数指定 RESP3
- **THEN** 握手按 RESP3 完成，RESP3 特有回复类型（Map、Set、Double、Boolean 等）被正确解析
