## Why

连接层迁入仓颉后，ArkTS 侧仍残留约 1.38 万行非 UI 逻辑（format 4782、data 2873、shell 2211、storage 1068 等），它们与仓颉引擎之间存在三份重复实现（写命令表、RESP 树映射、错误码细分），并且「ArkTS 组批量命令 → 仓颉执行 → 回 ArkTS 解析」的往返让每次键浏览与值读取都要多跨一次语言边界。把这些纯逻辑与宿主适配统一收敛到仓颉，可以消除重复、把多轮往返压成引擎内闭环，并让验证从「复制 .ets 到 Node 跑」回归为原生 `cjpm test`。

## What Changes

- **迁移全部非 UI 逻辑到仓颉**：`domain/`、`format/`（含探测、解码链、JSON 树、DEFLATE、行渲染、格式化自检）、`data/`（类型判定、Handler 注册表、值读写、键元信息、服务概览、数据自检）、`shell/`（键树、连接分组、控制台解析与执行、订阅与流模型）、`storage/` 中的配置存取、`service/settings`、`theme`、`common/logger`、`service/feedback`、以及 `service/session` 剩余适配层（拓扑路由、切库、握手错误分类、连接参数规范化、批量执行适配）均改由仓颉实现。
- **跨界边界改为「整屏渲染计划」**：格式化一次调用返回完整 `FormatState`/`FormatRow[]`，数据读取一次调用返回 `ValueView`/`KeyMetaPage` 整页 DTO，不再由 ArkTS 逐条拼装行；高频细粒度调用 MUST NOT 出现在新边界上。
- **引入异步跨界通道**：新增「仓颉工作线程计算 → 主线程回调」的请求/应答通道，取代当前「async 函数里同步调 NAPI」的写法；格式化与数据读取出口全部异步化。**BREAKING**（ArkTS 内部 API：`FormatController.switchTo/selectLayer`、值读取调用点由同步返回改为 `Promise`）。
- **值/键读取下沉为引擎内闭环**：`KeyMetaReader` 的两轮批量计划与 `ValueReader` 的按类型取数改由引擎内部执行，对外只暴露「给定键与分页参数，返回整页模型」；减少一次跨界与一轮命令编排。
- **宿主能力以 Port 接口隔离**：`engine/` 只依赖 `PreferencesPort`/`LoggerPort`/`HttpPort`/`FsPort` 等接口，`entry/src/main/cangjie` 提供基于 `@ohos` 适配实现，保持 `cjpm test` 可在 Windows 宿主运行。
- **按 CPU 架构分包构建**：构建产物由当前「双 ABI 合一 HAP」改为 **arm64-v8a 与 x86_64 分别打包**，各自只含一种架构的仓颉产物与原生库；产物文件名与输出目录可区分，互不覆盖。发布分发使用 arm64-v8a 产物，x86_64 产物仅用于开发与构建完整性验证。
- **控制台出口改为行模型**：控制台执行由「返回 RESP 树、由 ArkTS 解析」改为「引擎执行并返回可渲染行」，`RespValue` 仅作为过渡期的内部类型保留，随迁移收口删除。
- **退役重复与旧验证脚手架**：删除基于复制源码的验证脚本 `tools/verify-{format,data,shell,settings,policy,transfer,issues,keybrowser,console,server}.mjs` 及其生成目录（`.verify-*/` 本就不入库），断言改写为仓颉原生单测；`entry/src/test` 中的逻辑层用例同步迁移，`ohosTest` 中的 UI 用例保留。
- **明确不迁**：`pages/`、`view/`、`format/FontScale`（渲染期字号缩放，属 UI 辅助）、`entryability`、`CredentialStore`（凭据在 open 前由 ArkTS 解析为明文入参，仓颉无需读取）。

## Capabilities

### New Capabilities

- `cangjie-format-pipeline`: 内容格式化与探测——magic/编码探测、解码链、严格 JSON 树、DEFLATE/gzip/zlib 解压、行渲染、视图偏好与格式化自检，对外以整屏 `FormatState` 交付。
- `cangjie-value-model`: 数据类型判定与值读写——类型探测、Handler 注册表、分页读值、写回操作、键元信息、服务概览与数据自检，对外以整页模型交付。
- `cangjie-shell-model`: 应用外壳模型——键名前缀树、连接分组与排序、控制台命令行切分/补全/执行与行模型、订阅消息与流时间线模型。
- `cangjie-host-storage`: 应用配置与运行时记录——连接配置、视图偏好、主题、设置、诊断日志、问题反馈的仓颉侧持久化与上报。

### Modified Capabilities

- `interop-bridge`: 跨界类型映射新增整屏渲染计划 DTO；新增异步请求/应答通道与主线程回调语义；补充重入、取消与失败回退规则。
- `cangjie-redis-engine`: 键元信息与值读取由多轮批量命令改为引擎内闭环；对外契约改为「键 + 分页参数 → 整页模型」。
- `cangjie-toolchain`: 打包契约由「单一 HAP 可含多架构」扩展为「按 ABI 独立出一份单架构 HAP」，并规定产物命名、构建入口与分发口径。

## Impact

- **代码**：`entry/src/main/ets/{domain,format,data,shell,storage,theme,service,common}` 退化为薄适配或删除；新增 `engine/src/{format,data,shell,ports}` 与 `entry/src/main/cangjie/adapters`；`ets/cj/*` 出口按域重组，`types/libohos_app_cangjie_entry/Index.d.ts` 同步扩展。
- **API**：ArkTS 内部格式化/读值/控制台执行接口由同步改异步并改为整页/行模型；`task` 级无用户可见功能变化，但 `pages/Index.ets` 与 `view/*` 的调用点需相应改写。
- **测试**：复制源码型验证脚本（format 326、data 237、shell 1008 等断言）退役，改写为 `cjpm test`；`entry/src/test` 中逻辑用例迁移，`ohosTest` 保留。
- **依赖/构建**：无新增第三方依赖；`engine` 模块体积与 `cjpm test` 时长上升，HAP 需重新实测体积基线；构建改为按 ABI 两次产出，CI 与本地构建脚本需支持指定架构并区分产物命名。
- **文档**：README 架构图、技术栈、验证章节、构建与分发说明（按 ABI 分包）以及「关于」页依赖说明同步更新。
