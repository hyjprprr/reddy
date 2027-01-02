[English](README.en.md) | [简体中文](README.md) | [繁體中文](README.zh-Hant.md) | **日本語** | [한국어](README.ko.md)

# Reddy

Reddy は **HarmonyOS NEXT** 向けの Redis グラフィカルクライアントで、スマートフォン、タブレット、2in1 デバイスに対応しています。接続管理、キー参照、値編集、コマンドコンソール、サーバー監視を 1 つの適応型 UI に統合しています。UI とビジネスロジックはすべて Cangjie（倉頡）で実装され、Cangjie ArkUI バインディングで直接描画されます。Redis 操作は `redis-sdk`、TLS は Cangjie `stdx` + OpenSSL を使用します。

> 現在のバージョン：`2.0.1`（release） · ライセンス：MIT License

## 主な機能

- **接続管理**：Standalone / Sentinel / Cluster の 3 トポロジ、RESP/RESP3 エンコード、TLS、認証と論理 DB 選択、認証情報の安全な保存、接続失敗時の予測可能な再接続とエラー表示。
- **キー参照**：`SCAN` カーソルによる増分読み込み、区切り文字による階層グループ化、キーフィルタ、TTL / 型などのメタデータ表示、キー削除。
- **値ビュー**：string、hash、list、set、zset、stream、bitmap、HyperLogLog、geo、RedisJSON の構造化表示。物理型と論理型を分離（string 上のビットマップ、zset 上の geo など）し、大きなキーは分割読み込みとページングに対応。
- **コンテンツ検出**：すべてローカルで実行し、複数のシグナルからテキスト / JSON / YAML / Hex などの候補ビューを推定。信頼度順、構文強調、折りたたみ、型ごとのビュー設定を記憶。大きな値の切り詰めとオンデマンド全量読み込みに対応。
- **コマンドコンソール**：任意の Redis コマンド実行、履歴と補完、構造化された結果表示、危険コマンドの確認、出力容量制御。コンソール出力は他の画面と分離されています。
- **Pub/Sub ワークベンチ**：チャンネル正確購読と `*`/`?` パターン購読、PUBLISH 配信と配信確認、最近の publish 履歴、「メッセージ」タブの未読バッジ、詳細オーバーレイでの長文切り詰めと複数形式ビュー。購読意図は接続ごとに永続化され、画面や接続を切り替えても自動復元されます。
- **Stream ワークベンチ**：キー一覧とエントリのタイムライン。1 回の `XADD` で複数のフィールド／値を送信（`XADD key f1 v1 f2 v2 ...`）。コンシューマーグループの作成／削除、コンシューマーとしての新着読み取り、pending 一覧、XACK、XCLAIM、定期フォローポーリング。
- **サーバー概要**：INFO グループ、Keyspace 統計、トレンドサンプリング、クラスタノード表示。
- **設定と診断**：読み取り専用モード、危険操作の確認方針、表示設定、しきい値と更新間隔の既定値、設定のエクスポート／インポート、認証情報の消去、セルフチェック、ストレステスト、アプリケーションログ。
- **マルチデバイス対応**：スマートフォン／タブレット／2in1 の 3 ブレークポイント、ライト／ダーク／システム準拠テーマ、キーボードとポインタ対応、スマートグリップ（権限が必要）。
- **多言語 UI**：設定画面で簡体字中国語、繁体字中国語、日本語、韓国語、英語を選択可能。既定は「システムに従う」で、未対応のシステム言語は英語にフォールバックします。UI 文言とエンジンのエラー／状態メッセージは即時切り替わり、ログ本文と診断の技術詳細は生成時の原文を保持します。
- **フィードバックと情報**：GitHub Issues へのリンク。情報画面にはバージョン、ビルド情報、権限、サードパーティ依存の説明を表示。

## 技術スタック

| 層 | 技術 |
| --- | --- |
| アプリケーション言語 | Cangjie（`.cj`、Cangjie ArkUI バインディング） |
| Cangjie コア | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| ネイティブ UI | Cangjie ArkUI バインディングで直接描画、単一 HAP |
| 対象 API | API 26（HarmonyOS NEXT）、SDK 6.1.1(24) 互換 |
| デバイス種別 | phone / tablet / 2in1 |
| ビルド体系 | DevEco Studio + hvigor + ohpm + cjpm |
| システム機能 | `@kit.*`（ArkUI、AbilityKit、NetworkKit、BasicServicesKit、MultimodalAwarenessKit など） |
| ツールスクリプト | Node.js ESM（`.mjs`）、Bash（`.sh`）、PowerShell（`.ps1`） |

## ディレクトリ構成

