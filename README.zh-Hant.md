[English](README.en.md) | [简体中文](README.md) | **繁體中文** | [日本語](README.ja.md) | [한국어](README.ko.md)

# Reddy

Reddy 是一款基於 **HarmonyOS NEXT** 的 Redis 圖形化用戶端，面向手機、平板與 2in1 裝置。應用程式將 Redis 的連線管理、鍵瀏覽、值編輯、命令主控台與伺服器觀測整合至一套自適應介面；介面與商業邏輯均以倉頡（Cangjie）實作，UI 透過倉頡 ArkUI 綁定直接渲染，連線、鍵瀏覽、值讀寫、終端機、發布訂閱與伺服器概覽等能力基於 `redis-sdk`，TLS 由倉頡 `stdx` + OpenSSL 提供。

> 目前版本：`2.0.1`（release） · 授權：MIT License

## 功能特色

- **連線管理**：Standalone / Sentinel / Cluster 三種拓撲，RESP/RESP3 編解碼，TLS，認證與邏輯資料庫選擇，憑證安全儲存，連線失敗後的可預期重連與錯誤提示。
- **鍵瀏覽**：基於 `SCAN` 的游標式增量載入，依分隔符號做階層分組，鍵過濾、TTL / 型別等中繼資料顯示與鍵刪除。
- **值檢視**：string、hash、list、set、zset、stream、bitmap、HyperLogLog、geo 及 RedisJSON 的結構化呈現；底層型別與邏輯型別分離（例如 string 承載的點陣圖、zset 承載的 geo）；大鍵分批讀取與分頁。
- **內容探測**：全部在本機完成，多訊號推斷文字 / JSON / YAML / Hex 等候選檢視，附置信度排序、語法醒目與摺疊，檢視偏好依型別記憶；支援大值截斷與按需全量載入。
- **命令主控台**：執行任意 Redis 命令，支援歷史與補全、結構化結果呈現、危險命令確認與輸出容量控制；終端機輸出獨立回顯，不干擾其他功能。
- **訊息工作台**：頻道精確訂閱與 `*`/`?` 模式訂閱，PUBLISH 發布與送達回執、近期發布追溯；「訊息」分段未讀角標依已讀狀態累加／清零；訊息詳情浮層支援長內容截斷提示與多格式檢視。訂閱意圖依連線持久化，切換頁面或連線後自動恢復且各連線獨立。
- **Stream 工作台**：key 清單與條目時間軸；XADD 一次提交多對欄位／值（`XADD key f1 v1 f2 v2 ...`）；消費群組建立／刪除、以消費者身分讀新訊息、pending 清單、XACK 確認與 XCLAIM 認領，定時跟隨輪詢。
- **伺服器概覽**：INFO 分組、Keyspace 統計、趨勢取樣與叢集節點檢視。
- **設定與診斷**：唯讀模式、危險操作確認策略、顯示偏好、閾值與重新整理預設值、設定匯出／匯入、憑證清理；自我檢查壓力測試與應用程式日誌檢視。
- **多端適配**：手機／平板／2in1 三斷點版面，淺色／深色／跟隨系統主題，鍵盤與指標適配，智感握持（需授權）。
- **多語言介面**：設定頁可切換簡體中文、繁體中文、日文、韓文、英文，預設「跟隨系統」；系統語言不在支援範圍內時回退英文。介面文案與引擎錯誤／狀態提示隨語言即時切換，日誌正文與自我檢查技術明細保留生成時原文。
- **回饋與關於**：跳轉 GitHub Issues；關於頁顯示版本、建置資訊、授權與第三方依賴釐清。

## 技術棧

| 層面 | 技術 |
| --- | --- |
| 應用程式語言 | Cangjie（`.cj`，倉頡 ArkUI 綁定） |
| 倉頡核心 | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| 原生 UI | 倉頡 ArkUI 綁定直接渲染，單一 HAP |
| 目標 API | API 26（HarmonyOS NEXT），相容 SDK 6.1.1(24) |
| 裝置類型 | phone / tablet / 2in1 |
| 建置體系 | DevEco Studio + hvigor + ohpm + cjpm |
| 系統能力 | `@kit.*`（ArkUI、AbilityKit、NetworkKit、BasicServicesKit、MultimodalAwarenessKit 等） |
| 工具腳本 | Node.js ESM（`.mjs`）、Bash（`.sh`）、PowerShell（`.ps1`） |

## 目錄結構

