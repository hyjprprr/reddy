## Context

现状与约束（实测）：

- 仓库同时存在两个可运行工程：根工程 `entry`（ArkTS 页面 + `entry/src/main/cangjie` 的互操作核心，包名 `ohos_app_cangjie_entry`，`cjpm.toml` 依赖 `reddy_host`、`reddy_engine`、`redis_sdk`、`hyperion`）与 `cjapp`（独立仓颉 UI 工程，根包同样叫 `ohos_app_cangjie_entry`，子包 `ohos_app_cangjie_entry.ui`，另依赖 `reddy_ui_core`）。
- `hostkit` 提供 `reddy_host`（会话/订阅/TLS 看门狗）与 `reddy_host_core`（纯规则）两个仓颉包，被 `entry` 与 `cjapp` 同时引用。
- 根 `entry/src/main/module.json5` 仍指向 ArkTS 的 `EntryAbility` 与 `pages`；`cjapp/entry/src/main/module.json5` 指向 `ohos_app_cangjie_entry.MyAbilityStage` / `MainAbility`。
- 两个工程各有 `AppScope` 与资源目录，`cjapp/entry/build-profile.json5` 只开 `x86_64`，根 `entry` 已开 `arm64-v8a` + `x86_64`。
- 在途变更 `cangjie-ui-parity` 采用截图差异驱动，本变更取代它：布局真源改为 ArkTS 源码，且追加模块合并。
- 仓库内没有名为 “unslop” 的文档；本设计把「反 AI 味」落实为可执行的视觉准则（见 D6）。
- ArkTS 主导航实际是四项 `conns/terminal/pubsub/settings`（`entry/src/main/ets/pages/Index.ets:3206-3215`），键与服务器是「连接」工作区子页，诊断是设置页子栏目；主规格旧文的「五入口」随本变更修正。
- ArkTS 关于页的 `APP_VERSION / BUILD_TIME / BUILD_ID / TARGET_API` 来自 `buildProfileFields`（`entry/build-profile.json5` + `entry/hvigorfile.ts`），仓颉侧目前没有对应注入通道。
- 原 `entry` 的 `src/main/cangjie/types/**`、`oh-package.json5` 的 `.so` 依赖与 `adapters/` 平台端口实现，是 ArkTS 互操作期产物，需逐项判定删除或保留。
- 仓颉单测约定为 `<src-dir>/test`（见 `hostkit/core/src/test`、`cjapp/core/src/test`），合并后需在 `entry` 内建立等价测试目录与运行入口。

## Goals / Non-Goals

**Goals:**

- 四个一级页（连接/终端/订阅/设置）与关键二级页（键、值、服务器、Stream、诊断、关于）在结构、状态、操作逻辑与动效上与 ArkTS 版等价。
- `entry` 成为唯一应用模块，原 `cjapp`、`cjapp/core`、`hostkit` 源码并入；`engine` 为唯一外部仓颉模块。
- 合并过程中每一步都可构建，失败可回退。
- 删除 ArkTS 运行时页面后仍保留可追溯的布局真源与截图基线。

**Non-Goals:**

- 不改 `engine` 的协议/格式化/数据行为，不改持久化格式与安全边界。
- 不改 `third_party/**`。
- 不新增 ArkTS 版没有的功能。交互逻辑与可观察的动效状态 MUST 与 ArkTS 版一致；验收以正常观看下的视觉/行为一致为准，不把逐帧像素级复刻作为验收口径。
- 不保留 ArkTS 备份扩展（`EntryBackupAbility`）；该能力在 `cjapp` 中本就不存在，且不属于页面效果/操作逻辑，按「明确放弃并记录」处理。

## Decisions

### D1：ArkTS 源码为布局真源，截图为验收证据

每一页先读 `entry/src/main/ets/**` 对应实现（组件树、`Breakpoints`/`ShellNav` 分支、`UiMetrics`/`GlassTokens` 数值、状态与事件），形成「ArkTS 结构 → 仓颉结构」映射表，再写仓颉 UI；叠图只回答「渲染是否一致」。

备选：沿用旧变更的纯截图驱动。否——截图看不出交互分支、状态迁移与断点逻辑，容易做出「像但不好用」的界面。

### D2：物理并入 `entry`，包边界改为子包，避免跨模块引用

