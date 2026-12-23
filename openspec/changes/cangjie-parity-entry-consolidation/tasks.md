## 1. 基线与旧变更收敛

- [x] 1.1 归档在途变更 `cangjie-ui-parity`（截图基线与差异清单一并保留），验证 `openspec list` 中不再有并列的视觉对齐变更
- [ ] 1.2 补齐 ArkTS 与仓颉成对基线截图（四个一级页 + 键浏览/值/Stream/诊断/关于，深浅各一套），存入 `docs/reference/`，验证每页都有「参考/现状」两张且分辨率一致（允许临时安装 ArkTS 构建的包抓图）
- [ ] 1.3 逐页阅读 `entry/src/main/ets/**`，产出「ArkTS 结构 → 仓颉结构」映射表；映射表必须写明主导航为四项（`Index.ets:3206-3215`）、键/服务器是连接子页、诊断是设置子栏目、关于页四项构建信息，验证覆盖全部一级页与关键二级页

## 2. 宿主层、UI 核心与测试并入 entry

- [x] 2.1 将 `hostkit/src/**` 迁入 `entry/src/main/cangjie/host/`，包名改为 `ohos_app_cangjie_entry.host`，验证 `entry` 仓颉编译通过且无 `reddy_host` 引用残留
- [x] 2.2 将 `hostkit/core/src/**` 迁入 `entry/logic/src/host_core/`（包名 `reddy_logic.host_core`），其单测迁到 `entry/logic/src/test/`（包名 `reddy_logic.test`），验证 `powershell -File tools/cj-test.ps1` 通过
- [x] 2.3 将 `cjapp/core/src/**` 迁入 `entry/logic/src/uicore/`（包名 `reddy_logic.uicore`），其三个单测迁到 `entry/logic/src/test/`，验证 `powershell -File tools/cj-test.ps1` 通过
- [x] 2.4 更新 `entry/cjpm.toml`：移除 `reddy_host` 与 `reddy_ui_core` 路径依赖，改为引用 `engine` 与 `entry/logic` 纯逻辑子模块，验证依赖清单与设计一致且构建成功
- [x] 2.5 全局替换旧的 `reddy_host.*` / `reddy_host_core.*` / `reddy_ui_core.*` import 为 `ohos_app_cangjie_entry.host.*` / `reddy_logic.*`，验证无编译错误、无遗漏引用
- [x] 2.6 扩展 `tools/cj-test.ps1` 覆盖 `engine` 与 `entry/logic` 两处 `cjpm test`，执行 `powershell -File tools/cj-test.ps1` 验证 engine 225 项与逻辑 18 项全部通过
- [x] 2.7 审计 `entry/src/main/cangjie/adapters/**` 的端口实现引用：结论是仅被 ArkTS 探针桥 `host.cj` 引用，适配器随 6.2 与桥接一起删除，验证当前构建通过

## 3. 仓颉 UI 迁入、Ability 与构建信息

- [x] 3.1 将 `cjapp/entry/src/main/cangjie/**` 迁入 `entry/src/main/cangjie/`（`ui/**` 保持 `ohos_app_cangjie_entry.ui`），验证根包与 `ui` 子包均编译通过
- [x] 3.2 排查并解决两套同名根包引入的同名顶层类型/函数冲突（按业务前缀改名，不做声明合并），验证 `grep` 无重复顶层定义且编译通过
- [x] 3.3 合并 `cjapp/entry/src/main/resources` 到 `entry/src/main/resources`，解决同名 color/string/media/profile 冲突并移除 ArkTS 专用 `main_pages`，验证资源编译通过、页面文案与配色正确
- [x] 3.4 改写 `entry/src/main/module.json5`：`srcEntry` 指向 `ohos_app_cangjie_entry.MyAbilityStage`，`EntryAbility` 指向 `MainAbility`，移除 ArkTS `pages` 与 `EntryBackupAbility`（记录「备份扩展随 ArkTS 一并放弃」），补齐 `DETECT_GESTURE` 权限文案，验证安装启动进入仓颉首屏
- [x] 3.5 更新 `AppScope/app.json5` 版本为 `2.0.0` 与根构建配置（保留 arm64+x86_64），验证根工程一次构建产出单一 HAP
- [ ] 3.6 在 `entry/hvigorfile.ts` hook 中注入 `entry/src/main/resources/rawfile/build_info.json`（`APP_VERSION/BUILD_TIME/BUILD_ID/TARGET_API`），连续两次构建验证构建时间变化、文件可被仓颉读取
- [x] 3.7 删除 `entry/src/main/cangjie/types/**` 与 `entry/oh-package.json5` 的 `libohos_app_cangjie_entry.so` 依赖，验证构建与启动无异常

