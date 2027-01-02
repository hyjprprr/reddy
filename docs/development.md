# Reddy 开发指南

面向贡献者与本地调试：SDK 约束、签名配置、构建脚本行为与真机集成验证。使用者入口见 [README.md](../README.md)。

## SDK 与工具链

- 安装支持 **API 26** 的 DevEco Studio 并配置 HarmonyOS NEXT SDK；安装 DevEco Cangjie 插件（`cjc 1.2.0-beta.rc3`）。
- 构建前执行 `powershell -File tools/cj-env.ps1` 指向仓颉 SDK 1.2.0（与 `entry/cjpm.toml` 对齐）；**不要混用 `cjc 1.2.1`**，也不要收集 SDK 里的 `libohos.*` mock 存根。
- `third_party/stdx` 已随仓库提供裁剪后的官方预编译件；`third_party/redis-sdk` 与 `third_party/hyperion` 为已适配 OHOS 的仓颉源码。如需重新拉取完整 `stdx` 发行版，执行 `powershell -File tools/fetch-stdx.ps1`。
- `local.properties` 保存本机 SDK / 工具链绝对路径，`entry/build` 下的 `BuildProfile` 由 hvigor 在构建时生成，二者均不入库。

## 本机调试设备签名

多台调试设备的签名材料按型号存放在 `.sign/<型号>.json`（例如 `Mate-80-Pro-Max.json`、`MatePad-11.5S.json`）；`.sign/` 与 `build-profile.json5` 的 `signingConfigs` 均不入库。

切换构建目标设备：

```bash
powershell -File tools/sign-use.ps1 -Device MatePad-11.5S
```

脚本会把对应型号的配置写入 DevEco 识别的 `.sign/sign-config.json5`。

## 日常开发与部署

```bash
ohpm install
bash tools/dev-run.sh build     # 仅构建 HAP
bash tools/dev-run.sh deploy    # 构建 + 安装 + 重启，默认设备 127.0.0.1:5555
bash tools/dev-run.sh shot      # 部署后截图
devecocli run --skip-build      # 已安装后直接启动
```

可通过 `DEVECO_HOME`、`DEVICE` 环境变量覆盖本机 DevEco 路径与目标设备。

需要可控的服务端行为时，可启动内置 mock（支持半包、MOVED/ASK 重定向、超时、断连等故障注入，便于验证协议层）：

```bash
node tools/mock-redis.mjs --port 6380
```

## ABI 构建脚本行为

```bash
powershell -File tools/build-abi.ps1                         # 默认 arm64-v8a
powershell -File tools/build-abi.ps1 -Abi x86_64             # 仅模拟器开发
powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # 缺系统 cjsdk 的模拟器
```

- 产物归档到 `dist/reddy-<version>-<abi>.hap`，两份产物互不覆盖；带 `-EmulatorRuntime` 时归档为 `dist/reddy-<version>-x86_64-emulator.hap`。发布与分发只取 `arm64-v8a`。
- `x86_64` 仅用于模拟器开发；`-EmulatorRuntime` 仅用于镜像缺少 `/system/lib64/platformsdk/cjsdk` 的模拟器（如 MateBook Pro 2in1）。
- 构建时脚本会临时收窄 `cangjieOptions.abiFilters` 并暂存另一架构的 `entry/libs`，结束后自动恢复；仓库默认配置只保留 `arm64-v8a`。
- `-EmulatorRuntime` 从本机 phone 模拟器镜像（默认自动查找 `phone_all_x86/system.img`，也可用 `-PhoneSystemImage` 或环境变量 `REDDY_PHONE_SYSTEM_IMAGE` 指定）抽取 cjsdk 兼容库与 `libutf16string.z.so`，缓存到 `.cache/emulator-cjsdk/x86_64`，构建时暂放到 `entry/libs/x86_64/runtime`，结束后删除；设备系统已有 cjsdk 时仍优先使用系统运行时。
- TLS 运行库随包提供：`entry/libs/<abi>`（不入库）由构建流程同步 `libssl_openssl.z.so` / `libcrypto*.so`。
- CI 的 `cangjie-hap` 任务按 `arm64-v8a` / `x86_64` 矩阵分别产出并上传归档。

## 自定义 CA 的实现路径

