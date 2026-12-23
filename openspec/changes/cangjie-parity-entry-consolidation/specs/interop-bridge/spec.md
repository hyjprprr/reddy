## REMOVED Requirements

### Requirement: 跨界类型映射

**Reason**: 合并后用户界面完全位于仓颉侧，不再存在 ArkTS 与仓颉之间的值跨界。

**Migration**: 原跨语言 DTO 与映射代码随 `entry/src/main/ets/cj/**` 一并删除；仓颉内部直接使用强类型模型。

### Requirement: 会话级粗粒度接口

**Reason**: 不再有跨语言会话接口，UI 与引擎在同一仓颉运行时内调用。

**Migration**: 原桥接层的整页数据接口并入 `entry` 的仓颉宿主层，保持原有数据粒度。

### Requirement: 事件回调线程中转

**Reason**: 合并后没有 ArkTS 事件线程与仓颉线程之间的回调中转。

**Migration**: 订阅/状态事件直接由 `entry` 内的仓颉任务调度更新 UI 状态，沿用原有「UI 线程排空队列」实现。

### Requirement: 事件单向推送

**Reason**: 事件推送不再跨越语言边界。

**Migration**: 原先推送给 ArkTS 的状态变迁由仓颉 UI 内部观察或回调消费。

### Requirement: 错误传递

**Reason**: 跨语言错误映射随桥接层一起移除。

**Migration**: 仓颉内部以结构化错误类型直接呈现，保留可读错误与不崩溃语义。

### Requirement: 大值分批跨界

**Reason**: 值读取不再跨界传输。

**Migration**: 分页与截断策略保留在仓颉数据层，界面按批渲染。

### Requirement: 整屏渲染计划跨界

**Reason**: 不再需要把整屏模型跨语言打包。

**Migration**: 整屏模型直接由 `entry` 内的仓颉视图构建器消费。

### Requirement: 异步请求与应答通道

**Reason**: 合并后异步请求在仓颉内部完成，不再经 ArkTS 请求/应答通道。

**Migration**: 保留后台执行 + 结果投递到 UI 线程的既有任务模型，去掉跨语言回调层。

### Requirement: 请求时序与过期结果隔离

**Reason**: 时序隔离不再由跨语言调用方承担。

**Migration**: 由 `entry` 内仓颉任务层携带序号并丢弃过期结果，语义不变。

### Requirement: 跨界数据量约束

**Reason**: 传输边界消失，原约束不再适用。

**Migration**: 截断与批量上限保留为仓颉数据层的展示策略。
