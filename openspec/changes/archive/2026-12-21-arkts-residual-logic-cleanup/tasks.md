# Tasks

## 1. 通用异步桥抽取

- [x] 1.1 新建 `entry/src/main/ets/cj/EngineAsync.ets`，迁入 `engineAsync`、请求号生成与超时逻辑，`FormatEngine`/`ValueEngine`/`ServerEngine`/`KeyTreeEngine` 改引用新模块，验证 `arkts_check` 无新增错误
- [x] 1.2 删除 `format/FormatEngine.ets` 中重复的桥接实现并保留格式化适配入口，验证 `rg "engineAsync" entry/src/main/ets` 只出现 `cj/EngineAsync.ets` 定义与各域适配调用
- [x] 1.3 运行 `powershell -File tools/cj-test.ps1` 与 `devecocli build`，验证异步请求/应答与构建均通过

## 2. 格式化与探测收口

- [x] 2.1 对照 `engine/src/format` 列出 ArkTS 重复模块（探测、解码链、解压、JSON 树、视图偏好、限制），把仍缺失的边界用例补进 `engine/src/test`，验证 `cjpm test` 全绿
- [x] 2.2 删除重复的探测/解码/解压/JSON 树 ArkTS 实现及其单测，保留 `FormatTypes`、颜色/片段拼装与字体缩放等渲染辅助，验证 `arkts_check` 通过且 `Index.ets`/`view/*` 编译无缺符号
- [ ] 2.3 用 mock Redis 人工走查文本/JSON/十六进制/Base64/压缩视图切换与「加载更多」，验证切换过程不产生服务端命令且行数与截断提示正确

## 3. 值模型与读写收口

- [x] 3.1 对照 `engine/src/{data_types,handlers,value_reader,value_writer,value_actions,value_edit}.cj` 补做等价断言到 `engine/src/test`，验证 `cjpm test` 覆盖 string/hash/list/set/zset/stream/bitmap/HLL/geo
- [x] 3.2 将 `data/ValueWriter`、各 `data/handlers/*`、`HandlerRegistry`、`Detect` 的规则计算改为调用引擎出口，ArkTS 仅保留 DTO 映射与 `DataTypes`，验证 `arkts_check` 与 `devecocli build` 通过
- [x] 3.3 删除已无引用的读写/判定 ArkTS 文件与单测，验证 `rg "ValueWriter|HandlerRegistry|new ValueReader" entry/src/main/ets` 不再命中残留逻辑实现
- [ ] 3.4 真机走查键列表 → 值读取 → 编辑写回 → 只读拦截，验证写后无需手动刷新且只读操作未发送到服务端

## 4. 外壳模型收口

- [x] 4.1 对照 `engine/src/{key_tree,key_filter,key_list,conn_tree,console_model,console_run,pubsub_model,stream_model,breakpoints,shell_nav}.cj` 补齐 `engine/src/test` 断言，验证树展开/过滤、引号切分、订阅淘汰与流追加用例全绿
- [x] 4.2 删除 `shell/` 下重复的树展开/过滤、连接分组、控制台切分、订阅/流与导航计算，保留 `KeyRow`/`TreeRow` 类型、`KeyDataSource`/`TreeDataSource` 与展示辅助，验证 `arkts_check` 通过
- [x] 4.3 确认 `pages/Index.ets`、`view/{KeyPane,ConnPane,ConsolePane,PubSubPane}.ets` 调用点改为引擎出口，验证 `devecocli build` 成功
- [ ] 4.4 真机走查 10 万级键树展开、连接文件夹增删改移动、控制台 `PING`/错误行、订阅收发与流加载更多，验证行为与改造前一致

## 5. 宿主存储与设置收口

- [x] 5.1 对照 `engine/src/{profile_model,profile_transfer,settings_model,theme_model,log_model,issue_model}.cj` 补齐配置版本迁移、损坏降级、上限淘汰与脱敏断言，验证 `cjpm test` 全绿
- [x] 5.2 删除 `storage/` 与 `service/{settings,theme,feedback}` 中重复的模型/迁移/校验逻辑，只保留 `@ohos` Preferences/文件/HTTP 端口实现与对象映射，验证 `arkts_check` 通过
- [ ] 5.3 走查设置项非法刷新间隔回落、主题跟随系统、日志上限淘汰、配置导入导出不含密码与反馈失败提示，验证界面显示与持久化一致

## 6. 会话适配收口

- [x] 6.1 对照 `engine/src/{connection_options,handshake,router,db_switch,session_executor}.cj` 补齐参数规范化、握手错误分类、拓扑路由与切库判定断言，验证 `cjpm test` 全绿
- [x] 6.2 删除 `service/session/` 中重复的规则计算，保留 `CangjieSession` 的状态事件桥接与会话方法，验证 `arkts_check` 与 `devecocli build` 通过
- [ ] 6.3 真机走查 Standalone/Sentinel/Cluster 连接、错误提示、SELECT 切库与批量执行，验证连接与切库行为一致

## 7. 全量验证与文档核对

- [x] 7.1 运行 `powershell -File tools/cj-test.ps1`，验证用例总数不低于清理前基线且全部通过
- [x] 7.2 运行 `arkts_check` 与 `devecocli build`，验证无错误、无残留引用、HAP 产物正常
- [x] 7.3 按 README 的四拓扑命令重跑单机/集群/哨兵/TLS 集成回归，验证各项通过且会话自检报告完整
- [x] 7.4 核对 README 与「关于」页的架构与依赖描述，验证仍与最终代码一致（无「逐步迁移」「ArkTS 回退」等过时表述）

## Workflow follow-up

- 所有任务完成后运行 `openspec validate arkts-residual-logic-cleanup --strict` 并归档变更。
- 归档后同步主规格（如本次确无行为变化则仅归档任务与设计记录）。
