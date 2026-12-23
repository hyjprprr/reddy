# Reddy

Reddy 是一款基于 **HarmonyOS NEXT / ArkTS** 的 Redis 图形化客户端，面向手机、平板与 2in1 设备。应用把 Redis 的连接管理、键浏览、值编辑、命令控制台与服务器观测整合到一套自适应界面里。界面由 ArkTS / ArkUI 实现；连接、键浏览、值读写、终端、发布订阅与服务器概览等后端能力由仓颉（Cangjie）引擎承担，基于 `redis-sdk`，TLS 由仓颉 `stdx` + OpenSSL 提供。ArkTS 侧仅保留 UI 与纯展示逻辑，不存在数据路径回退实现。

> 当前版本：`1.0.2`（release） · 许可证：MIT License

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
| 应用语言 | ArkTS（`.ets`，`entry`）+ Cangjie（`.cj`，`cjapp` 原生 UI） |
| 仓颉核心 | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| 原生 UI | `cjapp` 用仓颉 ArkUI 绑定直接渲染，独立 HAP，不含 ArkTS 页面与 `.abc` |
| 目标 API | API 26（HarmonyOS NEXT），兼容 SDK 6.1.1(24) |
| 设备类型 | phone / tablet / 2in1 |
| 构建体系 | DevEco Studio + hvigor + ohpm + cjpm |
| 系统能力 | `@kit.*`（ArkUI、AbilityKit、NetworkKit、BasicServicesKit、MultimodalAwarenessKit 等） |
| 工具脚本 | Node.js ESM（`.mjs`）、Bash（`.sh`）、PowerShell（`.ps1`） |

仓库的 `.gitattributes` 显式把 `.ets` 声明为 **ArkTS**、`.cj` 声明为 **Cangjie**，
避免 GitHub Linguist 将本项目误判为 TypeScript，并将 `third_party/` 标记为 vendored。

## 目录结构