```
reddy/
├── AppScope/                 應用層級設定與資源（app.json5、應用程式名稱）
├── entry/                    唯一應用程式模組（單一 HAP）
│   ├── src/main/cangjie/     倉頡 UI 與應用入口（Ability、頁面、面板、宿主層）
│   ├── logic/                純邏輯子模組（host_core / uicore 與其單測）
│   ├── src/main/resources/   字串、顏色、媒體與建置資訊
│   ├── cjpm.toml             模組依賴（engine 與 entry/logic）
│   └── oh-package.json5      模組層級依賴
├── engine/src/               倉頡純邏輯引擎（連線、格式化、資料、外殼與宿主埠）
│   └── i18n/                 由 JSON 生成的五語倉頡文案表與 tr/tf 核心
├── i18n/                     五語文案 JSON 來源、術語表與掃描基線
├── third_party/              redis-sdk / hyperion 原始碼與 stdx 預編譯件
├── tools/                    建置部署與驗證腳本（含 i18n-check.mjs 文案門禁）
├── docs/                     開發指南、走查記錄與參考資料
├── oh-package.json5          應用層級依賴（ohpm）
├── build-profile.json5       產品與模組建置設定
└── README*.md                多語言專案說明（點選上方連結切換語言）
```

## 安裝與建置

1. 安裝支援 **API 26** 的 DevEco Studio 與 HarmonyOS NEXT SDK，以及 DevEco Cangjie 外掛（`cjc 1.2.0-beta.rc3`）。
2. 在專案根目錄安裝依賴：

   ```bash
   ohpm install
   ```

   `third_party/stdx` 已隨倉庫提供裁剪後的官方預編譯件，`third_party/redis-sdk` 與 `third_party/hyperion` 為已適配 OHOS 的倉頡原始碼。

3. 以 DevEco Studio 開啟專案根目錄，選擇 `entry` 模組建置執行；或依 ABI 使用輔助腳本：

   ```bash
   powershell -File tools/build-abi.ps1                       # 預設 arm64-v8a（真機／發布）
   powershell -File tools/build-abi.ps1 -Abi x86_64           # 僅模擬器開發
   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # 缺系統 cjsdk 的模擬器
   ```

   產物歸檔至 `dist/reddy-<version>-<abi>.hap`，發布與分發只取 `arm64-v8a`。日常部署、截圖與裝置簽章切換見[開發指南](docs/development.md)。

### TLS 與憑證

TLS 連線使用系統信任鏈；連線表單開啟 TLS 後可「選擇檔案」載入自訂 CA，或在「進階」裡貼上 PEM，選取後會顯示張數、DER 大小與 SHA-256 指紋，格式無效會阻止連線。自簽憑證連線時，「TLS 伺服器名稱」請填憑證 SAN 中的網域名稱（如 `localhost`），填 IP 會觸發 `bad certificate`。診斷頁的倉頡自我檢查（PING / DBSIZE / SCAN / readValue / 唯讀 / 逾時 / 跨界型別 / 訂閱推送）可在「設定 › 診斷 › 自我檢查命令」查看結果。

## 驗證

倉頡引擎純邏輯單元測試與原始碼 lint（在 Windows 宿主直接執行，無需裝置）：

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check        # 五語目錄、生成表與硬編碼中文門禁
```

真機整合測試、叢集／哨兵環境搭建、國際化文案目錄與裝置走查命令見[開發指南](docs/development.md#驗證)。

## 第三方依賴

| 依賴 | 版本 | 授權 | 用途 |
| --- | --- | --- | --- |
| `redis-sdk` | 3.0.0 | Apache-2.0（含執行時期例外） | 倉頡 Redis 用戶端，RESP2/RESP3、命令、訂閱、哨兵與叢集 |
| `hyperion` | 3.0.0 | Apache-2.0（含執行時期例外） | `redis-sdk` 使用的倉頡 TCP 通訊框架，含 TLS 用戶端支援 |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0（含執行時期例外） | 倉頡擴充函式庫，提供 `stdx.net.tls`、`stdx.crypto.*` |
| `OpenSSL` | 3.x（ohos-rs 預編譯） | Apache-2.0 | `stdx` TLS 的底層密碼學實作 |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 單元測試框架，僅開發期使用 |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | 測試 mock 能力，僅開發期使用 |

`@kit.*` 與倉頡 SDK／執行時期屬於平台能力，不計入第三方依賴。`redis-sdk`、`hyperion` 原始碼位於 `third_party/`，`stdx` 預編譯件隨倉庫提供（可用 `tools/fetch-stdx.ps1` 更新）。

## 授權

本專案以 [MIT License](LICENSE) 發布。第三方依賴分別依其各自授權條款授權，詳見上表。
