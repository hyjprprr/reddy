# 构建问题记录

## 2026-12-21：`devecocli build` 在 CompileCangjie 阶段卡住

### 现象

- `cjapp/tools/build.ps1` / `devecocli build` 连续多次在 **无任何任务输出** 的情况下卡住 8～10 分钟以上，只能手动中止。
- 之前的同类构建耗时约 25～37 秒。
- `devecocli build clean` 正常（0.2 秒），说明 hvigor 本身可启动。
- 强制结束 4 个残留 hvigor daemon（`daemon-process-boot-script.js`）后重试仍然卡住。

### 日志证据

`cjapp/.hvigor/outputs/build-logs/build.log`：

```
[2026-12-21T22:18:10.774] cjpm build after: 8 min 5 s 85 ms
[2026-12-21T22:18:10.775] ERROR: command = ...\cjpm.exe build --target=aarch64-linux-ohos -j14 --target-dir=... --debug
[2026-12-21T22:18:10.776] Failed :entry:default@CompileCangjie...
```

`~/.hvigor/daemon/log/6.26.22/daemon-18860.log`：

```
daemonStatus=busy  （持续约 8 分钟，无任务进展）
Build end. socketId=..., exitCode=-1, duration=8 min 7 s 768 ms
```

即：卡在 `cjpm` 的依赖扫描/编译阶段，且 cjpm 没有输出任何编译错误。

### 触发前后的改动

为验证 7.4 主题切换，做了两类改动：

1. `ui/theme.cj`：`UI_TOKENS` 由 `let` 改为 `var`，新增 `applyThemeMode()`。
2. 给 `KeyPane/NavRail/NavItem/ConnPane/ConnSidebar/ConsolePane/PubSubPane/SettingsPane` 增加 `themeVersion` 属性，并从 `EntryView` 传入。

其中第 2 类文件是用 PowerShell 批量替换写回的，**误引入了 UTF-8 BOM 与 CRLF 换行**；之后已用 UTF-8 无 BOM + LF 重新写回（BOM/CRLF 已消除），但尚未重新验证构建。

### 当前怀疑

- 首要怀疑：BOM/CRLF 导致 `cjc --scan-dependency` 或 cjpm 依赖扫描异常耗时（尚无直接证据，BOM 已移除待复测）。
- 次选：`var UI_TOKENS` 这种模块级可变类实例触发编译器问题。
- 环境侧：DevEco Studio 自带构建/索引进程与 daemon 争用；已清理过 daemon，问题仍在。

### 明日处理顺序

1. 直接重跑 `powershell -File cjapp/tools/build.ps1`（BOM/CRLF 已清理）。
2. 若仍卡住，先回退 `ui/theme.cj` 到 `let UI_TOKENS`（保留其余功能），确认是否能恢复 30 秒级构建。
3. 若回退后正常，再逐个加回 `themeVersion` 属性，定位是编译器问题还是批量写文件问题。
4. 定位前不要把 7.4 标记为完成；当前主题改动属于**未验证状态**。
