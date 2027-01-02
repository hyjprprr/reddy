[English](README.en.md) | [简体中文](README.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | **한국어**

# Reddy

Reddy는 **HarmonyOS NEXT** 기반의 Redis 그래픽 클라이언트로, 스마트폰·태블릿·2in1 기기를 지원합니다. 연결 관리, 키 탐색, 값 편집, 명령 콘솔, 서버 관측을 하나의 적응형 인터페이스에 통합했습니다. UI와 비즈니스 로직은 모두 Cangjie(倉頡)로 작성되어 Cangjie ArkUI 바인딩으로 직접 렌더링되며, Redis 기능은 `redis-sdk`, TLS는 Cangjie `stdx` + OpenSSL을 사용합니다.

> 현재 버전: `2.0.1` (release) · 라이선스: MIT License

## 주요 기능

- **연결 관리**: Standalone / Sentinel / Cluster 3가지 토폴로지, RESP/RESP3 인코딩, TLS, 인증 및 논리 DB 선택, 자격 증명 안전 저장, 연결 실패 시 예측 가능한 재연결과 오류 표시.
- **키 탐색**: `SCAN` 커서 기반 증분 로드, 구분자에 따른 계층 그룹화, 키 필터, TTL / 타입 등 메타데이터 표시 및 키 삭제.
- **값 보기**: string, hash, list, set, zset, stream, bitmap, HyperLogLog, geo, RedisJSON의 구조화된 표현. 물리 타입과 논리 타입 분리(예: string에 저장된 비트맵, zset에 저장된 geo), 대용량 키 청크 읽기 및 페이지네이션.
- **콘텐츠 감지**: 전부 로컬에서 수행하며 여러 신호로 텍스트 / JSON / YAML / Hex 후보 보기를 추론합니다. 신뢰도 정렬, 구문 강조, 접기, 타입별 보기 환경 설정 기억, 대용량 값 잘림 및 필요 시 전체 로드를 지원합니다.
- **명령 콘솔**: 임의의 Redis 명령 실행, 기록 및 자동 완성, 구조화된 결과 표시, 위험 명령 확인, 출력 용량 제어. 콘솔 출력은 다른 화면과 독립적입니다.
- **Pub/Sub 워크벤치**: 채널 정확 구독 및 `*`/`?` 패턴 구독, PUBLISH 발행과 도착 확인, 최근 발행 이력, 「메시지」 탭의 읽지 않음 배지, 상세 오버레이의 긴 내용 잘림 안내 및 여러 형식 보기. 구독 의도는 연결별로 유지되어 화면이나 연결을 전환해도 자동 복원됩니다.
- **Stream 워크벤치**: 키 목록과 항목 타임라인. 한 번의 `XADD`로 여러 필드/값 제출(`XADD key f1 v1 f2 v2 ...`), 컨슈머 그룹 생성/삭제, 컨슈머로 새 메시지 읽기, pending 목록, XACK 확인, XCLAIM 인계, 주기적 자동 따라가기 폴링.
- **서버 개요**: INFO 그룹, Keyspace 통계, 추세 샘플링, 클러스터 노드 보기.
- **설정 및 진단**: 읽기 전용 모드, 위험 작업 확인 정책, 표시 환경 설정, 임계값 및 새로고침 기본값, 설정 내보내기/가져오기, 자격 증명 지우기, 자체 점검, 부하 테스트, 애플리케이션 로그 보기.
- **멀티 디바이스 적응**: 스마트폰 / 태블릿 / 2in1 3단계 레이아웃, 라이트 / 다크 / 시스템 테마, 키보드와 포인터 지원, 스마트 그립(권한 필요).
- **다국어 UI**: 설정 화면에서 간체 중국어, 번체 중국어, 일본어, 한국어, 영어를 선택할 수 있으며 기본값은 「시스템 설정 따르기」입니다. 지원하지 않는 시스템 언어는 영어로 대체됩니다. UI 문구와 엔진 오류/상태 메시지는 즉시 전환되며, 로그 본문과 진단 기술 상세는 생성 시 원문을 유지합니다.
- **피드백 및 정보**: GitHub Issues로 이동. 정보 화면에 버전, 빌드 정보, 권한, 타사 의존성 안내를 표시합니다.

## 기술 스택

| 계층 | 기술 |
| --- | --- |
| 애플리케이션 언어 | Cangjie(`.cj`, Cangjie ArkUI 바인딩) |
| Cangjie 코어 | Cangjie 1.2.0-beta.rc3 + `redis-sdk` 3.0.0 + `stdx` 1.2.0.1 |
| 네이티브 UI | Cangjie ArkUI 바인딩 직접 렌더링, 단일 HAP |
| 대상 API | API 26 (HarmonyOS NEXT), SDK 6.1.1(24) 호환 |
| 기기 유형 | phone / tablet / 2in1 |
| 빌드 체계 | DevEco Studio + hvigor + ohpm + cjpm |
| 시스템 기능 | `@kit.*` (ArkUI, AbilityKit, NetworkKit, BasicServicesKit, MultimodalAwarenessKit 등) |
| 도구 스크립트 | Node.js ESM(`.mjs`), Bash(`.sh`), PowerShell(`.ps1`) |

## 디렉터리 구조

```
reddy/
├── AppScope/                 앱 수준 설정 및 리소스(app.json5, 앱 이름)
├── entry/                    유일한 앱 모듈(단일 HAP)
│   ├── src/main/cangjie/     Cangjie UI 및 진입점(Ability, 페이지, 패널, 호스트 계층)
│   ├── logic/                순수 로직 하위 모듈(host_core / uicore 및 테스트)
│   ├── src/main/resources/   문자열, 색상, 미디어, 빌드 정보
│   ├── cjpm.toml             모듈 의존성(engine 및 entry/logic)
│   └── oh-package.json5      모듈 수준 의존성
├── engine/src/               순수 Cangjie 로직 엔진(연결, 포맷, 데이터, 셸, 호스트 포트)
│   └── i18n/                 JSON에서 생성한 5개 언어 카탈로그 및 tr/tf 코어
├── i18n/                     5개 언어 JSON 원본, 용어집, 스캔 기준선
├── third_party/              redis-sdk / hyperion 소스 및 stdx 사전 빌드
├── tools/                    빌드·배포·검증 스크립트(i18n-check.mjs 포함)
├── docs/                     개발 가이드, 검증 기록, 참고 자료
├── oh-package.json5          앱 수준 의존성(ohpm)
├── build-profile.json5       제품 및 모듈 빌드 설정
└── README*.md                다국어 프로젝트 설명(상단 링크로 언어 전환)
```

## 설치 및 빌드

1. **API 26**을 지원하는 DevEco Studio와 HarmonyOS NEXT SDK, DevEco Cangjie 플러그인(`cjc 1.2.0-beta.rc3`)을 설치합니다.
2. 프로젝트 루트에서 의존성을 설치합니다:

   ```bash
   ohpm install
   ```

   `third_party/stdx`에는 경량화된 공식 사전 빌드가 포함되어 있으며, `third_party/redis-sdk`와 `third_party/hyperion`은 OHOS에 맞춰 조정된 Cangjie 소스입니다.

3. DevEco Studio로 프로젝트 루트를 열어 `entry` 모듈을 빌드/실행하거나, ABI 보조 스크립트를 사용합니다:

   ```bash
   powershell -File tools/build-abi.ps1                       # 기본 arm64-v8a(실기기/배포)
   powershell -File tools/build-abi.ps1 -Abi x86_64           # 에뮬레이터 개발 전용
   powershell -File tools/build-abi.ps1 -Abi x86_64 -EmulatorRuntime   # 시스템 cjsdk가 없는 에뮬레이터
   ```

   산출물은 `dist/reddy-<version>-<abi>.hap`에 저장되며 배포에는 `arm64-v8a`만 사용합니다. 일상적인 배포, 스크린샷, 기기 서명 전환은 [개발 가이드](docs/development.md)를 참고하세요.

### TLS 및 인증서

TLS 연결은 시스템 신뢰 체인을 사용합니다. 연결 양식에서 TLS를 켜면 「파일 선택」으로 사용자 지정 CA를 불러오거나 「고급」에서 PEM을 붙여 넣을 수 있습니다. 선택 후 인증서 개수, DER 크기, SHA-256 지문이 표시되며 형식이 잘못되면 연결을 차단합니다. 자체 서명 인증서의 경우 「TLS 서버 이름」에 인증서 SAN의 도메인(예: `localhost`)을 입력하세요. IP를 입력하면 `bad certificate`가 발생합니다. 진단 페이지의 Cangjie 자체 점검(PING / DBSIZE / SCAN / readValue / 읽기 전용 / 시간 초과 / 교차 타입 / Pub/Sub)은 「설정 › 진단 › 점검 명령」에서 확인할 수 있습니다.

## 검증

Cangjie 엔진 순수 로직 단위 테스트 및 소스 lint(Windows 호스트에서 직접 실행, 기기 불필요):

```bash
powershell -File tools/cj-test.ps1
powershell -File tools/cj-lint.ps1
node tools/i18n-check.mjs --check        # 5개 언어 카탈로그, 생성 테이블, 하드코딩 중국어 게이트
```

실기기 통합 테스트, 클러스터 / Sentinel 환경 구성, 국제화 카탈로그 작성, 기기 점검 절차는 [개발 가이드](docs/development.md#验证)를 참고하세요.

## 타사 의존성

| 의존성 | 버전 | 라이선스 | 용도 |
| --- | --- | --- | --- |
| `redis-sdk` | 3.0.0 | Apache-2.0(런타임 예외 포함) | Cangjie Redis 클라이언트: RESP2/RESP3, 명령, Pub/Sub, Sentinel, Cluster |
| `hyperion` | 3.0.0 | Apache-2.0(런타임 예외 포함) | `redis-sdk`가 사용하는 Cangjie TCP 통신 프레임워크, TLS 클라이언트 지원 |
| `cangjie-stdx` | 1.2.0.1 | Apache-2.0(런타임 예외 포함) | `stdx.net.tls`, `stdx.crypto.*` 제공 Cangjie 확장 |
| `OpenSSL` | 3.x(ohos-rs 사전 빌드) | Apache-2.0 | `stdx` TLS 암호화 백엔드 |
| `@ohos/hypium` | 1.0.25 | Apache-2.0 | 단위 테스트 프레임워크, 개발 시에만 사용 |
| `@ohos/hamock` | 1.0.0 | Apache-2.0 | 테스트 모킹, 개발 시에만 사용 |

`@kit.*` 및 Cangjie SDK/런타임은 플랫폼 기능이므로 타사 의존성에 포함하지 않습니다. `redis-sdk`, `hyperion` 소스는 `third_party/`에 있으며 `stdx` 사전 빌드는 저장소에 포함됩니다(`tools/fetch-stdx.ps1`로 갱신 가능).

## 라이선스

[MIT License](LICENSE)로 배포됩니다. 타사 의존성은 위 표의 각 라이선스를 따릅니다.
