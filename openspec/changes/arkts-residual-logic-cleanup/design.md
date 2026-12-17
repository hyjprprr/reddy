# Design

## Context

见 `proposal.md - Why`。当前已有可用的引擎出口与互操作层：

- `engine/src/{format,data,shell,storage aggregates}.cj` 已包含对应纯逻辑与 `cjpm test` 用例；
- `entry/src/main/ets/cj/CangjieBridge.ets` 暴露扁平 `cj*Value` 同步导出，`CangjieExecutor.ets` 提供批量/命令执行；
- `format/FormatEngine.ets` 中的 `engineAsync(requestId, begin, timeout)` 已把「仓颉工作线程计算 → 主线程回调」封装成 Promise，并被 `ValueEngine`、`ServerEngine`、`KeyTreeEngine` 复用。

问题在于 ArkTS 仍保留同名/同规则实现，且部分调用点绕过引擎出口直接使用本地实现。约束是：不能改变用户可见行为，不能让 `cjpm test`、`arkts_check`、`devecocli build` 与四拓扑真机回归退化。

## Goals / Non-Goals

**Goals:**

- 每个领域只保留一条逻辑路径：ArkTS 负责 DTO、状态容器与渲染，规则计算走 `engine/src`。
- 把 `engineAsync` 从 `format/` 提到 `cj/`，消除领域间对格式化模块的反向依赖。
- 删除重复实现对应的 ArkTS 单测，断言并入 `engine/src/test`，保证覆盖不下降。
- 每步可独立构建、可回滚：按领域分批删除，而不是一次性大爆炸。

**Non-Goals:**

- 不改变 `openspec/specs/*` 的任何行为要求。
- 不迁移 `pages/`、`view/`、`entryability/`、`CredentialStore`、`FontScale` 与纯 DTO/接口声明。
- 不重构仓颉引擎内部结构，也不新增第三方依赖。
- 不改变互操作命名约定（仍为按域命名的 `cj*` 导出）。

## Decisions

### D1：按领域分批收口，而不是按目录一次性删除

按 `format → data → shell → storage/settings → service/session` 顺序推进，每批完成后单独跑 `arkts_check`、`devecocli build`、`cjpm test`。理由：领域间存在调用交叉（如 `SourceReader` 依赖 `BatchExecutor`），分批能快速定位回归；一次性删除会让编译错误互相掩盖。

替代方案：一次性删除全部重复文件。被否，因为 `Index.ets` 有 16 处以上跨域调用，单次失败面过大。

### D2：ArkTS 侧只保留「类型 + 映射 + 状态」

每个领域保留三类文件：

1. **DTO/接口**：如 `DataTypes.ets`、`FormatTypes.ets`、`KeyRow`/`TreeRow` 类型；
2. **薄适配**：把 ArkTS 参数编码成桥接参数、把 JSON 还原为 DTO（现有 `ValueEngine`/`ServerEngine`/`KeyTreeEngine` 模式）；
3. **UI 状态容器**：`KeyListModel` 这类只做去重、分页、锚点通知的容器，不参与树展开/过滤规则计算。

其余文件删除。判断标准：函数是否包含「Redis 命令编排、解析、类型/格式判定、模型计算」——是则归引擎。

替代方案：保留 ArkTS 实现作为离线回退。被否，因为 README 与设置页已声明「不存在 ArkTS 回退实现」，保留会造成两套真相。

### D3：`engineAsync` 迁到 `cj/EngineAsync.ets`

`format/FormatEngine.ets` 目前同时承担「格式化适配器」和「通用异步桥」两种职责，`ValueEngine`/`ServerEngine`/`KeyTreeEngine` 都反向依赖它。把 `engineAsync`、`nextRequestId` 与超时逻辑抽到 `cj/EngineAsync.ets`，各域适配器直接引用。

替代方案：保留原位置。被否，因为收口 `format/` 时会把通用桥一起误删，且依赖方向倒挂。

### D4：先迁移断言，再删 ArkTS 实现

对每个待删模块，先在 `engine/src/test` 确认等价用例存在；缺失的用例从 ArkTS 单测翻译过来，再删除 ArkTS 文件与测试。理由：现有 `cjpm test` 217 项是迁移基线，清理不能以降低覆盖为代价。

替代方案：直接删除 ArkTS 单测。被否，会丢失边界用例（引号解析、截断 JSON、并发写入等）。

### D5：保留 `ohosTest` 与真机脚本作为行为护栏

纯逻辑删除不改变 UI，但仍保留 `ohosTest`、`tools/verify-mock.mjs` 与 `verify-engine-{integration,sni,cluster,sentinel}.mjs`。收口完成后按旧基线重跑四拓扑，确认连接、键列表、值读写、终端、订阅无回归。

## Risks / Trade-offs

- [删错「展示逻辑」，导致 UI 细节变化] → 以「是否发命令/是否解析协议/是否计算模型」为删除门槛；纯渲染函数（片段着色、字体缩放、布局断点计算之外的样式）保留。
- [ArkTS 单测迁移遗漏边界用例] → 每个模块先在 `engine/src/test` 找到对应用例；找不到就先补测再删。
- [跨域调用点被遗漏，运行时才暴露] → 每批用 `arkts_check` + `devecocli build` 卡编译，再用 `rg`/全局搜索确认无残留引用；最后跑真机四拓扑。
- [写成大提交难以回滚] → 每领域一个提交，提交信息标注领域与验收命令。
- [短期内 ArkTS 代码量下降但引擎适配层变厚] → 接受；适配层只做参数/结果映射，规则仍在引擎，长期维护成本更低。

## Migration Plan

1. 抽取 `cj/EngineAsync.ets`，把 `FormatEngine` 等调用点改为新路径并构建验证。
2. 收口 `format/` 重复探测/解码实现，保留渲染辅助与 DTO。
3. 收口 `data/` 值读写、类型判定与 handlers，写路径改走引擎出口。
4. 收口 `shell/` 键树、连接分组、控制台、订阅/流与导航模型。
5. 收口 `storage/` 与 `service/` 的配置/设置/主题/日志/反馈逻辑，仅保留 `@ohos` 端口。
6. 收口 `service/session/` 参数规范化、握手错误分类、切库判定与批量执行适配。
7. 全量验证：`cjpm test`、`arkts_check`、`devecocli build`、四拓扑真机回归；更新任务勾选并归档。

回滚策略：按领域提交，任一步失败即回退该提交，不影响已完成的领域。
