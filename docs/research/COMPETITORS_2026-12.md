# 보컬/스템 분리 앱 경쟁 조사 — 2026-12-12

> **변경 1줄**: 경쟁 앱 8종의 기능을 조사해 VocalCut 기능 후보 Top 8을 근거와 함께 정리.
> **영향 3줄**
> - 참조 지점: `README.md` 기능 목록(일부 구버전), `docs/CHANGELOG.md` v0.2.0, `app/VocalCut/App/Models.swift`(스템·포맷 enum)
> - 정본 위치: 이 문서가 경쟁 조사 정본. 기능 확정은 `docs/plans/`에서.
> - 예외 조항: 없음. 서버/계정/구독 의존 기능은 이식 후보에서 제외.
> **[DONE]**: 경쟁 8종 조사 + Top 8 확정(2026-12-12).
> **[NEXT]**: 사용자 선택 → `docs/plans/PLAN_v0.3.md`에 범위 확정.

> 조사일: **2026-12-12**
> 표기: **사실** = 공식 페이지/문서에서 확인, **추측** = 확인된 사실에 기반한 판단, **미확인** = 근거를 찾지 못함.

## 출처

| # | 제품 | URL | 확인 내용 |
|---|---|---|---|
| S1 | UVR6 | https://github.com/Anjok07/ultimatevocalremovergui | README — Windows 전용, 기능 목록 |
| S2 | UVR6 기능 문서 | https://github.com/Anjok07/ultimatevocalremovergui/blob/master/docs/FEATURES.md | 모델·앙상블·Practice·Export Mix·CLI |
| S3 | UVR5 | https://github.com/Anjok07/ultimatevocalremovergui/tree/uvr5 | macOS 지원·배치(추가 확인 필요) |
| S4 | StemRoller | https://www.stemroller.com/ · https://github.com/stemrollerapp/stemroller | YouTube 검색·4스템·무료 |
| S5 | Moises 기능 | https://moises.ai/features/ · https://moises.ai/features/stem-separation/ | 비디오 입력·모델 선택·27스템·믹스 export |
| S6 | Logic Pro Stem Splitter | https://support.apple.com/guide/logicpro/extract-vocal-instrumental-stems-stem-lgcp61bae908/mac | 스템 종류·M1+·리전 단위 |
| S7 | iZotope RX 12 | https://www.izotope.com/en/products/rx/features/music-rebalance.html · https://www.izotope.com/en/products/rx.html | Music Rebalance·Stems View·배치 |
| S8 | RipX DAW | https://hitnmix.com/ · https://hitnmix.com/ripx-daw/ | 노트 단위 편집·스템 분리 |
| S9 | Audacity OpenVINO | https://github.com/intel/openvino-plugins-ai-audacity · https://www.audacityteam.org/download/openvino/ | Demucs v4 4스템·로컬 |
| S10 | Serato Stems | https://support.serato.com/hc/en-us/articles/5700968326927-Stems-Overview · https://support.serato.com/hc/en-us/articles/5700921209615-Using-Stems | 실시간 4파트·Stems FX·사전 준비 |
| S11 | djay Pro Neural Mix | https://help.algoriddim.com/user-manual/djay-pro-mac/performance-tools/stems | 실시간 4파트·PRO 구독·Apple silicon 최대 품질 |
| S12 | Demucs README + 로컬 CLI | https://github.com/facebookresearch/demucs · `engine/.venv/bin/python -m demucs --help` | 6소스 모델·`--two-stems`·flac/mp3·배치 |
| S10 | LALAL.AI | https://www.lalal.ai/ · https://www.lalal.ai/stem-splitter/ · https://www.lalal.ai/desktop-app/ | 온라인·10스템·배치·데스크톱 |
| S11 | Serato Stems | (추가 확인) | — |
| S12 | djay Pro Neural Mix | (추가 확인) | — |
| S13 | Demucs CLI | https://github.com/facebookresearch/demucs | CLI 옵션 |

