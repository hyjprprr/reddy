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

### 根因（2026-12-22 定位）

不是编译器/daemon 问题，而是 **UI 源文件里的中文被错误转码破坏**。

- 昨天用 PowerShell 批量写回的 9 个 UI 文件（`entry_view.cj`、`conn_pane.cj`、`conn_sidebar.cj`、
  `console_pane.cj`、`key_pane.cj`、`nav_item.cj`、`nav_rail.cj`、`pubsub_pane.cj`、`settings_pane.cj`）
  被「UTF-8 读取 → GBK 解码 → 再按 UTF-8 写回」，中文串变成乱码且部分字节被 `?` 替换，字符串引号被吞。
- `cmd.cj`、`redis_conn.cj` 还带有 UTF-8 BOM。
- `cjpm` 在依赖扫描阶段读这些非法字面量时长期无输出（最终才在 15 分钟处报 `cjpm build failed`），
  而 `cjc --scan-dependency` / 直接 `cjc --package ui` 会立刻报
  `unterminated single-line string` / `unsecure character`，可作为快速自检信号。

### 修复

1. 对 9 个文件做逆向还原（GBK 字节 → UTF-8），再逐处补齐丢失的汉字/标点。
2. 去掉 `cmd.cj`、`redis_conn.cj` 的 BOM，并把所有改过的 `.cj` 统一为 UTF-8 无 BOM + LF。
3. 复查整个 `cjapp/entry/src/main/cangjie` 不再含 `U+FFFD`，构建恢复到 ~10 秒级。

**结论**：以后改 `.cj` 必须用 UTF-8 读写（`[IO.File]::ReadAllText/WriteAllText` + `UTF8Encoding($false)`），
不要用 `Get-Content/Set-Content` 默认编码批量写文件。卡住时先跑：

```
cjc -p <包目录> --scan-dependency --cfg 'APILevel_level=24,product=default,target=default'
```

## 2026-12-22：模拟器（x86_64）安装/启动

- `cjapp/entry/build-profile.json5` 的 `abiFilters` 之前只有 `arm64-v8a`，模拟器安装报
  `install parse native so failed` / 运行时报 `libohos_app_cangjie_entry.so: No such file or directory`。
- 开发期已补 `x86_64`（发布单架构校验仍按任务 8.1/8.2 单独处理）。
- 安装干净包请用 `devecocli run --skip-build --device 127.0.0.1:5555 --uninstall`，避免旧版本残留导致
  `install version downgrade` 或加载旧 `.so`。

## 2026-12-22：single-arch 打包脚本（8.1/8.2）

- `tools/build.ps1` 新增 `-Abi arm64|x86_64|all`：按参数临时改写 `entry/build-profile.json5` 的
  `cangjieOptions.abiFilters`，`finally` 里还原；产物归档到 `build/out/<abi>/` 并打印 SHA-256。
- 签名材料只从 `local.properties` 读取，缺 `signing.*` 时直接报错并给指引，不产出无签名包。
- 手工验证安装：`hdc file send build/out/x86_64/entry-default-signed.hap /data/local/tmp/x.hap`
  后 `hdc shell bm install -p /data/local/tmp/x.hap`；**先 `bm uninstall -n com.nyaquqi.reddy`**，
  否则覆盖安装会卡在启动页（进程起不来、无 faultlog），卸载后重装即正常。
- 脚本必须存为 UTF-8 **带 BOM**：PowerShell 5.1 读无 BOM 的中文注释会解析报 `Unexpected token`。

## 2026-12-23：再次踩到编码导致的 cjpm 卡死

- 用 `(Get-Content -Raw).Replace(...) | Set-Content -Encoding UTF8` 改 `ui/nav_glyph.cj` 后，构建再次长时间无输出。
- 判别方法：`cjpm.exe` 在跑但 `cjc.exe` 的 CPU 只有 0.0~0.1 秒（正常编译时 15 秒以上），即卡在依赖扫描。
- 原因是 PowerShell 5.1 的 `Get-Content` 按 ANSI 解码 UTF-8 中文，`Set-Content` 再写回，造成乱码/坏字节。
- 修复：用编辑工具或 `[IO.File]::ReadAllText/WriteAllText + UTF8Encoding($false)` 重写该文件；
  同时检查全仓 `.cj` 无 `U+FFFD`、无 BOM。修复后单架构构建约 35～70 秒。