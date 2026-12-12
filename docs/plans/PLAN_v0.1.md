# PLAN v0.1 — VocalCut (가칭)

> 상태: 기획 · 2026-12-12
> 한 줄: 오디오 파일을 끌어다 놓으면 **목소리만**(또는 반주만) 뽑아 주는 맥 로컬 앱.

## 0. 왜 앱인가

- 지금은 `uvx demucs ...`를 파일마다 수동 실행하고, 출력 경로·포맷을 손으로 맞춘다.
- ffmpeg 필터 3종은 배경음이 남아 실패했고, Demucs만 결과가 깨끗했다. 그 경로를 앱에 고정한다.
- 업로드·계정·서버 없이 **이 맥 안에서만** 동작해야 한다. 개인용, 재사용이 목적.

## 1. 이름 후보

| 이름 | 의미 | 비고 |
|---|---|---|
| **VocalCut** (권장·작업명) | 보컬만 잘라낸다 | 기능이 바로 연상. 폴더·번들 ID 선점 |
| StemDeck | stem을 다루는 덱 | FetchDeck과 패밀리감, 4-stem 확장에 유리 |
| PureVoice | 순수 목소리 | 설명적이나 흔한 이름 |

→ v0.1은 **VocalCut**으로 진행하고, 최종 확정은 사용자 판단. 이름이 바뀌어도 폴더만 rename하면 된다.

## 2. 플랫폼·스택

- **플랫폼**: macOS 14 Sonoma+ · Apple Silicon(arm64) 우선. Intel은 v0.2 검토.
- **UI**: SwiftUI 단일 윈도우. 드래그앤드롭 + 큐.
- **엔진**: demucs 4.1.0 + torch 2.15 + Python 3.12 (uv로 버전 고정).
- **실행**: 앱 번들에 런타임·wheel·모델을 포함하고, subprocess로 실행. stdout NDJSON으로 진행률 수신.
- **디코딩**: demucs가 `ffprobe`/`ffmpeg`를 PATH에서 찾으므로 **정적 ffmpeg·ffprobe(ffmpeg-static b6.1.1, arm64)를 번들 `Resources/engine/bin/`에 동봉**한다. 자르기 트림도 같은 바이너리 사용. Homebrew·시스템 ffmpeg 불필요.
- **출력**: WAV 16-bit PCM 기본, 24-bit/FLAC 옵션.
- **서명/배포**: Developer ID 서명 + 공증, **GitHub Releases 직접 배포**. 앱 스토어 금지(전역 HARD).
- **번들 ID**: `com.borasarang.vocalcut` (기존 프로젝트 관례).

## 3. 기능 정의

### MVP (v0.1 + v0.2 확장)

**v0.1 코어**

1. **입력**: 드래그앤드롭 또는 파일 선택. 여러 파일·폴더 지원. mp3·wav·m4a·aac·flac·aiff.
2. **큐**: 순차 처리, 파일별 진행률·전체 진행률, 취소·재시도.
3. **출력**: 원본 이름을 유지한 평면 파일. 기본 `{원본} ({stem 라벨}).wav` (예: `여3 - 저게 대체 뭐야 (보컬).wav`). 같은 이름이 있으면 ` (2)` 접미.
4. **결과**: 파일별 완료 표시, Finder에서 보기, 출력 폴더 열기.
5. **설정 기억**: 출력 폴더·포맷·모델·언어.
6. **엔진 자가 점검**: 첫 실행 시 런타임·모델 존재 확인, 없으면 안내.
7. **언어**: 영어 기본 + 한국어 UI.
8. **개인정보**: 네트워크 요청 없음. 파일명·오디오는 외부로 나가지 않는다.

**v0.2 추가 — 4종 (2026-12-12 사용자 선택)**

9. **4-stem 분리 + stem 선택**: htdemucs가 원래 vocals/drums/bass/other 4개를 출력하므로 추가 모델·다운로드 없음. 작업 옵션에서 stem 칩으로 저장 대상 선택(최소 1개), 완료 후 결과 행에 stem 태그 표시.
10. **미리듣기 + A/B 비교**: 결과 행 `Preview` → 파형·트랜스포트·stem solo/mute. 소스 토글 Original/Vocals/Instrumental, `⌥` 홀드로 A/B 크로스페이드. **재렌더 없이 이미 쓴 stem 파일을 AVFoundation으로 재생**만 한다.
11. **품질 프리셋**: Fast(shift 1) / Standard(shift 2) / High(shift 4, overlap 0.5). 프리셋은 demucs `--shifts`·`--overlap` 매핑일 뿐 별도 모델이 아니다.
12. **출력 세부 옵션**: 포맷 WAV(16/24-bit)·FLAC·ALAC·AAC, 샘플레이트(소스 유지/44.1/48/96), 피크 정규화(−1 dBFS), 반주 저장, 출력 폴더. 파일명은 원본 이름 + stem 라벨로 고정.

### v0.3 이후