## 1. 조사 요약

- **결론(추측)**: macOS·완전 오프라인·계정 없음·4스템을 동시에 만족하는 경쟁 앱은 사실상 Logic Pro(DAW)와 UVR5뿐이다. VocalCut의 차별점은 "가벼운 단일 목적 앱 + 오프라인 + 계정 없음"이며, 기능 경쟁력은 **결과물 후처리(믹스·포맷·이름)**와 **반복 작업 편의(알림·이력·프리셋)**에서 나온다.
- **UVR6는 2026-12 현재 Windows 전용**이고 Mac 버전은 "곧"이라고만 표기되어 있다(사실, S1). macOS 네이티브라는 점 자체가 아직 유효한 차별점이다.
- **Moises/LALAL.AI는 클라우드·계정·구독**이 전제라서 기능은 풍부하지만 이식 대상이 아니다(사실, S5·S10).
- **Logic/RX/RipX는 DAW·편집기급**이라 분리 자체보다 편집·후처리가 강점이다. 개인용 앱이 전부 따라갈 필요는 없고, "분리 후 바로 듣고 내보내는" 흐름만 가져오면 된다(추측).

## 2. 제품별 기능 표

### 2.1 Ultimate Vocal Remover (UVR) GUI

- **사실(S1·S2)**: 무료·오픈소스. UVR6는 Windows 10/11 전용, Mac 버전은 "follows shortly", Linux는 그 이후. UVR5.6은 Windows/Mac/Linux 배포.
- **사실(S2)**: VR·MDX-Net·MDX23C·BS-Roformer·Mel-Band Roformer·SCNet·Bandit·Demucs 모델. Download Center에서 모델 검색·다운로드, 파일/Hugging Face 링크로 직접 설치. 앙상블 + 모델 가중치.
- **사실(S2)**: 결과 플레이어에서 스템별 파형·mute/solo/pan/volume, **Export Mix**(들리는 그대로 믹스 저장). Practice 바에서 **±12반음 피치**와 구간 반복. 오디오 도구 14종(Time Stretch, Matchering, Audio to MIDI 등).
- **사실(S2)**: GPU(NVIDIA GTX 900~RTX 50, AMD RX 7000/9000, DirectML), 메모리 부족 시 CPU 폴백. `UVR_CLI.exe`로 Separation/Ensemble 자동화(Windows).
- **사실(S2)**: 테마 12종, 글꼴 7종·크기 5단계, 스크린리더·키보드 접근성, 영어/스페인어/프랑스어.
- **미확인**: 완료 알림, 최근 작업/세션 복원, 폴더 감시, 곡별 프리셋 override, 동영상 입력, 출력 이름 규칙.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 다중 모델 분리 + 앙상블, 모델 다운로드, 결과 믹서/Export Mix, Practice(피치·구간 반복), GPU, CLI |
| ② VocalCut에 없는 기능 | 모델 선택·추가(Download Center), 앙상블/가중치, Export Mix, 피치 시프트, 구간 반복, CLI, 테마/접근성 |
| ③ 이식 가능 | 모델 선택 UI, Export Mix, 구간 반복, 피치(미리듣기 한정), 완료 후 결과 믹서 |
| ④ 이식 난이도 | 모델 선택 **큼**(엔진 구조), Export Mix **작음**, 구간 반복 **작음**, 피치 **중간**(AVAudioEngine/ffmpeg) |

### 2.2 StemRoller

