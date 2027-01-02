# 五语翻译术语表（GLOSSARY）

本表是 `i18n/*.json` 与审校的共同约定。新增或修改文案前先查本表；未覆盖的新术语先补表再写文案。

## 通用规则

- **源语言**：`zh-Hans` 为准；五语键集合、占位符（`{0}`、`{1}`）必须完全一致。
- **占位符**：只使用 `{0}`、`{1}` 这类数字占位符，不调换语义顺序；译文语序需要调整时通过改写句子解决，不在模板里移动占位符含义。
- **标点**：简体与繁体使用全角中文标点（，。；：·），日文使用日文全角标点（、。「」），韩文使用韩文习惯标点，英文使用 ASCII 标点；列表分隔符与省略号保持各语言习惯。
- **不翻译的内容**：`Reddy`、Redis 命令与参数（`SCAN`、`GET`、`XADD`、`STREAM`、`PUBLISH` 等）、协议错误原文（如 `NOAUTH`、`WRONGPASS`、`MOVED`）、键名、值、类型名（`string`/`hash`/`list`/`set`/`zset`/`stream`）、文件路径、URL、GitHub Issue 原文、日志正文与自检技术明细。
- **状态与错误句式**：错误优先「现象 + 原因/下一步」；英文避免整句全大写；日文用「です・ます」体；韩文用「-합니다/-세요」体；繁体采用台湾用语为基准的通用繁体（兼顾港澳可读性）。
- **占位与按钮**：按钮文案简短（英文尽量 1–2 个词）；说明文字可完整成句；不要在译文里硬编码换行。
- **语言名称**：语言选项固定使用母语自称，不随界面语言翻译：`简体中文`、`繁體中文`、`日本語`、`한국어`、`English`。

## 核心术语对照

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 语言 | 语言 | 語言 | 言語 | 언어 | Language |
| 跟随系统 | 跟随系统 | 跟隨系統 | システムに従う | 시스템 설정 따르기 | Follow system |
| 连接 | 连接 | 連線 | 接続 | 연결 | Connection |
| 断开 | 断开 | 中斷連線 | 切断 | 연결 해제 | Disconnect |
| 服务器 | 服务器 | 伺服器 | サーバー | 서버 | Server |
| 键 | 键 | 鍵 | キー | 키 | Key |
| 值 | 值 | 值 | 値 | 값 | Value |
| 终端 | 终端 | 終端機 | ターミナル | 터미널 | Terminal |
| 订阅 | 订阅 | 訂閱 | 購読 | 구독 | Subscribe |
| 发布 | 发布 | 發布 | パブリッシュ | 게시 | Publish |
| 设置 | 设置 | 設定 | 設定 | 설정 | Settings |
| 外观 | 外观 | 外觀 | 外観 | 모양 | Appearance |
| 显示偏好 | 显示偏好 | 顯示偏好 | 表示設定 | 표시 설정 | Display preferences |
| 日志 | 日志 | 日誌 | ログ | 로그 | Logs |
| 反馈 | 反馈 | 意見反應 | フィードバック | 피드백 | Feedback |
| 关于 | 关于 | 關於 | 情報 | 정보 | About |
| 数据库 | 数据库 | 資料庫 | データベース | 데이터베이스 | Database |
| 主机 | 主机 | 主機 | ホスト | 호스트 | Host |
| 端口 | 端口 | 連接埠 | ポート | 포트 | Port |
| 用户名 | 用户名 | 使用者名稱 | ユーザー名 | 사용자 이름 | Username |
| 密码 | 密码 | 密碼 | パスワード | 비밀번호 | Password |
| 只读 | 只读 | 唯讀 | 読み取り専用 | 읽기 전용 | Read-only |
| 刷新 | 刷新 | 重新整理 | 更新 | 새로 고침 | Refresh |
| 搜索 | 搜索 | 搜尋 | 検索 | 검색 | Search |
| 复制 | 复制 | 複製 | コピー | 복사 | Copy |
| 保存 | 保存 | 儲存 | 保存 | 저장 | Save |
| 取消 | 取消 | 取消 | キャンセル | 취소 | Cancel |
| 确认 | 确认 | 確認 | 確認 | 확인 | Confirm |
| 删除 | 删除 | 刪除 | 削除 | 삭제 | Delete |
| 重命名 | 重命名 | 重新命名 | 名前を変更 | 이름 바꾸기 | Rename |
| 导入 | 导入 | 匯入 | インポート | 가져오기 | Import |
| 导出 | 导出 | 匯出 | エクスポート | 내보내기 | Export |
| 恢复默认 | 恢复默认 | 還原預設值 | デフォルトに戻す | 기본값으로 복원 | Reset to defaults |
| 顶栏布局后缀 | · 三栏/双栏/单栏 | · 三欄/雙欄/單欄 | · 3列/2列/1列 | · 3열/2열/1열 | · 3-col/2-col/1-col |
| 握姿（握持手检测） | 握姿 / 握持手 | 握持手 / 智感握持 | グリップ検知 / 握り手 | 그립 감지 / 그립 손 | Grip detection / grip hand |
| 顶栏库标签 | 库 | 資料庫 | DB | DB | DB |
| 字段 | 字段 | 欄位 | フィールド | 필드 | field |
| 元素 | 元素 | 元素 | 要素 | 요소 | element |
| 编码 | 编码 | 編碼 | エンコーディング | 인코딩 | Encoding |
| 体积 | 体积 | 大小 | サイズ | 크기 | Size |
| 排序 | 排序 | 排序 | 並び替え | 정렬 | Sort |
| 索引 | 索引 | 索引 | インデックス | 인덱스 | index |
| 操作（列） | 操作 | 操作 | 操作 | 작업 | Actions |
| 项（计数） | 项 | 項 | 件 | 개 | item(s) |
| 永久（TTL） | 永久 | 永久 | 無期限 | 영구 | Permanent |
| 已过期 | 已过期 | 已過期 | 期限切れ | 만료됨 | Expired |
| 文本（格式） | 文本 | 文字 | テキスト | 텍스트 | Text |
| 成员 | 成员 | 成員 | メンバー | 멤버 | Member |
| 分值 | 分值 | 分值 | スコア | 점수 | Score |
| 经度 / 纬度 | 经度 / 纬度 | 經度 / 緯度 | 経度 / 緯度 | 경도 / 위도 | Longitude / Latitude |
| 消息 ID | 消息 ID | 訊息 ID | メッセージ ID | 메시지 ID | Message ID |
| 字节偏移 | 字节偏移 | 位元組偏移 | バイトオフセット | 바이트 오프셋 | Byte offset |
| 置位数 | 置位数 | 設定位數 | セット済みビット数 | 설정된 비트 수 | Set bits |
| 估算基数 | 估算基数 | 估算基數 | 推定基数 | 추정 카디널리티 | Est. cardinality |
| 原文（编辑页签） | 原文 | 原文 | 生テキスト | 원문 | Raw |
| 位置 / 位 | 位置 / 位 | 位置 / 位元 | 位置 / ビット | 위치 / 비트 | position / bit |
| 序号 | 序号 | 序號 | 番号 | 순번 | Index |

