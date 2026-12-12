# VocalCut 구조

> 대상: v0.2.1(리팩터링 후) 기준. 동작 계약은 바뀌지 않았다.
> 정본: 이 문서는 코드 배치와 데이터 흐름을 설명한다. 엔진 인자·이벤트 계약의 정본은 `engine/run.py`.

## 1. 레이어

```
app/VocalCut/
├─ App/          앱 수명·상태·설정
│  ├─ VocalCutApp.swift   @main, 윈도우 1개, 첫 드롭/드롭 핸들러
│  ├─ AppModel.swift      @MainActor @Observable — 큐·화면 전이·엔진 오케스트레이션
│  ├─ Settings.swift      Preset/Stem/AudioFormat/SampleRate/AppLanguage/AppSettingsData
│  ├─ SettingsStore.swift UserDefaults 읽기·쓰기 + v1→v2 마이그레이션
│  ├─ Models.swift        AudioProbe/JobState/JobResult/TrimRange/Job/Format/AudioTypes
│  ├─ WaveformCache.swift 실제 피크 파형 (8kHz 모노, 96버킷, 경로별 캐시)
│  └─ L10n.swift          en/ko 문자열
├─ Engine/       엔진 프로세스 (순수 Foundation, UI 의존 없음)
│  ├─ EngineEvent.swift   NDJSON → EngineEvent 디코딩
│  ├─ EngineLocator.swift 번들된 python·run.py·모델 디렉터리 탐색
│  └─ EngineProcess.swift EngineRequest → Process 실행, stdout 줄 단위 파싱, 취소
├─ Audio/        재생 (AVFoundation, UI 의존 없음)
│  ├─ PreviewPlayer.swift 결과 스템 A/B 미리듣기·스템 전환·심리스 루프
│  └─ TrimPlayer.swift    구간 선택 시트 전용 루프 플레이어
├─ Design/       Theme — warm paper 토큰 (색·타이포·간격)
└─ Views/        레이아웃만
   ├─ RootView / QueueView / DoneView / PreviewView / TrimSheet / SettingsSheet
   ├─ Components — TitleBar·StatusBar·EngineChip·ScreenHeading·SetupBar·DropZone·SectionCard
   └─ Rows — JobRow 등
```

의존 방향은 `Views → App → Engine/Audio` 단방향이다. `Engine/`과 `Audio/`는 `AppModel`이나 `Theme`을 참조하지 않는다.

## 2. 데이터 흐름

```
드롭/선택
  └─ AppModel.addFiles(urls)
       ├─ 폴더면 재귀 열거(AudioTypes.isAudio), 최대 200개
       ├─ 표준화 경로로 중복 제거
       └─ AVAudioFile로 probe(길이·샘플레이트·채널) → Job(url:probe:)을 jobs에 추가

startQueue()
  └─ pump(): 대기 중 첫 Job(트림 시트가 열린 Job 제외)에 대해
       EngineRequest(input:outputRoot:preset:stems:format:depth:rate:normalize:modelDir:trim…)
       → EngineProcess.run(onEvent:onExit:)

EngineProcess
  └─ Process: Contents/Resources/engine/python/bin/python3 run.py …
       stdout NDJSON → EngineEvent.decode → AppModel.handle(_:for:)
       event: start / progress / done / error / finished / plan

종료(handleExit)
  ├─ 0 + result      → state = .done
  ├─ 130/cancelled   → state = .cancelled
  └─ 그 외            → state = .failed(message)
  └─ pump() — 다음 Job, 대기가 없으면 finishSessionIfNeeded() → screen = .done
```

미리듣기는 엔진과 무관하다. `PreviewView`가 `PreviewPlayer.load(urls:)`로 스템 파일을 직접 열고, `TrimSheet`는 `TrimPlayer`로 구간만 루프한다. 파형은 `WaveformCache.heights(for:)`가 파일 경로+수정시각 키로 한 번만 디코드한다.

## 3. 엔진 계약

- 요청은 CLI 인자, 응답은 stdout의 NDJSON 1줄 1이벤트(`engine/run.py`의 `emit`).
- 진행률 `pct`는 0~100, `eta`는 초. Swift 쪽에서 0~1로 정규화한다.
- `done`의 `stems`는 `{"vocals": "/절대/경로.wav", …}`. `AppModel.mapStems`가 `Stem`으로 매핑한다.
- 취소는 SIGINT → 엔진이 `cancel` 이벤트 후 130으로 종료.
- 엔진은 `HF_HUB_OFFLINE=1`로 동작하며 런타임 네트워크를 쓰지 않는다.

## 4. 설정

- 키: `vocalcut.settings.v2`(JSON). v1 키가 있으면 한 번 읽어 `saveInstrumental = false`로 마이그레이션하고 v2로 다시 쓴다.
- `AppModel.settings`의 `didSet`이 `SettingsStore.save`를 호출하고, 언어가 바뀌면 `L10n.shared.language`를 갱신한다.
- 출력 기본 경로: `~/Music/VocalCut`.

## 5. 빌드·번들

- `app/project.yml`이 `VocalCut/` 폴더 전체를 소스로 잡는다 → **파일 추가·이동은 `xcodegen generate`만으로 반영**된다. Xcode 프로젝트 파일은 커밋하지 않는다.
- `scripts/install.sh [Debug|Release]`: `xcodegen generate` → `xcodebuild` → `~/Applications/VocalCut.app`에 복사 → `engine/bundle`을 `Contents/Resources/engine`에 주입 → ad-hoc 재서명.
- 엔진 번들은 `scripts/make-engine-bundle.sh`가 만든다(python·torch·demucs·모델 포함, 약 850MB).

## 6. 리팩터링 이력 (2026-12)

`docs/plans/REFACTOR_2026-12.md` 참조. 요약: 뷰 파일에서 플레이어 2종 분리, `Engine.swift`를 이벤트/탐색/프로세스로 분리, `Models.swift`에서 설정 모델 분리, `SettingsStore` 도입, 파일 크기 포맷 통합. 동작·UI·설정 키 변경 없음.