- **사실(S4)**: 무료·오픈소스, Demucs 기반. **YouTube에서 곡을 검색해 다운로드한 뒤** 4스템(보컬·드럼·베이스·기타)과 자동 생성 반주를 만든다. Mac/Windows 빌드, Windows CUDA 빌드 별도.
- **사실(S4)**: 곡 제목을 입력하고 결과의 Split을 누르는 단일 클릭 흐름, 여러 곡 큐 처리.
- **추측**: 입력 획득이 YouTube에 의존하므로 **오프라인 앱이 아니다**. 저작권상 개인 사용 외 배포·상업 이용은 위험.
- **미확인**: 모델 선택, 미리듣기, 완료 알림, 세션 복원, 출력 포맷 선택.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | YouTube 검색→다운로드→Demucs 4스템+반주, 무료, 큐 |
| ② VocalCut에 없는 기능 | URL/유튜브 입력, 4스템+반주 자동 생성, 큐 일괄 |
| ③ 이식 가능 | 4스템+반주 동시 출력(이미 4스템 선택이 있으면 부분), 큐 UX |
| ④ 이식 난이도 | 4스템+반주 **작음**, URL 입력 **중간**(yt-dlp 동봉·약관 문제), 유튜브 검색 **큼**(온라인 의존, 이식 제외) |

### 2.3 Moises (데스크톱/웹)

- **사실(S5)**: 웹·데스크톱·iOS·Android. **오디오 또는 비디오** 업로드(MP3·WAV·FLAC·AIFF·MP4·MOV·WMA). Standard/Hi-Fi **모델 선택**, 27가지 스템 유형, 스템별 또는 **풀 믹스 export**(MP3·WAV·FLAC·M4A·OGG).
- **사실(S5)**: 키·코드 감지, 보컬 리무버, 스템 생성, 타임라인 편집/편곡, 보이스 모델, 멀티트랙 녹음.
- **추측**: 분리는 클라우드 처리이며 계정·구독(Hi-Fi는 Pro)이 필요하다. 데스크톱 앱도 로그인 전제.
- **미확인**: 오프라인 분리, 배치, 완료 알림, 세션 복원(프로젝트 라이브러리는 계정 기반).

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 클라우드 스템 분리, 27스템, 모델 선택, 비디오 입력, 키/코드, 믹스 export, 연습 도구 |
| ② VocalCut에 없는 기능 | 비디오 입력, 모델 선택, 27스템, 키/코드 감지, 풀 믹스 export, 타임라인 편곡 |
| ③ 이식 가능 | 비디오 입력, 모델 선택(경량 2모델), 풀 믹스 export, 키/코드 감지(오프라인 라이브러리 필요) |
| ④ 이식 난이도 | 비디오 입력 **중간**, 모델 선택 **큼**, 믹스 export **작음**, 키/코드 **큼**(외부 모델) |

### 2.4 LALAL.AI

- **사실(S10)**: 온라인 스템 분리 서비스. 보컬/반주, 스템 스플리터(보컬·반주·드럼·베이스·기타·신스·현/관악), 보이스 클리너, 에코/리버브 제거, 리드/백 보컬 분리. Windows/macOS/Linux 데스크톱 앱, iOS/Android, VST, API/SDK.
- **사실(S10)**: **오디오·비디오 파일 배치 처리**, WAV/FLAC/MP3 등, 원본과 같은 포맷 export, 무손실 품질. 데스크톱 앱은 배치 업로드·미리듣기·파일 정리.
- **추측**: 데스크톱 앱 파일명이 `..._online.exe`이고 "Local Processing SDK"를 별도 판매하므로 **일반 데스크톱 앱은 서버 처리**다. 계정·크레딧 필요.
- **미확인**: 완료 알림, 세션 복원, 모델 선택, 피치/템포(제품 페이지 추가 확인 필요).

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 고품질 클라우드 분리, 7~10스템, 비디오 입력, 배치, 데스크톱 앱, VST |
| ② VocalCut에 없는 기능 | 비디오 입력, 다스템(신스·현/관악·리드/백), 배치 업로드, VST |
| ③ 이식 가능 | 비디오 입력, 배치(이미 큐가 있음), 원본 포맷 유지 export |
| ④ 이식 난이도 | 비디오 입력 **중간**, 원본 포맷 유지 **중간**(포맷별 인코더), VST **큼**(범위 밖) |

