# 리팩터링 계획 — 2026-12-12

> 목적: 동작 변경 없이 책임 경계를 정리해 이후 기능 추가(M4 보류 상태의 v0.3 후보)를 쉽게 만든다.
> 원칙: UI·엔진 계약·파일명 규칙은 그대로. 각 단계마다 `scripts/install.sh Debug` 빌드로 검증한다.

## 1. 현황 (실측)

| 파일 | 줄 | 문제 |
|---|---:|---|
| `Views/PreviewView.swift` | 880 | 뷰 444줄 + `PreviewPlayer` 435줄이 한 파일 |
| `Views/TrimSheet.swift` | 540 | 뷰 416줄 + `TrimPlayer` 123줄이 한 파일 |
| `App/AppModel.swift` | 513 | 설정 저장·큐·엔진 이벤트·화면 전이가 한 클래스 |
| `Engine/Engine.swift` | 396 | 이벤트 DTO·경로 탐색·프로세스 실행이 한 파일 |
| `App/Models.swift` | 268 | 설정 모델과 작업 모델·포맷터 혼재 |
| `engine/run.py` | 557 | 단일 스크립트(번들 단순성 위해 유지) |

중복: `Job.sizeLabel`과 `PreviewView.sizeLabel`이 같은 `ByteCountFormatter` 로직을 각자 구현.

## 2. 단계

### R1 — 오디오 계층 분리 (저위험)
- `Audio/PreviewPlayer.swift`: `PreviewView`에서 클래스 이동(약 435줄). 뷰는 레이아웃만 남는다.
- `Audio/TrimPlayer.swift`: `TrimSheet`에서 클래스 이동(약 123줄).
- 새 파일은 `project.yml`의 폴더 소스 + `xcodegen generate`로 자동 포함.

### R2 — 엔진 계층 분리
- `Engine/EngineEvent.swift`: `RawEngineEvent`, `EngineEvent`.
- `Engine/EngineLocator.swift`: `EngineLocation`, `EngineLocatorError`, 탐색 함수.
- `Engine/EngineProcess.swift`: `EngineRequest`, `EngineProcess`.
- `Engine/Engine.swift`는 삭제하거나 타입 별칭만 남기지 않고, 파일 자체를 위 3개로 대체.

### R3 — 모델 경계 정리
- `App/Settings.swift`: `Preset`, `Stem`, `AudioFormat`, `SampleRate`, `AppSettingsData`, `AppLanguage`.
- `App/Models.swift`: `AudioProbe`, `JobState`, `JobResult`, `TrimRange`, `Job`, `Format`, `AudioTypes`.
- `Format.bytes(_:)` 추가 후 `Job.sizeLabel`·`PreviewView.sizeLabel`을 한 곳으로 통합.

### R5 — 설정 저장 분리
- `App/SettingsStore.swift`: UserDefaults 읽기·쓰기, `vocalcut.settings.v2` 키, v1 마이그레이션.
- `AppModel`은 `settings` 상태만 들고, 저장은 `SettingsStore`에 위임한다. 화면·설정 키 의미는 바꾸지 않는다.

### R4 — 문서·검증
- `docs/ARCHITECTURE.md`: 레이어(App/Design/Engine/Audio/Views)와 데이터 흐름(드롭→큐→엔진 NDJSON→결과→미리듣기).
- 각 단계 `install.sh Debug` + 실행 스모크(앱 기동·엔진 칩 표시).
- 실기 화면 판정은 사용자 1회 확인으로 대체.

## 3. 하지 않는 것
- `engine/run.py` 패키지 분할: 번들 복사·경로 계약이 늘어나는 이득보다 위험이 크다. 함수 경계 유지.
- 동작·UI·파일명·설정 키 변경.
- M4(서명·공증·릴리스): 사용자 결정으로 보류.

## 4. 기능 갭 분석
유사 앱 조사 결과는 `docs/research/COMPETITORS_2026-12.md`에 별도 기록하고, 이 계획의 R1~R3 완료 후 후보를 사용자와 고른다.

## 5. 결과 (2026-12-12)

| 단계 | 결과 | 검증 |
|---|---|---|
| R1 | `Audio/PreviewPlayer.swift`, `Audio/TrimPlayer.swift` 분리 | 빌드 통과 |
| R2 | `Engine/{EngineEvent,EngineLocator,EngineProcess}.swift` 분리, `Engine.swift` 삭제 | 빌드 통과 |
| R3 | `App/Settings.swift`·`Models.swift` 경계 정리, `Format.bytes(_:)` 통합 | 빌드 통과 |
| R5 | `App/SettingsStore.swift` 추가, `AppModel` 저장 위임 | 빌드 통과 |
| R4 | `docs/ARCHITECTURE.md` 작성, 경쟁 조사 문서 완성 | `xcodebuild Debug` **BUILD SUCCEEDED** |

- 추가 수정: `EngineLocator`의 Debug 엔진 경로를 폴더명 하드코딩에서 **소스 파일 위치 기준 저장소 루트**로 변경(저장소 이름이 바뀌어도 동작).
- 동작 계약·UI·파일명·설정 키 변경 없음. 실기 화면 판정은 사용자 확인 몫.