```
reddy/
├── AppScope/                 应用级配置与资源（app.json5、应用名）
├── entry/
│   ├── src/main/ets/
│   │   ├── pages/            页面入口与导航编排
│   │   ├── view/             UI 组件（连接、键、值、设置、控制台、诊断等）
│   │   ├── service/          连接、数据、设置与反馈服务
│   │   ├── cj/               仓颉互操作桥接
│   │   ├── data/             值/键元信息 DTO 与数据层适配
│   │   ├── format/           展示层格式渲染（探测与解码逻辑在仓颉引擎）
│   │   ├── storage/          连接配置、偏好与本地存储
│   │   ├── theme/ shell/     主题、断点与快捷键
│   │   └── common/           日志等公共能力
│   ├── src/main/cangjie/     仓颉核心（redis-sdk 接入、TLS、互操作导出）
│   ├── src/main/resources/   字符串、颜色、媒体与页面配置
│   ├── src/test/             hypium 单元测试
│   └── oh-package.json5      模块级依赖
├── cjapp/                    原生仓颉 UI 应用（独立 HAP，自带 core/theme 与 docs/）
├── hostkit/                  共享宿主层（连接/订阅生命周期、看门狗、平台适配）
├── engine/src/               仓颉纯逻辑引擎（连接、格式化、数据、外壳与宿主端口）
├── third_party/              redis-sdk / hyperion 源码与 stdx 预编译件
├── tools/                    构建部署脚本、mock Redis、stdx 拉取与验证脚本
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

   > 仓颉核心依赖：安装 DevEco Cangjie 插件（`cjc 1.2.0-beta.rc3`）。
   > `third_party/stdx` 已随仓库提供裁剪后的官方预编译件，
   > `third_party/redis-sdk` 与 `third_party/hyperion` 为已适配 OHOS 的仓颉源码。
   > 如需重新拉取完整 `stdx` 发行版，可执行 `powershell -File tools/fetch-stdx.ps1`。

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

多台调试设备的签名材料按型号存放在 `.sign/<型号>.json`（例如 `Mate-80-Pro-Max.json`、`MatePad-11.5S.json`），
切换构建目标设备时执行：

```bash
powershell -File tools/sign-use.ps1 -Device MatePad-11.5S
```

脚本会把对应型号的配置写入 DevEco 识别的 `.sign/sign-config.json5`；`.sign/` 与 `build-profile.json5` 的 `signingConfigs` 均不入库。

> `local.properties` 保存本机 SDK / 工具链绝对路径，`entry/build` 下的 `BuildProfile` 由 hvigor 在构建时生成，二者均不入库。

## 构建与分发

按 ABI 构建统一走一个入口，默认只产出真机/发布用的 arm64：

```bash
powershell -File tools/build-abi.ps1               # 默认 arm64-v8a
powershell -File tools/build-abi.ps1 -Abi x86_64   # 仅模拟器开发
```

- 产物归档到 `dist/reddy-<version>-<abi>.hap`，两份产物互不覆盖。
- 构建时脚本会临时收窄 `cangjieOptions.abiFilters` 并暂存另一架构的 `entry/libs`，结束后自动恢复；仓库默认配置只保留 `arm64-v8a`。
- `x86_64` 仅用于模拟器开发，不具备真机运行能力；发布与分发只取 `arm64-v8a`。
- CI 的 `cangjie-hap` 任务按 `arm64-v8a` / `x86_64` 矩阵分别产出并上传归档。

## 原生仓颉 UI（cjapp）

`cjapp` 是与 ArkTS `entry` 并行的**独立 HAP**：界面由仓颉 ArkUI 绑定直接渲染，
包内不含 ArkTS 页面、`.abc` 或 `ets/` 目录；连接、键值、终端、订阅与设置等能力
复用 `engine/` 与 `hostkit/`。它有自己的应用入口（`EntryAbility`）与签名配置，
构建、安装都不经过 `entry`：

```bash
powershell -File cjapp/tools/build.ps1 -Abi arm64        # 发布/真机
powershell -File cjapp/tools/build.ps1 -Abi x86_64       # 仅模拟器开发
powershell -File cjapp/tools/build.ps1 -Abi all          # 双架构，仅开发用
powershell -File cjapp/tools/build.ps1 -Abi x86_64 -Install -Device 127.0.0.1:5555
```

- 产物归档到 `cjapp/build/out/<abi>/entry-default-signed.hap`，脚本会打印 SHA-256。
- 发布与分发只取 `arm64`；`x86_64` 仅用于模拟器；`all` 只用于开发期双架构调试。
- 签名材料从 `cjapp/local.properties` 的 `signing.*` 注入，缺失时脚本直接报错并给出指引。
- 已安装后可跳过构建直接启动：`devecocli run --skip-build --device <serial>`。
- TLS 运行库随包提供：构建脚本从仓根 `entry/libs/<abi>` 同步 `libssl_openssl.z.so`/`libcrypto*.so` 到 `cjapp/entry/libs/<abi>`（该目录不入库）。自签证书连接时，「TLS 服务器名」请填证书 SAN 中的域名（如 `localhost`），填 IP 会触发 `bad certificate`。
- 自定义 CA：「选择文件」直接拉起系统文件选择器（纯仓颉经 `ohos.ark_interop` 调用 `file.picker` 的 `DocumentViewPicker`，再按返回 URI 用 `FileIo` 读取），选中后显示张数、DER 大小与 SHA-256 指纹；也可在「高级」里粘贴 PEM。格式无效会阻止连接。

## 仓颉后端

除 ArkUI 界面与纯展示逻辑外，连接相关的后端能力全部由仓颉引擎承担（ArkTS 侧不再保留
RESP 协议栈、TCP/TLS 传输与连接管理实现）：

- 连接与会话：Standalone / Sentinel / Cluster，状态机与状态变迁事件
- 终端命令（含 RESP 类型标注、错误码、SELECT 切库镜像）
- 键列表（SCAN + TYPE/TTL 整页跨界；集群按主节点逐个扫描后合并）
- 值读取与整值写回（元信息、格式化、列表/哈希等）
- 概览（INFO / DBSIZE / CLUSTER NODES）
- 订阅工作台（精确/模式订阅、发布、主线程回调推送、断线重订阅）

设置中不再提供「使用仓颉引擎」开关：所有连接固定走仓颉后端，不存在 ArkTS 回退实现。

TLS 连接使用系统信任链；连接表单开启 TLS 后可「选择文件」载入自定义 CA（也支持在「高级」里粘贴 PEM，单行会自动折行）。
诊断页的仓颉自检（PING/DBSIZE/SCAN/readValue/只读/超时/跨界类型/订阅推送）可在
「设置 › 诊断 › 自检命令」查看结果。

## 验证

仓颉引擎纯逻辑单测（在 Windows 宿主直接运行，无需设备）：

```bash
powershell -File tools/cj-test.ps1
```

仓颉源码格式化与 lint（cjlint 强制级缺陷为 0 才算通过）：

```bash
powershell -File tools/cj-lint.ps1
```

引擎集成测试（真实 Redis，需真机；模拟器镜像不含仓颉系统库，无法加载仓颉模块）：

```bash
powershell -File tools/cj-env.ps1
devecocli build
devecocli run --skip-build
# 设备无法直连主机时，用反向端口转发把主机 Redis 暴露给设备
hdc -t <serial> rport tcp:16379 tcp:6379
DEVICE=<serial> REDIS_HOST=127.0.0.1 REDIS_PORT=16379 REDIS_PASSWORD=<pwd> \
  node tools/verify-engine-integration.mjs