### 2.5 Logic Pro Stem Splitter

- **사실(S6)**: Logic Pro 11+의 Stem Splitter. 보컬·드럼·베이스·기타·피아노·기타 악기 스템, 드럼은 킥/스네어/톰/하이햇/심벌까지 개별 추출. 프리셋 + 커스텀 서브믹스. **M1 이상 Apple Silicon 전용**.
- **사실(S6)**: **한 번에 선택한 오디오 리전 1개**만 처리. 결과는 summing stack, 원본 리전은 mute. 키 커맨드로 프리셋 적용 가능(기본 미할당).
- **사실(S6)**: 프로젝트 저장·자동 저장, 사이클/루프, Flex Pitch/Time, 바운스/Export 등 DAW 기능 전체.
- **미확인**: 완료 알림, 배치, 모델 선택(없음으로 추정), 동영상 입력(무비 import는 있으나 Stem Splitter 대상은 오디오 리전).

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | DAW 내장 분리, 6+스템·드럼 세부 스템, 프리셋/서브믹스, 프로젝트 저장 |
| ② VocalCut에 없는 기능 | 드럼 세부 스템, 서브믹스 프리셋, 프로젝트 저장/복원, 키 커맨드 |
| ③ 이식 가능 | 스템 프리셋(보컬+반주, 4스템, 드럼 세부), 결과를 프로젝트로 저장, 단축키 |
| ④ 이식 난이도 | 프리셋 **작음**, 세션 저장 **중간**, 드럼 세부 스템 **큼**(모델 의존) |

### 2.6 iZotope RX 12 Music Rebalance

- **사실(S7)**: RX 12에 **리빌드된 Music Rebalance**와 **Stems View**. 보컬·베이스·드럼 등 스템을 시각적으로 분리해 RX 도구를 스템별로 적용. Standalone + AAX/AU/VST3/ARA.
- **사실(S7)**: 배치 처리, 스펙트럼 편집, 50+ 복원 모듈, macOS/Windows. 영구 라이선스(구독 아님).
- **미확인**: GPU 가속, 완료 알림, 모델 선택(없음으로 추정), 동영상 입력, 피치/템포(Time & Pitch 모듈은 별도 존재).
- **추측**: 분리 품질은 전문가용이지만 가격이 높고 UI가 복잡해 "개인용 드래그앤드롭 앱"과는 지향이 다르다.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 전문가용 스템 분리+복원, Stems View, 배치, DAW 플러그인 |
| ② VocalCut에 없는 기능 | 스템별 후처리(복원·노이즈), 배치, 플러그인, 스펙트럼 편집 |
| ③ 이식 가능 | 배치 처리, 스템별 볼륨/뮤트(이미 있음), 결과 리네임 규칙 |
| ④ 이식 난이도 | 배치 **작음**(큐 있음), 후처리 **큼**(범위 밖) |

### 2.7 RipX DAW / Hit'n'Mix

- **사실(S8)**: 스템 분리를 넘어 **노트 단위**로 오디오를 분해해 MIDI처럼 편집. RipX DAW 9는 노트 감지·추출·FX 개선. 유료($99부터), 21일 체험.
- **추측**: DAW형 앱이라 학습 곡선이 크고, "곡 넣고 스템 받기" 단일 목적과는 거리가 있다.
- **미확인**: 배치, 완료 알림, 모델 선택, 동영상 입력, macOS 요구 사항.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 노트 단위 오디오 편집, 스템 분리, 리믹스/멜로디 추출 |
| ② VocalCut에 없는 기능 | 노트 편집, MIDI export, FX, 리믹스 |
| ③ 이식 가능 | 스템 solo/mute(이미 있음), MIDI export는 범위 밖 |
| ④ 이식 난이도 | **큼** — 별도 제품 영역 |

