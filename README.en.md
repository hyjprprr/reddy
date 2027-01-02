**English** | [简体中文](README.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md)

# Reddy

Reddy is a graphical **HarmonyOS NEXT** Redis client for phones, tablets, and 2in1 devices. It brings connection management, key browsing, value editing, a command console, and server observability into one adaptive interface. The UI and business logic are written in Cangjie, rendered directly through Cangjie ArkUI bindings, backed by `redis-sdk` for Redis operations and Cangjie `stdx` + OpenSSL for TLS.

> Current version: `2.0.1` (release) · License: MIT License

## Features

- **Connection management**: Standalone / Sentinel / Cluster topologies, RESP/RESP3 encoding, TLS, authentication and logical DB selection, secure credential storage, predictable reconnect and error reporting.
- **Key browsing**: Cursor-based incremental `SCAN`, hierarchical grouping by separators, key filtering, TTL / type metadata, and key deletion.
- **Value views**: Structured views for string, hash, list, set, zset, stream, bitmap, HyperLogLog, geo, and RedisJSON; separation of underlying and logical types (e.g. bitmaps stored as strings, geo stored as zsets); chunked reads and pagination for large keys.
- **Content detection**: Fully local, multi-signal inference of text / JSON / YAML / Hex candidate views with confidence ranking, syntax highlighting, folding, and per-type view preferences; large-value truncation and on-demand full loading.
- **Command console**: Run arbitrary Redis commands with history and completion, structured result rendering, dangerous-command confirmation, and output cap control; console output stays isolated from other views.
- **Pub/Sub workbench**: Exact channel and `*`/`?` pattern subscriptions, PUBLISH with delivery receipts and recent publish history, unread badges per message segment, and detail overlays with truncation hints and multi-format views. Subscription intents persist per connection and restore automatically across page or connection switches.
- **Stream workbench**: Key list and entry timeline; `XADD` with multiple field/value pairs in one call (`XADD key f1 v1 f2 v2 ...`); consumer group creation/deletion, reading new messages as a consumer, pending entries, XACK, XCLAIM, and timed auto-follow polling.
- **Server overview**: INFO sections, Keyspace statistics, trend sampling, and cluster node views.
- **Settings & diagnostics**: Read-only mode, dangerous-operation confirmation policy, display preferences, threshold and refresh defaults, configuration import/export, credential clearing, self-checks, stress tests, and application logs.
- **Adaptive layout**: Three breakpoints for phone / tablet / 2in1, light / dark / system themes, keyboard and pointer support, and Smart Grip (requires permission).
- **Multilingual UI**: Choose Simplified Chinese, Traditional Chinese, Japanese, Korean, or English in Settings; defaults to "Follow system" and falls back to English for unsupported system languages. UI text and engine error/status messages switch immediately, while log bodies and diagnostic technical details stay in their original language.
- **Feedback & About**: Link to GitHub Issues; About shows version, build info, permissions, and third-party dependency clarifications.

## Tech Stack

| Layer | Technology |
| --- | --- |
| Application language | Cangjie (`.cj`, Cangjie ArkUI bindings) |
| Cangjie core | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| Native UI | Rendered directly via Cangjie ArkUI bindings, single HAP |
| Target API | API 26 (HarmonyOS NEXT), compatible with SDK 6.1.1(24) |
| Device types | phone / tablet / 2in1 |
| Build system | DevEco Studio + hvigor + ohpm + cjpm |
| System capabilities | `@kit.*` (ArkUI, AbilityKit, NetworkKit, BasicServicesKit, MultimodalAwarenessKit, etc.) |
| Tooling scripts | Node.js ESM (`.mjs`), Bash (`.sh`), PowerShell (`.ps1`) |

## Project Layout