- 동영상(mp4/mov)에서 오디오 추출.
- 폴더 배치·감시.
- demucs.cpp 또는 Core ML 변환으로 앱 크기·속도 개선.
- 파일별 옵션 override, 최근 작업 이력, 메뉴바 상주(2026-12-12 보류).

### 하지 않음

- 클라우드 업로드·계정·구독, iOS, 실시간 마이크 분리, 스토어 배포.

## 4. 화면

| 화면 | 내용 |
|---|---|
| 메인(Queue) | 잡 옵션 바(프리셋·stem 칩·출력 요약) + 드롭 존 + 큐 + 엔진 상태바 |
| 처리 중 | 행 내 진행률·남은 시간·취소 |
| 완료(Done) | 요약 배너 + 결과 행(stem 태그) + Preview·Reveal |
| 미리듣기(Preview) | 파형 + A/B 토글 + 트랜스포트 + stem mix(solo/mute/레벨) + Save stems |
| 설정 시트 | 출력 포맷·비트뎁스·샘플레이트·정규화·반주·출력 폴더, 분리 프리셋 매핑, 미리듣기, 언어 |

목업: `docs/mockups/main.html` (단일 HTML, Queue/Done/Preview/Settings 4상태 + 상단 mockbar 전환)

## 5. 아키텍처

```
VocalCut.app
├─ Contents/MacOS/VocalCut            (SwiftUI)
└─ Contents/Resources/engine/
   ├─ bin/python3.12                  (python-build-standalone)
   ├─ lib/python3.12/site-packages/   (demucs, torch, …)
   ├─ models/955717e8.safetensors     (80 MB)
   └─ run.py                          (NDJSON 진행 이벤트)
```

- **프로토콜**: stdout 한 줄 = JSON
  - `{"type":"progress","file":"…","pct":62,"eta":48}`
  - `{"type":"done","file":"…","out":"…"}`
  - `{"type":"error","file":"…","message":"…"}`
  - 로그는 stderr, UI에는 접이식 상세로만.
- **취소**: SIGINT → 3초 유예 → SIGKILL. 임시 파일 정리.
- **임시 파일**: `~/Library/Caches/VocalCut/tmp/<uuid>.wav`
- **출력 명명**: `--name-pattern "{track} ({label})"` 기본. 앱이 `--labels`로 `vocals=보컬,instrumental=반주,…`를 넘겨 UI 언어와 파일명을 맞춘다. 트랙별 하위 폴더 없이 출력 루트에 평면 저장하고, 같은 이름이 있으면 ` (2)`를 붙인다(덮어쓰기는 `--overwrite`).
- **모델**: `~/Library/Application Support/VocalCut/models/` (번들에서 최초 복사)
- **앱 크기 예상**: 600~800 MB(torch 포함). 개인용이므로 허용, 경량화는 v0.2.
- **동시성**: 엔진 1개 프로세스가 큐를 처리. 파일 단위로만 병렬화하지 않는다(메모리).

## 6. 마일스톤

| M | 내용 | 완료 기준 |
|---|---|---|
| M0 | 기획·목업 | ✅ 2026-12-12 목업 v0.2 승인 |
| M1 | 엔진 CLI 래퍼 | ✅ 2026-12-12 입력 5종 × 4-stem+반주 WAV16, 길이 오차 ≤0.04s, NDJSON·취소(exit 130)·오프라인 모두 통과 |
| M2 | SwiftUI 셸 | ✅ 2026-12-12 드롭 → 큐 → 진행 → 완료, 취소(130)·재시도 |
| M2.7 | 구간 자르기 | ✅ 2026-12-12 원본 미리듣기·듀얼 핸들 구간 선택, 선택 구간만 변환(`--start/--end`) |
| M2.5 | 미리듣기 | ✅ 2026-12-12 실제 파형 + 2-stem 동시 재생·M/S·게인·Reset, A/B 128ms 크로스페이드, 재렌더 0회 |
| M3 | 번들 통합 | ✅ 2026-12-12 이식 가능 CPython+torch+demucs+모델+정적 ffmpeg 동봉(856MB), 번들 파이썬으로 PATH 없이 트림·분리 통과 |
| M4 | 마감 | 설정·i18n·아이콘·서명·GitHub Release |
| M5 | 검증 | 샘플 5개 16-bit PCM 확인, 10분 연속 배치 무실패 |

## 7. 검증 계획

- 입력 5종: mp3 44.1k, wav 48k, m4a, flac, 한글·공백 파일명.
- 출력: `ffprobe`로 16-bit PCM·샘플레이트·길이(원본 ±0.1s) 확인.
- 취소: 2초 내 종료 + 임시 파일 0개.
- 오프라인: 네트워크 차단 후 전체 플로우 통과.
- 성능: 3분 곡 기준 목표 2분 이내(htdemucs, M-series). 실측값은 M1에서 기록.

### 7-1. M1 실측 (2026-12-12, Apple Silicon / demucs는 MPS 자동 선택)