`value.*.col.*` 用于值页表格列头：引擎 `ValueView.columns` 仍保留内部中文标签，`key_pane.cj` 的 `valueColumnText()` 在展示层映射，内部比对行以 `// i18n-ignore: tech` 豁免扫描。`value.add.*` 同理映射 `engine/src/value_actions.cj` 的 `addLabel()`（字段/元素/成员/消息/位置/位），配合 `value.edit.title.add` 拼出「新增字段 / Add field / フィールドを追加」。

`value.copy.label` 与 `value.copy.label.content` 作为 `common.copied` / `common.copyFailed` 的前缀传入，英文值保留尾部空格以拼出 `Value copied` / `Content copied`，其余语言不需要尾空格。

`value.hint.*` 是编辑浮层的 Redis 命令提示，保留 `ZADD` / `GEOADD` / `SETBIT` / `SREM` / `SADD` 等命令名与 `geohash` 原文，仅翻译说明句。

## 终端 / 订阅发布 / Stream 术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 终端 | 终端 | 終端機 | ターミナル | 터미널 | Terminal |
| 输出 | 输出 | 輸出 | 出力 | 출력 | Output |
| 频道 | 频道 | 頻道 | チャンネル | 채널 | Channel |
| 精确 / 模式 | 精确 / 模式 | 精確 / 模式 | 完全一致 / パターン | 정확 / 패턴 | Exact / Pattern |
| 消息流 | 消息流 | 訊息串流 | メッセージストリーム | 메시지 스트림 | Message stream |
| 消费组 | 消费组 | 消費群組 | コンシューマーグループ | 컨슈머 그룹 | Consumer group |
| 消费者 | 消费者 | 消費者 | コンシューマー | 컨슈머 | Consumer |
| 时间线 | 时间线 | 時間軸 | タイムライン | 타임라인 | Timeline |
| 认领（XCLAIM） | 认领 | 認領 | 引き継ぎ | 인수 | Claim |
| 确认（XACK） | 确认 | 確認 | 確認 | 확인 | Acknowledge |
| 待处理（pending） | 待处理（pending） | 待處理（pending） | pending | pending | pending |

- Redis 命令与协议术语（`PUBLISH`、`SUBSCRIBE`、`XADD`、`XACK`、`XCLAIM`、`XREAD`、`XPENDING`、`XINFO`、`pending`、`stream key`、Redis 错误原文）保留英文，仅翻译说明句与状态词。
- `console.*` 用于终端输出、RESP 渲染与命令执行提示；`pubsub.*` 用于频道订阅/发布；`stream.*` 用于 Stream 时间线与消费组工作台。