# SNI：本机起 mock-tls，脚本自动配 rport 并断言服务端回显的 SNI
DEVICE=<serial> REDIS_HOST=127.0.0.1 REDIS_PORT=16379 REDIS_PASSWORD=<pwd> \
  node tools/verify-engine-sni.mjs
# 集群：本机 3 主（7001-7003），脚本按同名端口做 rport，保持节点通告地址一致
powershell -File tools/redis-cluster.ps1 start
powershell -File tools/redis-cluster.ps1 seed
DEVICE=<serial> REDIS_PASSWORD=<pwd> node tools/verify-engine-cluster.mjs
powershell -File tools/redis-cluster.ps1 stop   # 用完可停
# 哨兵：1 主 6390 + 1 从 6391 + 3 哨兵 26379-26381；可选触发主从切换
powershell -File tools/redis-sentinel.ps1 start
powershell -File tools/redis-sentinel.ps1 seed
DEVICE=<serial> REDIS_PASSWORD=<pwd> node tools/verify-engine-sentinel.mjs
SENTINEL_FAILOVER=1 DEVICE=<serial> REDIS_PASSWORD=<pwd> node tools/verify-engine-sentinel.mjs
powershell -File tools/redis-sentinel.ps1 stop
```

脚本用 `aa start --ps cjProbe 1` 拉起应用跑会话自检（状态事件 / 超时 / SCAN 并发 / 切库 / 只读 / 订阅 /
UI 同款 `CangjieSession` 冒烟），取回报告断言结果。构建务必使用 `tools/cj-env.ps1` 指向的仓颉 SDK 1.2.0
（与 `entry/cjpm.toml` 对齐）；不要混用 `cjc 1.2.1`，也不要收集 SDK 里的 `libohos.*` mock 存根。

`tools/` 下的 Node 脚本覆盖可控 mock 服务端（`mock-redis.mjs` / `mock-tls.mjs`）、协议层断言（`verify-mock.mjs`）与设备走查（`ui.sh`：控件树 dump / 截图）；真机集成脚本见上。

## 第三方依赖

| 依赖 | 版本 | 许可证 | 用途 |
| --- | --- | --- | --- |
| `yaml` | 1.10.2 | ISC | 运行时将已解析的 JSON 序列化为 YAML；不解析用户输入的 YAML |
| `redis-sdk` | 3.0.0 | Apache-2.0（含运行时例外） | 仓颉 Redis 客户端，RESP2/RESP3、命令、订阅、哨兵与集群 |
| `hyperion` | 3.0.0 | Apache-2.0（含运行时例外） | `redis-sdk` 使用的仓颉 TCP 通信框架，含 TLS 客户端支持 |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0（含运行时例外） | 仓颉扩展库，提供 `stdx.net.tls`、`stdx.crypto.*` |
| `OpenSSL` | 3.x（ohos-rs 预编译） | Apache-2.0 | `stdx` TLS 的底层密码学实现 |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 单元测试框架，仅开发期使用 |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | 测试 mock 能力，仅开发期使用 |

`@kit.*` 与仓颉 SDK/运行时属于平台能力，不计入第三方依赖。仓颉引擎通过 `redis-sdk` 承担连接与会话、键列表、值读写、终端、概览与订阅等全部后端能力；ArkTS 侧仅保留 UI 与纯展示逻辑，不存在 ArkTS 回退实现。`redis-sdk`、`hyperion` 源码位于 `third_party/`，`stdx` 预编译件随仓库提供（可用 `tools/fetch-stdx.ps1` 更新）。关于页的「第三方依赖」栏目与本表保持一致。

## 许可

本项目以 [MIT License](LICENSE) 发布。第三方依赖分别按其各自许可证授权，详见上表。