| 프리셋 | shifts | 3분20초 곡 | 실시간 배율 | 피크 RSS |
|---|---|---|---|---|
| Fast | 1 | 26.4s | 7.6× | 2.01 GB |
| Standard | 2 | 49.9s | 4.0× | 2.01 GB |
| High | 4 | 109.6s | 1.8× | 2.47 GB |

- 추정: 3분 곡 Fast ≈24s · Standard ≈45s · High ≈99s / 5분 곡 Fast ≈40s · Standard ≈75s · High ≈165s (모두 목표 2분 이내).
- 출력 샘플레이트는 demucs 내부 44.1 kHz 고정. 48k 입력도 44.1k로 출력되며, `--rate 48000`을 주면 afconvert가 업샘플한다.
- 4-stem 정확도 검증용 5종: mp3 44.1k, wav 48k, m4a(AAC), flac, 한글+공백 파일명 — 전부 vocals/drums/bass/other/instrumental 5파일 생성, 16-bit PCM, 길이 오차 +0.04s 이내.

### 7-2. 다른 맥 검증 (2026-12-12, Parallels macOS 27.2.1 arm64 게스트)

- 환경: `VirtualMac2,1` · 4 vCPU · 8 GB · 개발 도구/Homebrew 없음 · 호스트 공유 폴더 미사용. 앱 856 MB를 HTTP로 전송해 `/Users/sarang/Applications/VocalCut.app`에 단독 배치.
- `codesign --verify --strict` 통과, quarantine xattr 없음. 번들 `ffmpeg 6.0`·`ffprobe`·arm64 CPython 실행.
- 시스템 PATH를 `/usr/bin:/bin:/usr/sbin:/sbin`으로 제한한 3초 톤 + `--start 0.5 --end 2.0` → 출력 2개 각 1.500s, 모델 80 MB 1회 스테이징.
- 실제 목소리 mp3 16.06s: Standard 28.6s(4 vCPU), 앱과 동일 인자(Fast, `vocals=보컬,instrumental=반주`) 14.8s → `목소리 샘플 (보컬).wav`·`(반주).wav`, 둘 다 16.056s `pcm_s16le` 44.1 kHz 2ch.
- 재현 절차: `scripts/vm-smoke/` (engine-smoke · real-sample · app-args).
- 남은 차이: ad-hoc 서명이므로 다른 맥 첫 실행은 우클릭 열기(또는 quarantine 제거) 필요. Developer ID 공증은 M4.

### 7-3. 다른 Mac에서 개발 이어하기 (2026-12-12)

- 소스는 약 1.6 MB(`app/VocalCut`, `engine/run.py`, `pyproject.toml`, `uv.lock`, `scripts/`, `docs/`)뿐이고, 나머지 약 1.8 GB(`.venv` 682 MB · `bundle` 847 MB · `vendor` 86 MB · `build` 157 MB · 모델 80 MB)는 전부 재생성물이다.
- 원샷 준비: `scripts/setup-dev.sh` (의존성 → ffmpeg → 모델 → 엔진 번들), `--install`로 앱 설치까지, `--check`는 상태만 점검.
- 모델은 `scripts/fetch-model.sh`가 demucs 공식 경로(`get_model('htdemucs')` + `HF_HOME`)로 받고 sha256(`d9fa1413…c17576dd`)을 검증한다.
- `engine/uv.lock` 생성(30개 패키지 고정). Intel 전용 제약(torch<2.3)과 충돌하지 않도록 arm64 macOS로 환경 제한을 걸었다.
- `.gitignore`에 `engine/vendor/`, `app/VocalCut.xcodeproj/`, `*.xcresult` 추가. 상세 절차는 `docs/DEV_SETUP.md`.

## 8. 리스크

| 리스크 | 대응 |
|---|---|
| 앱 번들 600~800 MB | 개인용 허용. v0.2에서 demucs.cpp/Core ML 검토 |
| 번들 python·dylib 서명 누락 → 공증 실패 | 모든 Mach-O에 hardened runtime 서명, `codesign --deep` 검증 |
| 긴 곡 MPS 메모리 부족 | 세그먼트 처리, 실패 시 CPU 폴백 |
| 한글·공백·특수문자 경로 | Process args 배열 사용(셸 미경유), 임시 파일 UUID |
| torch 132 MB 다운로드가 느림 | 해소 — wheel·모델을 `~/Downloads`로 확보해 `engine/.venv`에 설치 완료(2026-12-12). 모델은 앱 지원 폴더로 복사해 오프라인 로딩 |
| 배포 시 엔진 번들 크기·서명 | 개인용은 venv 통째로 동봉. 공증은 Developer ID + hardened runtime |
| 모델 라이선스 | Demucs MIT, 가중치 출처·라이선스 README에 명시 |

## 9. 열린 결정

- [ ] 이름: VocalCut vs StemDeck
- [ ] 반주(no_vocals) 기본 저장 여부
- [ ] Intel Mac 지원 여부
- [x] 아이콘: 제공된 macOS 26 라이트 10종 적용(2026-12-12)
- [ ] 한국어를 기본 UI로 할지, 영어 기본 + 한국어 전환으로 할지