## 服务器概览 / 诊断 / 日志 / 反馈 / 关于术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 概览 | 实例概览 | 執行個體概覽 | インスタンス概要 | 인스턴스 개요 | Instance overview |
| 持久化 | 持久化 | 持久化 | 永続化 | 영속성 | persistence |
| 复制（副本） | 复制 / 副本 | 複製 / 複本 | レプリケーション / レプリカ | 복제 / 복제본 | replication / replica |
| 碎片率 | 碎片率 | 碎片率 | フラグメンテーション率 | 단편화 비율 | Fragmentation |
| 命中率 | 命中率 | 命中率 | ヒット率 | 적중률 | Hit rate |
| 自检 | 自检 | 自我檢查 | セルフチェック | 셀프 체크 | Self-check |
| 压测 | 压测 | 壓力測試 | 負荷テスト | 부하 테스트 | Stress test |
| 缓存（反馈来源） | 缓存 | 快取 | キャッシュ | 캐시 | Cached |
| 隐私说明 | 隐私说明 | 隱私說明 | プライバシー説明 | 개인정보 안내 | Privacy notice |
| 能力边界 | 支持范围与能力边界 | 支援範圍與能力邊界 | サポート範囲と機能の境界 | 지원 범위 및 기능 경계 | Scope & limitations |

- `overview.*` 用于实例概览、`diag.*` 用于诊断表单与自检输出、`logs.*` 用于日志子栏目、`feedback.*` 用于 GitHub Issues 反馈、`about.*` 用于关于/授权/依赖/隐私说明。
- 按约定保持原文的内容：诊断信息复制正文、日志正文与 Hilog 日志（以 `// i18n-ignore: tech` 或 `// i18n-ignore: log` 行级豁免），以及依赖包名、Redis 命令与 `MIT License` 名称。

## 设置常规分区术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 外观 | 外观 | 外觀 | 外観 | 모양 | Appearance |
| 智感握姿 | 智感握姿 | 智感握持 | グリップ検知 | 그립 감지 | Grip detection |
| 显示偏好 | 显示偏好 | 顯示偏好 | 表示設定 | 표시 설정 | Display preferences |
| 等宽字号 | 等宽字号 | 等寬字級 | 等幅フォントサイズ | 고정폭 글꼴 크기 | Monospace font size |
| 二进制显示 | 二进制显示 | 二進位顯示 | バイナリ表示 | 바이너리 표시 | Binary display |
| 探测 / 展示 / 硬上限 | 探测上限 / 展示上限 / 硬上限 | 探測上限 / 展示上限 / 硬上限 | プローブ上限 / 表示上限 / ハード上限 | 프로브 상한 / 표시 상한 / 하드 상한 | Probe / Display / Hard limit |
| 危险操作确认 | 危险操作确认 | 危險操作確認 | 危険操作の確認 | 위험 작업 확인 | Dangerous command confirmation |
| 配置与凭据 | 配置与凭据 | 設定與憑證 | 設定と認証情報 | 설정 및 자격 증명 | Config & credentials |

- `settings.general.*` 用于常规分区标签、说明与选项；`settings.status.*` / `settings.err.*` / `settings.config.*` 用于设置状态、校验与导入导出提示；`grip.*` 用于握姿状态。
- 通用设置状态提示不再拼接内部键名（`settings.status.updated`）；设置校验错误由引擎 `settings_model.cj` 经 `tf()` 返回；Hilog 日志正文与配置导入导出日志以 `// i18n-ignore: log` 保持原文。

## 宿主层通知与系统能力术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 剪贴板 | 剪贴板 | 剪貼簿 | クリップボード | 클립보드 | Clipboard |
| 未分组 | 未分组 | 未分組 | 未分類 | 미분류 | Ungrouped |
| 顶层 | 顶层 | 頂層 | 最上位 | 최상위 | Top level |
| 证书 | 证书 | 憑證 | 証明書 | 인증서 | Certificate |

- `ui.*` 用于宿主层通知、弹窗、剪贴板、文件选择器与配置存储提示；`ERR ` 与 `OK ` 是 `profile_store.cj` 的函数返回协议前缀，翻译时保留，只翻译其后的说明。
- 界面层（`entry/src/main/cangjie/**`）不允许保留存量硬编码基线：`tools/i18n-check.mjs --check` 会拒绝界面文件的任何基线允许数；仅日志/技术明细可用行级 `// i18n-ignore: log|tech` 豁免。