## 4. 页面结构对齐

- [ ] 4.1 连接页：空态（插画+说明+主按钮）与列表态（分组/卡片行/行内操作）按源码重排，叠图验证无 high/medium 差异
- [ ] 4.2 终端页：输出区、输入条、历史/补全入口的区域划分与空态文案按源码对齐，叠图验证无 high/medium 差异
- [ ] 4.3 订阅页：频道/消息流/发布表单的分区与空态按源码对齐，叠图验证无 high/medium 差异
- [ ] 4.4 设置页：左侧竖排分区栏 + 右侧卡片分组 + 竖排水印，六个分区可切换；关于子页展示版本/构建时间/构建标识/目标 API（读 `build_info.json`，缺失显示「未注入」），叠图验证无 high/medium 差异
- [ ] 4.5 键浏览页与值查看/编辑页：作为连接工作区子页，列表/树切换、类型着色、值预览与编辑区按源码对齐，叠图验证无 high/medium 差异
- [ ] 4.6 Stream 与诊断页：时间线、消费组/ACK 区域、自检与日志分区按源码对齐，叠图验证无 high/medium 差异

## 5. 交互逻辑与动效

- [ ] 5.1 校对本页状态机：加载/空/错误/禁用/确认状态与 ArkTS 版一致，逐页走查并记录「操作→状态→提示」对照，验证无多余步骤或静默失败
- [ ] 5.2 主导航为四项（连接/终端/订阅/设置），键与服务器在连接工作区内切换，诊断在设置内；切换动效 200–250ms，连续快速切换 5 次验证无残影、无白闪
- [ ] 5.3 卡片与主按钮按压缩放/变色反馈，列表惯性滚动与边界回弹，验证快速滑动不卡顿、底部有回弹
- [ ] 5.4 主题切换过渡（深浅切换不闪白、不丢滚动位置），验证三个主题模式切换后页面颜色同步
- [ ] 5.5 「反 AI 味」与图标走查：逐页确认单一主行动与焦点、无装饰性渐变/重复图标/模板文案；主导航沿用 `⇄ ›_ ◎ ⚙` 单色字形，形成走查记录

## 6. ets 归档与删除

- [x] 6.1 将 `entry/src/main/ets/**`、`entry/src/ohosTest/ets/**` 与 `entry/src/mock/**` 归档到 `docs/reference/arkts-source/`（不参与构建），验证归档内容完整、可从文档目录查阅
- [x] 6.2 确认仓颉侧、`module.json5`、构建配置均不再引用后，删除 ArkTS 页面/视图/服务/桥接与互操作 `types/**`，验证构建与启动通过、运行日志无 ArkTS 页面加载
- [ ] 6.3 删除后复跑一次深浅两套一级页叠图与功能冒烟，验证删除未改变运行时表现

## 7. 旧工程移除与构建收口

- [ ] 7.1 删除 `cjapp/` 与 `hostkit/` 目录及其构建入口，验证仓库中不再存在这两个目录、也无脚本引用
- [ ] 7.2 更新 README、目录结构说明与构建/测试脚本（根 `tools/build-abi.ps1`、`tools/cj-test.ps1`），验证文档描述与实际仓库一致
- [ ] 7.3 在干净环境执行 `powershell -File tools/build-abi.ps1 -Abi x86_64` 与 `-Abi arm64-v8a`，再用 `devecocli run --skip-build` 启动，验证各自只产出一个单架构 HAP 且可安装运行

## 8. 收尾验收

- [ ] 8.1 全量叠图：深浅两套 × 全部一级页 + 关键二级页，逐页比对，差异清零或每项有书面保留说明
- [ ] 8.2 功能冒烟：连接真实 Redis → 扫描键 → 预览/编辑值 → 终端执行命令 → 订阅收消息 → Stream 读条目 → 设置切换 → 关于页信息，验证表现层重排后功能无回退
- [ ] 8.3 运行 `powershell -File tools/cj-test.ps1`，验证 engine、host core 与 UI core 测试全部通过
- [ ] 8.4 最终结构审计：确认 `entry` 为唯一应用模块、`engine` 为唯一外部仓颉模块、`third_party/**` 无改动、无 ets 运行时引用、无 `cjapp/`/`hostkit/` 残留