- `hostkit/src/**` → `entry/src/main/cangjie/host/`，包名 `ohos_app_cangjie_entry.host`。
- `hostkit/core/src/**` → `entry/logic/src/host_core/`，包名 `reddy_logic.host_core`。
- `cjapp/core/src/**` → `entry/logic/src/uicore/`，包名 `reddy_logic.uicore`。
- `cjapp/entry/src/main/cangjie/**` 的根文件 → `entry/src/main/cangjie/`，`ui/**` → `entry/src/main/cangjie/ui/`（沿用 `ohos_app_cangjie_entry.ui`）。
- `entry/logic` 是 `entry` 内的纯逻辑子模块（`cjpm.toml` 名 `reddy_logic`，只含 host core/UI core 与测试），`entry/cjpm.toml` 通过 `reddy_logic = { path = "./logic" }` 引用；它不是顶层应用模块，也不产出独立 HAP。
- 更新全部 `import reddy_host.*` / `reddy_host_core.*` / `reddy_ui_core.*` 为 `ohos_app_cangjie_entry.host.*` / `reddy_logic.host_core.*` / `reddy_logic.uicore.*`；`entry/cjpm.toml` 删除 `reddy_host`、`reddy_ui_core` 依赖，只保留 `reddy_engine`、`reddy_logic` 与 `third_party` 引用。
- 删除前先审计原 `entry` 的 ArkTS 互操作资产：`index.cj`、`host.cj`、`*_bridge.cj` 无引用则删；`adapters/` 若仍被宿主机或引擎用作 `LoggerPort`/`FsPort` 平台实现则保留并改包名；`src/main/cangjie/types/**` 与 `entry/oh-package.json5` 的 `libohos_app_cangjie_entry.so` 依赖在改用仓颉 Ability 后移除（`cjapp/entry` 无此依赖）。

备选：保留 `hostkit`/`cjapp/core` 作为独立 cjpm 模块，仅在根工程聚合。否——违背「外部只保留 engine」的目标，且两套工程仍是负担。

### D3：Ability 与模块清单切换到仓颉入口

`entry/src/main/module.json5` 采用 `cjapp` 的仓颉形态：`srcEntry` 指向 `ohos_app_cangjie_entry.MyAbilityStage`，`EntryAbility` 指向 `ohos_app_cangjie_entry.MainAbility`；移除 ArkTS 的 `pages`、`EntryBackupAbility` 及其 ets，并记录「备份扩展随 ArkTS 页面一并放弃」的偏离说明。权限取两边并集：保留 `INTERNET`、`GET_NETWORK_INFO`，并保留 ArkTS 版的 `DETECT_GESTURE`（智感握姿开关仍需要），补回 `reason`/`usedScene` 文案。合并两套 `resources` 时按名称去重，冲突项以 ArkTS 版的可见文案与配色为准；`AppScope` 版本取 `2.0.0`（合并后的首个仓颉单模块版本）。

### D4：ets 先归档后删除，删除按「不再被运行时引用」判定

把 `entry/src/main/ets/**` 作为布局真源归档到 `docs/reference/arkts-source/`（仅归档，不参与构建），把现有成对截图补到 `docs/reference/`；然后按目录删除：`pages/`、`view/`、`service/`、`shell/`、`format/`、`data/`、`storage/`、`theme/`、`vm/`、`cj/`、`entryability/`、`entrybackupability/`、`common/`。判定标准是：仓颉侧无引用、`module.json5` 无引用、构建与启动均通过。回滚依赖 git，不额外造备份分支。

### D5：分阶段迁移，始终保持可构建

顺序：① 迁入 `host`/`uicore` 源码并改包名 → ② 迁入 `cjapp` UI 源码，解决同名符号 → ③ 切 Ability 与资源 → ④ 根工程一次构建跑通（先不删 ets）→ ⑤ 逐页对齐与叠图 → ⑥ 归档并删除 ets → ⑦ 删除 `cjapp/`、`hostkit/` → ⑧ 全量回归。任何一步失败只回退该步。

### D6：「反 AI 味」落地为可检查的视觉规则

- 每页只有一个主行动与一个视觉焦点；次要信息降级为弱文字/分隔线，不做大面积同权重卡片。
- 不使用无信息量的装饰：无意义渐变、发光、重复图标、emoji 图标、模板化欢迎语一律不引入。
- 靠对齐、留白、字重与层级建立秩序，而不是靠阴影和圆角堆叠。
- 颜色、圆角、间距、字号、行高、阴影、动效时长全部进 `UI_TOKENS`；共享组件（顶栏、底部导航、卡片、分区栏、按钮）只保留一份实现。
- 图标沿用 ArkTS 的单色文字字形（`⇄ ›_ ◎ ⚙`，见 `entry/src/main/ets/pages/Index.ets:3208-3215`），不擅自换成 `SymbolGlyph`；这些是线形字符，不属于 emoji。
- 页面走查时逐条对照以上规则，作为「反 AI 味」的验收口径。

### D7：动效用 ArkUI 原生能力，缺失则平滑降级

页面/分区切换用 `Navigation` 或 `animateTo` 的透明度+位移；导航选中态用 `animateTo` 200–250ms；列表用 `List` 默认惯性 + `edgeEffect`；按压用 `stateStyles` 或触摸态改色。验收口径是「操作逻辑一致 + 可观察动效方向/时长同量级」，不要求逐帧一致。能力缺失时降级为「无动效但不位移、不闪烁」，并在走查记录中标注降级项，且不得影响操作逻辑一致性。