## 引擎握手与认证术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 握手 | 握手 | 交握 | ハンドシェイク | 핸드셰이크 | Handshake |
| 认证 | 认证 | 驗證 | 認証 | 인증 | Authentication |
| 回落 | 回落 | 回落 | フォールバック | 대체 | Fall back |
| 连通性校验 | 连通性校验 | 連線檢查 | 接続確認 | 연결 확인 | Connectivity check |
| 证书 | 证书 | 憑證 | 証明書 | 인증서 | Certificate |

- `err.handshake.*`、`err.auth.*`、`err.cert.*`、`err.info.*` 用于引擎握手、认证、CA 证书与 INFO 权限错误；`conn.status.failed` 用于树节点状态词。
- 协议错误原文（如 `WRONGPASS`、`NOAUTH`、`NOPROTO`、`ERR unknown command`）与 PEM 标记（`-----BEGIN CERTIFICATE-----` 等）保留原文，仅翻译中文说明句；`conn_tree.cj` 的 `UNGROUPED_LABEL` 为内部常量，标 `// i18n-ignore: tech`。

## 读写、值操作与命令执行术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 写操作 | 写操作 | 寫入操作 | 書き込み操作 | 쓰기 작업 | Write operation |
| 分值 | 分值 | 分值 | スコア | 점수 | Score |
| 区间 | 区间 | 區間 | 範囲 | 구간 | Range |
| 过期时间 | 过期时间 | 過期時間 | 有効期限 | 만료 시간 | Expiration |
| 基数 | 基数 | 基數 | 基数 | 카디널리티 | Cardinality |
| 受影响范围 | 受影响范围 | 受影響範圍 | 影響範囲 | 영향 범위 | Scope |

- `err.write.*` 用于写操作拒绝与成功效果；`cmd.scope.*` 用于危险命令确认的范围说明；`value.type.*` / `value.note.*` 用于各 Redis 类型的视图标签与说明。
- `handlers.cj` 的 `view.columns.add(...)`、`value_actions.cj` 的 `addLabel`、`core/resp.cj` 的 RESP 摘要与 `key_list.cj` 单位均属内部技术标签，由展示层映射或保留原文，标 `// i18n-ignore: tech`。

## 自检、格式化与诊断术语

| 键/概念 | zh-Hans | zh-Hant（台湾用语基准） | ja | ko | en |
| --- | --- | --- | --- | --- | --- |
| 自检 | 自检 | self-check | 自己チェック | 자체 점검 | Self-check |
| 载荷 | 载荷 | 酬載 | ペイロード | 페이로드 | Payload |
| 时间戳 | 时间戳 | 時間戳記 | タイムスタンプ | 타임스탬프 | Timestamp |
| 魔数 | 魔数 | 魔數 | マジックナンバー | 매직 넘버 | Magic number |
| 截断 | 已截断 | 已截斷 | 切り詰め | 잘림 | Truncated |
| 解码链 | 解码链 | 解碼鏈 | デコードチェーン | 디코딩 체인 | Decode chain |
| 未分组 | 未分组 | 未分組 | 未分類 | 미분류 | Ungrouped |

- `check.data.*` / `check.format.*` 用于数据层与格式化离线自检项目名、明细和汇总；`fmt.*` 覆盖值探测、单元格视图、编辑器格式提示、体积/解码阈值、相对时间与 TTL。
- `profile.*` 用于连接配置解析与导入导出错误。
- `fmt.truncated` 作为截断语义词，`data_self_check.cj` 用 `view.note.contains(tr("fmt.truncated"))` 做语言无关判断；各语言 `fmt.truncation.hint` 均以该词开头。
- `base64.cj`、`inflate.cj`、`json_tree.cj` 的解析器诊断原文与 `magic.cj` 的 XML 结构明细属技术明细，保留原文并逐行标 `// i18n-ignore: tech`；仅魔数类型标签、JWT 摘要与时间戳描述入目录。

## 现有文案键前缀

- `settings.language.*`、`settings.status.*`：设置页语言卡片与状态提示。
- `nav.*`：外壳导航（dock/导航轨标签与各页占位描述）；dock 短标签 `nav.pubsub` 用「订阅/Pub/Sub」，完整标题 `nav.pubsubFull` 用「订阅 / 发布」。
- `top.*`：顶栏（面包屑布局后缀、库标签、连接状态词）；`theme.mode.*`：顶栏主题标签。
- 后续迁移按域使用：`nav.*`、`common.*`、`conn.*`、`key.*`、`value.*`、`console.*`、`pubsub.*`、`server.*`、`settings.*`、`about.*`、`err.*`、`log.*`。

## 审校清单

1. 运行 `node tools/i18n-check.mjs --check`：确认五语键一致、占位符一致、生成表最新、无超出基线的硬编码。
2. 对照本表统一术语；特意保留英文的 Redis 术语不得意译。
3. 检查日文/韩文/繁体母语可读性与语气一致；英文无长句截断风险（配合真机/三档布局走查）。