「选择文件」经 `ohos.ark_interop` 调用系统 `file.picker` 的 `DocumentViewPicker`，再按返回 URI 用 `FileIo` 读取；选中后显示张数、DER 大小与 SHA-256 指纹，格式无效会阻止连接。「高级」中也支持粘贴 PEM（单行自动折行）。

## 国际化与文案目录

界面与引擎错误/状态提示支持 **简体中文 / 繁体中文 / 日文 / 韩文 / 英文** 五种语言，默认「跟随系统」，系统语言不在支持范围内时回退英文。语言设置键为 `display.language`（允许值 `system`、`zh-Hans`、`zh-Hant`、`ja`、`ko`、`en`）：

- 仅应用级生效：设置模型对 `KEY_LANGUAGE` 特判，读写都只走 `doc.app`，连接层/会话层的同名覆盖无效；不纳入 `appearanceKeys()`，因此「恢复外观默认」不会重置语言。
- 宿主入口 `entry/src/main/cangjie/main_ability.cj` 在 `onCreate` / `onForeground` 读取 `resourceManager.getConfiguration().locale`，失败兜底 `System.getAppPreferredLanguage()`，再失败回退英文；结果写入 `AppStorage["systemLocale"]`。仓颉绑定无 `onConfigurationUpdate`，系统语言改变后回到前台即跟随刷新。
- 切换语言时 `EntryView` 递增 `langVersion` 参与整树重建，清空瞬时提示，按 `stateKind/stateArg` 重渲染持久连接状态；历史日志正文与自检技术明细保留生成时原文，日志分类标签随语言刷新。

文案源与生成物：

| 路径 | 作用 |
| --- | --- |
| `i18n/{zh-Hans,zh-Hant,ja,ko,en}.json` | 五语文案唯一真源，按 key 对齐，占位符 `{0}`/`{1}` 一致 |
| `engine/src/i18n/catalog_*.cj` | 由 `tools/i18n-check.mjs` 生成的纯仓颉文案表，引擎与 UI 共用 `tr()` / `tf()` |
| `i18n/GLOSSARY.md` | 术语表、键命名约定与保留英文的 Redis 术语清单（繁体以台湾用语为基准） |
| `i18n/baseline.json` | 仅允许日志/解析器技术明细的存量基线；`entry/src/main/cangjie/**` 基线恒为 0 |
| `entry/src/main/resources/{zh_CN,zh_TW,ja_JP,ko_KR,en_US}/element/string.json` | `module_desc`、`gesture_reason` 等系统权限与模块描述五语资源；应用名仍为 `Reddy` |

校验与门禁：

```bash
node tools/i18n-check.mjs                  # 生成五语仓颉文案表
node tools/i18n-check.mjs --check          # 校验缺键/重复键/占位符/生成物漂移/硬编码中文
node tools/i18n-check.mjs --update-baseline # 仅收紧基线，不放宽既有条目
```

- 确需保留原文的 Hilog 日志、协议诊断或解析器明细，在对应行尾标 `// i18n-ignore: log` 或 `// i18n-ignore: tech`（仅此两类原因，不做整文件放行）；界面层禁止新增基线。
- 翻译审校流程：修改 `i18n/*.json` → 运行生成脚本 → 对照 `GLOSSARY.md` 核对术语与占位符 → 运行 `--check` → 在五语下真机走查长文案、按钮与弹窗。

## 验证

纯逻辑单测、lint 与文案门禁（Windows 宿主直接运行，无需设备）：

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check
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

脚本用 `aa start --ps cjProbe 1` 拉起应用跑会话自检（状态事件 / 超时 / SCAN 并发 / 切库 / 只读 / 订阅 / UI 同款 `CangjieSession` 冒烟），取回报告断言结果。

`tools/` 下的 Node 脚本覆盖可控 mock 服务端（`mock-redis.mjs` / `mock-tls.mjs`）、协议层断言（`verify-mock.mjs`）与设备走查（`ui.sh`：控件树 dump / 截图）；真机集成脚本见上。

## 其他文档

- [构建问题记录](build-issues.md)
- [UI 走查日志](ui-verification-log.md)
- [UI 对齐说明](ui-parity.md)
- [ArkTS / 仓颉映射](arkts-cangjie-map.md)