```
reddy/
├── AppScope/                 App-level config and resources (app.json5, app name)
├── entry/                    The only app module (single HAP)
│   ├── src/main/cangjie/     Cangjie UI and entry point (Ability, pages, panels, host layer)
│   ├── logic/                Pure logic submodules (host_core / uicore and their tests)
│   ├── src/main/resources/   Strings, colors, media, and build info
│   ├── cjpm.toml             Module dependencies (engine and entry/logic)
│   └── oh-package.json5      Module-level dependencies
├── engine/src/               Pure Cangjie logic engine (connection, format, data, shell, host ports)
│   └── i18n/                 Generated five-language Cangjie catalogs and tr/tf core
├── i18n/                     Five-language JSON catalog sources, glossary, and scan baseline
├── third_party/              redis-sdk / hyperion sources and stdx prebuilt binaries
├── tools/                    Build, deploy, and verification scripts (incl. i18n-check.mjs)
├── docs/                     Development guide, verification logs, and references
├── oh-package.json5          App-level dependencies (ohpm)
├── build-profile.json5       Product and module build configuration
└── README*.md                Multilingual project docs (use the links above to switch)
```

## Install & Build

1. Install DevEco Studio and HarmonyOS NEXT SDK supporting **API 26**, plus the DevEco Cangjie plugin (`cjc 1.2.0-beta.rc3`).
2. Install dependencies at the project root:

   ```bash
   ohpm install
   ```

   `third_party/stdx` ships trimmed official prebuilt binaries; `third_party/redis-sdk` and `third_party/hyperion` are OHOS-adapted Cangjie sources.

3. Open the project root in DevEco Studio and build/run the `entry` module, or use the ABI helper script:

   ```bash
   powershell -File tools/build-abi.ps1                       # arm64-v8a by default (device/release)
   powershell -File tools/build-abi.ps1 -Abi x86_64           # emulator development only
   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # emulator without system cjsdk
   ```

   Artifacts are archived to `dist/reddy-<version>-<abi>.hap`; use only `arm64-v8a` for distribution. See the [Development Guide](docs/development.md) for daily deployment, screenshots, and device signing.

### TLS & Certificates

TLS uses the system trust store. With TLS enabled in the connection form, you can load a custom CA via "Select file" or paste PEM under "Advanced"; the app shows certificate count, DER size, and SHA-256 fingerprint, and blocks invalid formats. For self-signed certificates, set "TLS server name" to a domain in the certificate SAN (e.g. `localhost`); an IP triggers `bad certificate`. Cangjie self-check results (PING / DBSIZE / SCAN / readValue / read-only / timeout / cross-type / pub-sub) are available under **Settings › Diagnostics › Probe commands**.

## Verification

Pure Cangjie engine unit tests and source lint (run directly on a Windows host, no device needed):

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check        # five-language catalogs, generated tables, hardcoded CJK gate
```

Device integration tests, cluster / sentinel setup, catalog authoring, and device walkthroughs are documented in the [Development Guide](docs/development.md#验证).

## Third-Party Dependencies

| Dependency | Version | License | Purpose |
| --- | --- | --- | --- |
| `redis-sdk` | 3.0.0 | Apache-2.0 (with runtime exception) | Cangjie Redis client: RESP2/RESP3, commands, Pub/Sub, Sentinel, Cluster |
| `hyperion` | 3.0.0 | Apache-2.0 (with runtime exception) | Cangjie TCP framework used by `redis-sdk`, including TLS client support |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0 (with runtime exception) | Cangjie extensions providing `stdx.net.tls`, `stdx.crypto.*` |
| `OpenSSL` | 3.x (ohos-rs prebuilt) | Apache-2.0 | Cryptographic backend for `stdx` TLS |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | Unit test framework, development only |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | Test mocking, development only |

`@kit.*` and the Cangjie SDK/runtime are platform capabilities and not counted as third-party dependencies. `redis-sdk` and `hyperion` sources live in `third_party/`; `stdx` prebuilt binaries ship with the repo (refresh with `tools/fetch-stdx.ps1`).

## License

Released under the [MIT License](LICENSE). Third-party dependencies retain their respective licenses as listed above.