```
reddy/
├── AppScope/                 アプリ全体の設定とリソース（app.json5、アプリ名）
├── entry/                    唯一のアプリモジュール（単一 HAP）
│   ├── src/main/cangjie/     Cangjie UI とエントリ（Ability、ページ、パネル、ホスト層）
│   ├── logic/                純ロジックサブモジュール（host_core / uicore とテスト）
│   ├── src/main/resources/   文字列、色、メディア、ビルド情報
│   ├── cjpm.toml             モジュール依存（engine と entry/logic）
│   └── oh-package.json5      モジュール依存
├── engine/src/               純 Cangjie ロジックエンジン（接続、整形、データ、シェル、ホストポート）
│   └── i18n/                 JSON から生成した 5 言語カタログと tr/tf コア
├── i18n/                     5 言語 JSON ソース、用語集、スキャンベースライン
├── third_party/              redis-sdk / hyperion ソースと stdx 事前ビルド
├── tools/                    ビルド・デプロイ・検証スクリプト（i18n-check.mjs を含む）
├── docs/                     開発ガイド、検証ログ、参考資料
├── oh-package.json5          アプリ依存（ohpm）
├── build-profile.json5       プロダクト／モジュールのビルド設定
└── README*.md                多言語プロジェクト説明（上部リンクで言語切替）
```

## インストールとビルド

1. **API 26** に対応した DevEco Studio と HarmonyOS NEXT SDK、および DevEco Cangjie プラグイン（`cjc 1.2.0-beta.rc3`）をインストールします。
2. プロジェクトルートで依存関係をインストールします：

   ```bash
   ohpm install
   ```

   `third_party/stdx` には軽量化された公式事前ビルドが同梱され、`third_party/redis-sdk` と `third_party/hyperion` は OHOS 向けに適応した Cangjie ソースです。

3. DevEco Studio でプロジェクトルートを開いて `entry` モジュールをビルド／実行するか、ABI 補助スクリプトを使用します：

   ```bash
   powershell -File tools/build-abi.ps1                       # 既定 arm64-v8a（実機／リリース）
   powershell -File tools/build-abi.ps1 -Abi x86_64           # エミュレータ開発のみ
   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # システム cjsdk がないエミュレータ
   ```

   成果物は `dist/reddy-<version>-<abi>.hap` に保存されます。配布には `arm64-v8a` のみを使用してください。日々のデプロイ、スクリーンショット、端末署名の切り替えは[開発ガイド](docs/development.md)を参照してください。

### TLS と証明書

TLS 接続はシステムの信頼チェーンを使用します。接続フォームで TLS を有効にすると、「ファイルを選択」でカスタム CA を読み込むか、「詳細」で PEM を貼り付けられます。選択後は証明書枚数、DER サイズ、SHA-256 フィンガープリントを表示し、形式が無効な場合は接続をブロックします。自己署名証明書では「TLS サーバー名」に証明書 SAN のドメイン（例：`localhost`）を入力してください。IP を指定すると `bad certificate` になります。診断ページの Cangjie セルフチェック（PING / DBSIZE / SCAN / readValue / 読み取り専用 / タイムアウト / 型横断 / Pub/Sub）は「設定 › 診断 › セルフチェックコマンド」で確認できます。

## 検証

Cangjie エンジンの純ロジック単体テストとソース lint（Windows ホストで直接実行可能、端末不要）：

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check        # 5 言語カタログ、生成テーブル、ハードコード中文ゲート
```

実機統合テスト、クラスタ／Sentinel 環境構築、国際化カタログの作成、端末ウォークスルーは[開発ガイド](docs/development.md#验证)を参照してください。

## サードパーティ依存

| 依存 | バージョン | ライセンス | 用途 |
| --- | --- | --- | --- |
| `redis-sdk` | 3.0.0 | Apache-2.0（ランタイム例外付き） | Cangjie Redis クライアント：RESP2/RESP3、コマンド、Pub/Sub、Sentinel、Cluster |
| `hyperion` | 3.0.0 | Apache-2.0（ランタイム例外付き） | `redis-sdk` が利用する Cangjie TCP 通信フレームワーク、TLS クライアント対応 |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0（ランタイム例外付き） | `stdx.net.tls`、`stdx.crypto.*` を提供する Cangjie 拡張 |
| `OpenSSL` | 3.x（ohos-rs 事前ビルド） | Apache-2.0 | `stdx` TLS の暗号化バックエンド |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 単体テストフレームワーク、開発時のみ |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | テストモック、開発時のみ |

`@kit.*` と Cangjie SDK／ランタイムはプラットフォーム機能のためサードパーティ依存には含みません。`redis-sdk`、`hyperion` のソースは `third_party/` にあり、`stdx` 事前ビルドはリポジトリに同梱されています（`tools/fetch-stdx.ps1` で更新可能）。

## ライセンス

[MIT License](LICENSE) で公開しています。サードパーティ依存はそれぞれ上表のライセンスに従います。
