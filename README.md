[English](README.en.md) | **简体中文** | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md)

# Reddy

Reddy 是一款基于 **HarmonyOS NEXT** 的 Redis 图形化客户端，面向手机、平板与 2in1 设备。应用把 Redis 的连接管理、键浏览、值编辑、命令控制台与服务器观测整合到一套自适应界面里；界面与业务逻辑均由仓颉（Cangjie）实现，UI 通过仓颉 ArkUI 绑定直接渲染，连接、键浏览、值读写、终端、发布订阅与服务器概览等能力基于 `redis-sdk`，TLS 由仓颉 `stdx` + OpenSSL 提供。

> 当前版本：`2.0.1`（release） · 许可证：MIT License

## 功能特性

- **连接管理**：Standalone / Sentinel / Cluster 三种拓扑，RESP/RESP3 编解码，TLS，认证与逻辑库选择，凭据安全存储，连接失败后的可预期重连与错误提示。
- **键浏览**：基于 `SCAN` 的游标式增量加载，按分隔符做层级分组，键过滤、TTL / 类型等元信息展示与键删除。
- **值视图**：string、hash、list、set、zset、stream、bitmap、HyperLogLog、geo 及 RedisJSON 的结构化呈现；底层类型与逻辑类型分离（例如 string 承载的位图、zset 承载的 geo）；大键分批读取与分页。
- **内容探测**：全部在本地完成，多信号推断文本 / JSON / YAML / Hex 等候选视图，带置信度排序、语法高亮与折叠，视图偏好按类型记忆；支持大值截断与按需全量加载。
- **命令控制台**：任意 Redis 命令执行，历史与补全，结构化结果呈现，危险命令确认与输出容量控制；终端输出独立回显，不打扰其他功能。
- **消息工作台**：频道精确订阅与 `*`/`?` 模式订阅，PUBLISH 发布与送达回执、近期发布追溯；「消息」分段未读角标按已读状态累加/清零；消息详情浮层支持长内容截断提示与多格式视图。订阅意图按连接持久化，切换页面或连接后自动恢复且各连接独立。
- **Stream 工作台**：key 列表与条目时间线；XADD 一次提交多对字段/值（`XADD key f1 v1 f2 v2 ...`）；消费组创建/删除、以消费者身份读新消息、pending 列表、XACK 确认与 XCLAIM 认领，定时跟随轮询。
- **服务器概览**：INFO 分组、Keyspace 统计、趋势采样与集群节点视图。
- **设置与诊断**：只读模式、危险操作确认策略、显示偏好、阈值与刷新默认值、配置导入导出、凭据清理；自检压测与应用日志查看。
- **多端适配**：手机 / 平板 / 2in1 三档断点布局，浅色 / 深色 / 跟随系统主题，键盘与指针适配，智感握姿（需授权）。
- **多语言界面**：设置页可切换简体中文、繁体中文、日文、韩文、英文，默认「跟随系统」；系统语言不在支持范围内时回退英文。界面文案与引擎错误/状态提示随语言即时切换，日志正文与自检技术明细保留生成时原文。
- **反馈与关于**：跳转 GitHub Issues；关于页展示版本、构建信息、授权与第三方依赖澄清。

## 技术栈

| 层面 | 技术 |
| --- | --- |
| 应用语言 | Cangjie（`.cj`，仓颉 ArkUI 绑定） |
| 仓颉核心 | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| 原生 UI | 仓颉 ArkUI 绑定直接渲染，单一 HAP |
| 目标 API | API 26（HarmonyOS NEXT），兼容 SDK 6.1.1(24) |
| 设备类型 | phone / tablet / 2in1 |
| 构建体系 | DevEco Studio + hvigor + ohpm + cjpm |
| 系统能力 | `@kit.*`（ArkUI、AbilityKit、NetworkKit、BasicServicesKit、MultimodalAwarenessKit 等） |
| 工具脚本 | Node.js ESM（`.mjs`）、Bash（`.sh`）、PowerShell（`.ps1`） |

## 目录结构

