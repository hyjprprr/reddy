# Reddy

Reddy 是一款基于 **HarmonyOS NEXT / ArkTS** 的 Redis 图形化客户端，面向手机、平板与 2in1 设备。应用把 Redis 的连接管理、键浏览、值编辑、命令控制台与服务器观测整合到一套自适应界面里，协议解析与数据路由均为自研实现，不依赖第三方 Redis 客户端库。

> 当前版本：`1.0.1`（release） · 许可证：Apache License 2.0

## 功能特性

- **连接管理**：Standalone / Sentinel / Cluster 三种拓扑，RESP/RESP3 编解码，TLS，认证与逻辑库选择，凭据安全存储，连接失败后的可预期重连与错误提示。
- **键浏览**：基于 `SCAN` 的游标式增量加载，按分隔符做层级分组，键过滤、TTL / 类型等元信息展示与键删除。
- **值视图**：string、hash、list、set、zset、stream、bitmap、HyperLogLog、geo 及 RedisJSON 的结构化呈现；底层类型与逻辑类型分离（例如 string 承载的位图、zset 承载的 geo）；大键分批读取与分页。
- **内容探测**：全部在本地完成，多信号推断文本 / JSON / YAML / Hex 等候选视图，带置信度排序、语法高亮与折叠，视图偏好按类型记忆；支持大值截断与按需全量加载。
- **命令控制台**：任意 Redis 命令执行，历史与补全，结构化结果呈现，危险命令确认与输出容量控制；终端输出独立回显，不打扰其他功能。
- **消息工作台**：频道精确订阅与 `*`/`?` 模式订阅，PUBLISH 发布与送达回执、近期发布追溯；「消息」分段未读角标按已读状态累加/清零；消息详情浮层支持长内容截断提示与多格式视图。订阅意图按连接持久化，切 dock/换连接后自动恢复且各连接独立。
- **Stream 工作台**：key 列表与条目时间线；XADD 一次提交多对字段/值（`XADD key f1 v1 f2 v2 ...`）；消费组创建/删除、以消费者身份读新消息、pending 列表、XACK 确认与 XCLAIM 认领，定时跟随轮询。
- **服务器概览**：INFO 分组、Keyspace 统计、趋势采样与集群节点视图。
- **设置与诊断**：只读模式、危险操作确认策略、显示偏好、阈值与刷新默认值、配置导入导出、凭据清理；自检压测与应用日志查看。
- **多端适配**：手机 / 平板 / 2in1 三档断点布局，浅色 / 深色 / 跟随系统主题，键盘与指针适配，智感握姿（需授权）。
- **反馈与关于**：跳转 GitHub Issues；关于页展示版本、构建信息、授权与第三方依赖澄清。

## 技术栈

| 层面 | 技术 |
| --- | --- |
| 应用语言 | ArkTS（`.ets`），ArkUI 声明式开发 |
| 目标 API | API 26（HarmonyOS NEXT），兼容 SDK 6.1.1(24) |
| 设备类型 | phone / tablet / 2in1 |
| 构建体系 | DevEco Studio + hvigor + ohpm |
| 系统能力 | `@kit.*`（ArkUI、AbilityKit、NetworkKit、BasicServicesKit、MultimodalAwarenessKit 等） |
| 工具脚本 | Node.js ESM（`.mjs`）、Bash（`.sh`） |

仓库的 `.gitattributes` 显式把 `.ets` 声明为 **ArkTS**，避免 GitHub Linguist 将本项目误判为 TypeScript。

## 目录结构

```
reddy/
├── AppScope/                 应用级配置与资源（app.json5、应用名）
├── entry/
│   ├── src/main/ets/
│   │   ├── pages/            页面入口与导航编排
│   │   ├── view/             UI 组件（连接、键、值、设置、控制台、诊断等）
│   │   ├── service/          连接、数据、设置与反馈服务
│   │   ├── domain/           命令策略、拓扑与领域模型
│   │   ├── protocol/         RESP 编解码与协议层
│   │   ├── format/           内容探测、JSON/YAML 树与富文本渲染
│   │   ├── storage/          连接配置、偏好与本地存储
│   │   ├── theme/ shell/     主题、断点与快捷键
│   │   └── common/           日志等公共能力
│   ├── src/main/resources/   字符串、颜色、媒体与页面配置
│   ├── src/test/             hypium 单元测试
│   └── oh-package.json5      模块级依赖
├── tools/                    构建部署脚本、mock Redis 与验证脚本
├── design/                   开发过程截图（本地参考，不入库）
├── oh-package.json5          应用级依赖（ohpm）
├── build-profile.json5       产品与模块构建配置
├── .gitattributes            Git 属性与开发语言声明
└── README.md
```

## 环境与构建

1. 安装支持 **API 26** 的 DevEco Studio，并配置 HarmonyOS NEXT SDK。
2. 在项目根目录安装依赖：

   ```bash
   ohpm install
   ```

3. 用 DevEco Studio 打开项目根目录，选择 `entry` 模块构建运行；或在 Git Bash 中使用辅助脚本：

   ```bash
   bash tools/dev-run.sh build     # 仅构建 HAP
   bash tools/dev-run.sh deploy    # 构建 + 安装 + 重启，默认设备 127.0.0.1:5555
   bash tools/dev-run.sh shot      # 部署后截图
   ```

   可通过 `DEVECO_HOME`、`DEVICE` 环境变量覆盖本机 DevEco 路径与目标设备。

4. 需要可控的服务端行为时，可启动内置 mock：

   ```bash
   node tools/mock-redis.mjs --port 6380
   ```

   该 mock 支持半包、MOVED/ASK 重定向、超时、断连等故障注入，便于验证协议层。

> `local.properties` 保存本机 SDK / 工具链绝对路径，`entry/build` 下的 `BuildProfile` 由 hvigor 在构建时生成，二者均不入库。

## 验证

`tools/` 下提供按模块划分的 Node 验证脚本，例如：

```bash
node tools/verify-format.mjs      # 内容探测、JSON/YAML 富文本
node tools/verify-shell.mjs       # 外壳、导航与关于页
node tools/verify-settings.mjs    # 设置项与持久化
node tools/verify-keybrowser.mjs  # 键列表与分组
node tools/verify-data.mjs        # 数据读写
```

运行前无需连接设备；涉及真机的走查使用 `tools/ui.sh`（控件树 dump / 截图）。

## 第三方依赖

| 依赖 | 版本 | 许可证 | 用途 |
| --- | --- | --- | --- |
| `yaml` | 1.10.2 | ISC | 运行时将已解析的 JSON 序列化为 YAML；不解析用户输入的 YAML |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 单元测试框架，仅开发期使用 |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | 测试 mock 能力，仅开发期使用 |

`@kit.*` 属于 HarmonyOS 系统 SDK，不计入第三方依赖。Redis 协议栈、连接路由、数据浏览与格式化能力均为本项目自研。关于页的「第三方依赖」栏目与本表保持一致。

## 许可

本项目以 [Apache License 2.0](LICENSE) 发布。第三方依赖分别按其各自许可证授权，详见上表。