### 2.8 Audacity + OpenVINO AI 플러그인

- **사실(S9)**: Intel OpenVINO AI 플러그인의 **Music Separation**이 Demucs v4로 드럼·베이스·보컬·기타 4스템 분리. 100% 로컬, CPU/GPU/NPU 가속. 모델은 HTDemucs v4, FT 변형, 6-stem 변형이 Hugging Face에 존재.
- **사실(S9)**: 최신 Audacity와 아직 호환되지 않는다는 경고가 다운로드 페이지에 있음. 빌드 안내는 Windows/Linux 중심(macOS 배포 여부 미확인).
- **사실(S9)**: Audacity는 FFmpeg로 동영상에서 오디오 추출 가능, 매크로/배치 기능.
- **미확인**: macOS용 OpenVINO 플러그인 배포, 매크로에서 Music Separation 실행 가능 여부.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 무료 편집기 + 로컬 Demucs 4스템, 동영상 오디오 추출, 매크로 |
| ② VocalCut에 없는 기능 | 동영상 입력, 6-stem 모델, 매크로/배치 |
| ③ 이식 가능 | 동영상 입력, 6-stem 옵션(모델 추가), 배치 |
| ④ 이식 난이도 | 동영상 **중간**, 6-stem **중간**(Demucs 6s 모델), 배치 **작음** |

### 2.9 Serato Stems · djay Pro Neural Mix (DJ 실시간)

- **사실(S10)**: Serato Stems는 재생 중인 트랙을 **보컬·베이스·멜로디·드럼** 4파트로 실시간 분리한다. 트랙을 미리 준비해 두면 로드 직후 지연을 줄일 수 있고, 스템 기반 FX도 제공한다. Serato DJ Pro의 유료 기능이다.
- **사실(S11)**: djay Pro의 Neural Mix도 보컬·드럼·베이스·하모닉 4파트를 실시간 분리한다. **PRO 구독**이 필요하고, Apple silicon에서 최대 품질로 동작하며, Apple Music·Spotify 트랙에는 쓸 수 없다.
- **추측**: 두 제품의 핵심 가치는 "분리 파일 생성"이 아니라 **재생 중 즉시 solo/mute·리믹스**다. 저지연 분리 모델과 실시간 오디오 그래프가 필요해 VocalCut의 오프라인 배치 구조와 목적이 다르다.
- **미확인**: 두 앱의 스템 파일 내보내기 유무·포맷.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 재생 중 실시간 4스템 분리, solo/mute, 스템 FX |
| ② VocalCut에 없는 기능 | 실시간 분리, 스템 FX, DJ 믹싱 |
| ③ 이식 가능 | 스템 solo/mute(이미 있음), 빠른 A/B 전환 UX |
| ④ 이식 난이도 | **매우 큼** — 실시간 모델·오디오 그래프가 필요한 별도 제품 영역 |

### 2.10 Demucs CLI (엔진 참조 구현)

- **사실(S12, 로컬 CLI 확인)**: `--two-stems`로 2스템, `--shifts`·`--segment`·`--overlap`으로 품질/속도 조절, `--flac`·`--mp3`·`--mp3-bitrate`, `--filename`, 여러 트랙 배치 처리(`-j`)를 지원한다.
- **사실(S12)**: 6소스 모델 `htdemucs_6s`(드럼·베이스·보컬·기타·피아노·기타)가 저장소에 포함되어 있다.
- **사실(현재 코드)**: VocalCut 엔진은 `htdemucs` + 기본 2스템, 프리셋(`--shifts 1/2/4`), wav/flac/alac/aac, 샘플레이트, 자르기, 이름 패턴을 이미 래핑한다. mp3 출력은 지원하지 않는다.
- **미확인**: `htdemucs_6s`의 실제 분리 품질과 2스템 대비 처리 시간.