### D8：纯逻辑放在 `entry/logic` 子模块，测试在开发机直接运行

- `entry` 根包必然包含 Ability/ArkUI 等平台依赖，`cjpm test` 在开发机会因 `ohos.*` 依赖失败（实测：`root package imports ohos.app.ability.ui_ability ... not added as dependency`）。
- 因此把 host core 与 UI core 放到 `entry/logic`（`cjpm.toml` 名 `reddy_logic`，`src-dir = "./src"`），测试放 `entry/logic/src/test`；`entry/cjpm.toml` 用 `path = "./logic"` 引用它，随 `entry` 一起维护，不是顶层模块。
- `tools/cj-test.ps1` 同时运行 `engine` 与 `entry/logic` 两个 `cjpm test`，任一失败则整体失败。
- 备选：把纯逻辑留在 `entry/src/main/cangjie` 并尝试 `cjpm test`。否——实测根包平台依赖导致不可运行；备选：为测试单独建顶层模块。否——违背「外部只保留 engine」的目标。

### D9：关于页构建信息由 hvigor 生成资源注入

`buildProfileFields` 只对 ArkTS 的 `BuildProfile` 生效，仓颉侧读不到。改为在 `entry/hvigorfile.ts` 的现有 hook 中额外把 `APP_VERSION / BUILD_TIME / BUILD_ID / TARGET_API` 写入 `entry/src/main/resources/rawfile/build_info.json`；仓颉关于页启动时读取该文件，缺失或解析失败时显示「未注入」。这样仍然不在源码里硬编码构建号，也不引入 ArkTS 运行时。

### D10：合并顺序保证「先可构建，再对齐，最后删除」

先建立测试与构建信息通道，再做逐页对齐，最后删除 ets/旧工程。任何一步都以「根工程能构建 + 能启动」为门槛，避免在不可构建状态下继续堆改动。

## Risks / Trade-offs

- [包名重命名遗漏导致大面积编译错误] → 先只迁 `host`/`uicore` 并全局替换 import，编译通过后再迁 UI；分两次提交，便于定位。
- [同名符号冲突（两套根包都叫 `ohos_app_cangjie_entry`）] → 迁入前先 grep 重复的顶层类型/函数名，冲突项按业务前缀改名，不做声明合并。
- [资源同名冲突（color/string/media/profile）] → 合并前先 diff 同名文件，按「ArkTS 可见文案优先、仓颉新增资源保留」处理，最后以构建与启动验证。
- [删除 ets 后失去布局对照] → D4 的归档先于删除；截图基线与源码都在 `docs/reference/`。
- [动效或滚动在仓颉 ArkUI 上能力不足] → D7 的降级路径；不以牺牲正确性换动效。
- [模拟器/ABI/签名导致无法验证] → `x86_64` 仅开发验证，发布 `arm64-v8a`；真机签名由本机 `local.properties` 注入，不入库。
- [一次合并过大难以评审] → 按 D5 分步提交，每步有独立验收（构建、启动、页面截图）。
- [仓颉测试在 `entry` 内跑不起来] → 按 D8 先验证 `<src-dir>/test` 的 `cjpm test`；若框架不接受，退化为独立 test 子包并由脚本运行，测试入口不能丢。
- [关于页构建信息缺失造成回退] → 按 D9 通过 rawfile 注入，读取失败显示「未注入」。
- [备份扩展删除属行为偏离] → 已在 Non-Goals 明确放弃；需在变更说明与 README 中记录，避免被当成 bug。
- [互操作 types/oh-package 残留] → 按 D2 的审计清单逐项删除，删后必须构建 + 启动验证。

## Migration Plan

1. 暂停并归档 `cangjie-ui-parity`，把它的截图基线与差异清单并入本变更的参考目录。
2. 迁 `host`/纯逻辑源码与测试，改包名与 import，扩展 `tools/cj-test.ps1` 覆盖 `engine` 与 `entry/logic`，根工程构建 + 测试通过。
3. 在 `entry/hvigorfile.ts` 注入 `build_info.json`（D9），构建后确认文件存在且内容随构建时间变化。
4. 迁 `cjapp` UI 源码与资源，切 `module.json5` 到仓颉 Ability，构建并启动通过（ets 暂留）。
5. 按 D1 逐页对齐，逐页抓取深浅叠图，差异清零后进入下一页。
6. 归档 ets 源码，删除不再需要的 ets、ArkTS 桥接、互操作 `types/` 与 `oh-package` 中的 `.so` 依赖，构建启动回归。
7. 删除 `cjapp/`、`hostkit/` 与各自构建入口，更新 README 与构建脚本。
8. 跑一次深浅两套 × 全部一级页 + 关键二级页的全量叠图与功能冒烟，作为收尾验收。

回滚：每步独立提交；失败时回退当前步，保留已完成步骤。引擎与 `third_party` 不参与回滚。
