# Proposal

## Why

原生仓颉 UI 工程 `cjapp/` 已在提交 `c7fb620` 中一次性落地（66 个文件、+6711 行），但没有任何提案、规格或验收口径：它当前只到 M2（连接页可用、键页基础、终端基础，订阅与设置是占位），且绕过引擎会话层直接建 `RedisClient`、连接与 SCAN 同步跑在 UI 线程。这让「ArkTS 仅保留 UI、规则归仓颉引擎」的既有规格出现第二套未受约束的实现，后续里程碑无法追溯。现在补建提案，把已完成部分记为基线，把剩余对等化工作拆成可验收的里程碑。

## What Changes

- **新增能力规格** `cangjie-ui-app`：定义原生仓颉单语言应用外壳与各面板的行为契约（导航布局、连接、键、值、终端、订阅与流、服务器、设置、持久化、线程模型、构建产物）。
- **现状基线**：记录 `cjapp` 已实现的连接页（建连/断开/切库/概览/最近连接）、键页（SCAN 分页、类型与预览）、终端页（命令行、历史、错误行）与占位页（订阅、设置），作为 M2 基线验收。
- **里程碑推进**：M3 连接与键对等 → M4 值与格式化 → M5 终端/订阅/流 → M6 服务器/诊断/设置 → M7 单语言构建与发布。每个里程碑独立可构建、可真机走查、可回滚。
- **下沉共享宿主层**：把 `entry/src/main/cangjie/{session,subscriber}.cj` 中与 JS 无关的部分（连接生命周期、Standalone/Sentinel/Cluster 路由、TLS、订阅与重连看门狗）抽为 ArkTS 与 `cjapp` 共用的库，回调由 `JSFunction` 改为仓颉侧回调接口；`cjapp` 不再直接组装 `RedisClient`。
- **UI 线程不阻塞**：连接、SCAN、取值、INFO、批量命令统一走工作线程执行 + 主线程投递结果，并带请求序号与过期结果丢弃（对齐 `interop-bridge` 的异步与过期结果规则）。
- **持久化补齐**：连接文件夹与排序、凭据加密存储、配置导入导出（不含密码）、主题/字体/刷新/日志上限设置、命令历史与自定义快捷命令；损坏数据降级为空配置并保留可读提示。
- **构建与产物**：`cjapp` 作为独立 HAP 由 `devecocli build` 产出；发布用 arm64-v8a、x86_64 标注开发用途；签名只从本机 `local.properties` 注入，不入库。
- **不迁移**：本次不删除 ArkTS `entry` 应用；它作为行为基线，退役另立变更。也不改动引擎纯逻辑的既有行为。

## Capabilities

### New Capabilities

- `cangjie-ui-app`: 原生仓颉单语言应用的行为契约——外壳导航与断点布局、连接与凭据、键浏览与值读写、终端、订阅与流、服务器与诊断、设置与持久化、线程与降级、独立 HAP 构建产物。

### Modified Capabilities

（无）——现有能力规格的行为要求不变；本次新增的是第二个消费方与它的实现约束。

## Impact

- **代码**：`cjapp/entry/src/main/cangjie/*` 按面板与里程碑拆分；`entry/src/main/cangjie/{session,subscriber}.cj` 抽取共享层；新增共享库目录与 `cjapp/entry/cjpm.toml` 依赖。
- **构建**：`cjapp/tools/build.ps1` 扩展为多架构与安装入口；`cjapp/build-profile.json5`、`cjapp/hvigorfile.ts` 保持签名外置。
- **测试**：可测的纯逻辑进入 `engine/src/test` 或新共享库的 `cjpm test`；UI 行为按里程碑真机走查；沿用 `tools/verify-*` 四拓扑脚本做会话回归。
- **数据**：`cjapp` 使用独立 Preferences 库名（`reddy_ui`），避免与 ArkTS 版互相污染；导出格式与现有 `ProfileTransfer` 对齐。
- **风险**：抽取共享会话层会同时影响 ArkTS 桥，必须保证 `entry` 构建与四拓扑回归不退化；并行期两套 UI 需按对照表逐项验收。
