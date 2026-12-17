# Proposal

## Why

`cangjie-logic-migration` 已归档，主规格要求连接、格式化、值读写、外壳模型与宿主存储由仓颉引擎承担，但 ArkTS 侧仍保留多套与 `engine/src` 平行的纯逻辑实现（值读写、键树/连接分组、控制台解析、订阅/流模型、探测解码链、会话适配等）。这些副本让同一规则存在两处真相，后续修改容易只改一边，也让「ArkTS 仅保留 UI 与纯展示逻辑」的架构声明与实际代码不一致。现在迁移刚完成、回归基线齐全，是收口的合适时机。

## What Changes

- **按「保留 UI/DTO，删除纯逻辑」原则分组清理**：只保留 ArkTS 的页面、视图、状态容器与互操作 DTO；纯规则、解析、命令编排、模型计算一律改为调用仓颉出口。
- **值读写与类型判定**：收口 `data/` 下的 `ValueReader`、`ValueWriter`、`HandlerRegistry`、各类型 `handlers/*`、`Detect` 与元信息编排，写路径改由仓颉引擎执行，ArkTS 只把结果映射为视图模型。
- **外壳模型**：收口 `shell/` 下的键树/过滤/键列表、连接分组、控制台切分与行模型、订阅与流时间线、断点与导航状态，删除与 `engine/src/{key_tree,key_filter,key_list,conn_tree,console_model,console_run,pubsub_model,stream_model,breakpoints,shell_nav}.cj` 重复的计算。
- **宿主存储与设置**：收口 `storage/` 与 `service/` 下的连接配置、配置迁移、设置/主题/日志/反馈模型，ArkTS 只保留 Preferences/文件/网络的 `@ohos` 端口实现与对象映射。
- **格式化与探测**：收口 `format/` 中与 `engine/src/format` 重复的探测、解码链、解压、JSON 树与视图偏好计算；保留纯渲染辅助（如字体缩放、颜色/片段拼装）与 DTO 类型。
- **会话适配**：收口 `service/session/` 下与 `engine/src/{connection_options,handshake,router,db_switch,session_executor}.cj` 重复的参数规范化、错误分类与切库判定，ArkTS 仅保留对 `@ohos` 能力与会话状态事件的桥接。
- **验证**：被删除的 ArkTS 逻辑断言迁移/合并到 `cjpm test`；保留必要的 UI 冒烟与真机集成脚本，确保行为无变化。
- **不迁移**：`pages/`、`view/`、`entryability/`、`CredentialStore`、`FontScale` 及纯 DTO/接口声明。

## Capabilities

### New Capabilities

无。本次为纯重构收口，不引入新的系统行为，也不改变既有可观察行为；因此 `.openspec.yaml` 标记 `skip_specs: true`。现有能力规格（`cangjie-value-model`、`cangjie-shell-model`、`cangjie-host-storage`、`cangjie-format-pipeline`、`cangjie-redis-engine`、`interop-bridge`）保持不变，本次只是让实现重新符合这些规格。

### Modified Capabilities

无。

## Impact

- **代码**：`entry/src/main/ets/{data,shell,storage,format,service,common}` 中与 `engine/src` 重复的纯逻辑文件被删除或降级为薄适配；`pages/`、`view/` 仅调整调用点。
- **API**：ArkTS 内部模块边界变化，页面与视图的调用改为引擎出口；不改变用户可见功能。
- **测试**：删除/迁移对应的 ArkTS 逻辑单测，断言并入 `engine/src/test`；保留 `ohosTest`、`verify-mock.mjs` 与真机集成脚本。
- **依赖与构建**：无新增依赖；仓颉引擎代码量与 `cjpm test` 用例数可能小幅增加，HAP 体积预计不变或略降。
- **文档**：README 与「关于」页已同步为「仓颉承接后端、ArkTS 仅 UI/展示」，本次完成后无需再次修改架构描述。