```
reddy/
├── AppScope/                 应用级配置与资源（app.json5、应用名）
├── entry/                    唯一应用模块（单一 HAP）
│   ├── src/main/cangjie/     仓颉 UI 与应用入口（Ability、页面、面板、宿主层）
│   ├── logic/                纯逻辑子模块（host_core / uicore 与其单测）
│   ├── src/main/resources/   字符串、颜色、媒体与构建信息
│   ├── cjpm.toml             模块依赖（engine 与 entry/logic）
│   └── oh-package.json5      模块级依赖
├── engine/src/               仓颉纯逻辑引擎（连接、格式化、数据、外壳与宿主端口）
│   └── i18n/                 由 JSON 生成的五语仓颉文案表与 tr/tf 核心
├── i18n/                     五语文案 JSON 源、术语表与扫描基线
├── third_party/              redis-sdk / hyperion 源码与 stdx 预编译件
├── tools/                    构建部署与验证脚本（含 i18n-check.mjs 文案门禁）
├── docs/                     开发指南、走查记录与参考资料
├── oh-package.json5          应用级依赖（ohpm）
├── build-profile.json5       产品与模块构建配置
└── README*.md                多语言项目说明（点击顶部链接切换语言）
```

## 安装与构建

1. 安装支持 **API 26** 的 DevEco Studio 与 HarmonyOS NEXT SDK，以及 DevEco Cangjie 插件（`cjc 1.2.0-beta.rc3`）。
2. 在项目根目录安装依赖：

   ```bash
   ohpm install
   ```

   `third_party/stdx` 已随仓库提供裁剪后的官方预编译件，`third_party/redis-sdk` 与 `third_party/hyperion` 为已适配 OHOS 的仓颉源码。

3. 用 DevEco Studio 打开项目根目录，选择 `entry` 模块构建运行；或按 ABI 使用辅助脚本：

   ```bash
   powershell -File tools/build-abi.ps1                       # 默认 arm64-v8a（真机/发布）
   powershell -File tools/build-abi.ps1 -Abi x86_64           # 仅模拟器开发
   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # 缺系统 cjsdk 的模拟器
   ```

   产物归档到 `dist/reddy-<version>-<abi>.hap`，发布与分发只取 `arm64-v8a`。日常部署、截图与设备签名切换见 [开发指南](docs/development.md)。

### TLS 与证书

TLS 连接使用系统信任链；连接表单开启 TLS 后可「选择文件」载入自定义 CA，或在「高级」里粘贴 PEM，选中后会显示张数、DER 大小与 SHA-256 指纹，格式无效会阻止连接。自签证书连接时，「TLS 服务器名」请填证书 SAN 中的域名（如 `localhost`），填 IP 会触发 `bad certificate`。诊断页的仓颉自检（PING / DBSIZE / SCAN / readValue / 只读 / 超时 / 跨界类型 / 订阅推送）可在「设置 › 诊断 › 自检命令」查看结果。

## 验证

仓颉引擎纯逻辑单测与源码 lint（在 Windows 宿主直接运行，无需设备）：

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check        # 五语目录、生成表与硬编码中文门禁
```

真机集成测试、集群 / 哨兵环境搭建、国际化文案目录与设备走查命令见 [开发指南](docs/development.md#验证)。

## 第三方依赖

| 依赖 | 版本 | 许可证 | 用途 |
| --- | --- | --- | --- |
| `redis-sdk` | 3.0.0 | Apache-2.0（含运行时例外） | 仓颉 Redis 客户端，RESP2/RESP3、命令、订阅、哨兵与集群 |
| `hyperion` | 3.0.0 | Apache-2.0（含运行时例外） | `redis-sdk` 使用的仓颉 TCP 通信框架，含 TLS 客户端支持 |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0（含运行时例外） | 仓颉扩展库，提供 `stdx.net.tls`、`stdx.crypto.*` |
| `OpenSSL` | 3.x（ohos-rs 预编译） | Apache-2.0 | `stdx` TLS 的底层密码学实现 |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 单元测试框架，仅开发期使用 |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | 测试 mock 能力，仅开发期使用 |

`@kit.*` 与仓颉 SDK/运行时属于平台能力，不计入第三方依赖。`redis-sdk`、`hyperion` 源码位于 `third_party/`，`stdx` 预编译件随仓库提供（可用 `tools/fetch-stdx.ps1` 更新）。

## 许可

本项目以 [MIT License](LICENSE) 发布。第三方依赖分别按其各自许可证授权，详见上表。