| 항목 | 내용 |
|---|---|
| ① 핵심 기능 | 로컬 배치 분리 CLI, 모델·품질·포맷 선택 |
| ② VocalCut에 없는 기능 | 6소스 모델, 모델 선택, mp3, 앙상블 |
| ③ 이식 가능 | 6스템, 모델 선택, mp3 |
| ④ 이식 난이도 | 엔진 인자 **작음**, 모델 번들·UI **중간~큼** |

## 3. 기능 후보 Top 8

우선순위 = 개인용 데일리 가치 ÷ 구현 비용. "현재"는 v0.2.1 코드 기준.

| # | 후보 | 근거 | 현재 | 가치 | 난이도 | 판단 |
|---:|---|---|---|---|---|---|
| 1 | **완료 알림 + Dock 진행률** | UVR/StemRoller의 배치 처리 UX(S1·S4) | 앱 안 진행률만 있음 | 중간 | 작음 | **1순위** — 긴 작업을 다른 일 하며 기다릴 때 필요 |
| 2 | **동영상 입력(mp4/mov/mkv)** | Audacity FFmpeg 추출(S9), ffmpeg 번들 완비 | 오디오 확장자만 허용 | 중간 | 작음 | **1순위** — 번들 ffmpeg로 바로 가능, 입력 범위 확대 |
| 3 | **MP3 출력 + 메타데이터 유지** | Demucs `--mp3`(S12), UVR 포맷 선택(S2) | wav/flac/alac/aac만, 태그 없음 | 중간 | 작음 | **1순위** — 공유·휴대용 파일이 필요할 때 |
| 4 | **스템 믹스 내보내기(게인·M/S 적용 단일 파일)** | UVR Export Mix(S2), Moises 믹서(S5) | 미리듣기에만 믹서 존재 | 중간 | 중간 | 2순위 — 연습용 반주/보컬 볼륨 맞춘 파일 제작 |
| 5 | **6스템 분리(기타·피아노 추가)** | Demucs `htdemucs_6s`(S12), Audacity 6-stem(S9) | 2스템 UI, `Stem` enum에 drums/bass/other만 | 중간~높음 | 중간~큼 | 2순위 — 리믹스 가치 크지만 모델·UI·파일명 규칙 확장 필요 |
| 6 | **미리보기 개선(파형 확대·구간 반복 저장)** | Serato/djay 즉시 전환 UX(S10·S11), 현재 루프 | 루프·스템 전환은 있음, 확대·구간 저장 없음 | 중간 | 작음~중간 | 2순위 — 자르기 정밀도와 청취 편의 |
| 7 | **최근 작업 이력 + 결과 다시 열기** | Moises 라이브러리(S5), 배치 앱의 재작업 흐름 | 앱 재실행 시 큐·결과 초기화 | 중간 | 작음~중간 | 2순위 — 같은 곡 재분리·재청취 비용 절감 |
| 8 | **모델 선택·앙상블(ft/6s)** | UVR 앙상블·모델 선택(S2), Demucs 모델(S12) | `htdemucs` 고정 | 중간 | 큼 | 3순위 — 번들 크기·다운로드·처리 시간 비용이 큼 |

**이미 있는 것(중복 제안 방지)**: 다중 파일·폴더 재귀 드롭(최대 200), 출력 폴더 설정, wav/flac/alac/aac·샘플레이트, 구간 자르기, 미리듣기 믹서, Finder에서 보기, 중복 큐 방지.

**이식 제외(범위 밖)**: 실시간 DJ 분리(S10·S11), 클라우드/계정/구독(Moises·LALAL.AI), 스트리밍 연동, MIDI export·노트 편집(RipX), DAW 연동.

**추천 묶음(v0.3)**: 1+2+3은 모두 작은 비용으로 체감이 크다. 그다음 4(믹스 내보내기) 또는 5(6스템) 중 하나를 사용자 선택으로 확정한다. 8은 모델 번들 전략이 정해질 때까지 보류.
