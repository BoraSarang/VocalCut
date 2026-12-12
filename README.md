<p align="center">
  <img src="docs/assets/icon.png" width="128" alt="VocalCut icon">
</p>

<h1 align="center">VocalCut</h1>

<p align="center">
  <strong>Local, offline vocal / instrumental separation for macOS.</strong><br>
  Drag in a song, get clean stems out. No uploads, no accounts, no cloud.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B%20%C2%B7%20Apple%20Silicon-000000">
  <img alt="UI" src="https://img.shields.io/badge/UI-SwiftUI-D64A20">
  <img alt="Engine" src="https://img.shields.io/badge/engine-Demucs%204.1.0-4B5563">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-2EA44F">
</p>

**English** | [한국어](#한국어)

---

VocalCut is a small native macOS app that splits an audio file into **vocals** and **instrumental** tracks using [Demucs](https://github.com/adefossez/demucs) (`htdemucs`, two-stem mode). Everything runs on your Mac — the app bundles its own Python runtime, PyTorch, the model checkpoint, and static ffmpeg, so there is nothing else to install and no network access at runtime.

## Features

- **Drag & drop** — drop one or more audio files and they queue up automatically.
- **Trim before separating** — preview the original, set start/end on a real waveform, and process only that section.
- **Three quality presets** — Fast / Standard / High mapped to Demucs `--shifts 1/2/4`.
- **Preview mixer** — listen to vocals and instrumental together, with per-track gain, mute/solo, and an A/B crossfade against the original.
- **Clean output names** — `Song (Vocals).wav`, saved flat in `~/Music/VocalCut`, never overwritten (collisions get ` (2)`). Instrumental output is opt-in in Settings.
- **Fully offline** — the 80 MB model ships inside the app and is staged to Application Support on first run.
- **Native SwiftUI** — light "warm paper" design, Korean and English UI following the system language.

| Input | Output |
|---|---|
| mp3, wav, m4a, flac, … | 44.1 kHz / 16-bit / stereo WAV |

## Requirements

- Apple Silicon Mac (arm64). **Intel Macs are not supported.**
- macOS 14 Sonoma or later.

## Install

> A signed, notarized release is not published yet. For now, build from source — it takes one command after the prerequisites.

### Build from source

Prerequisites: Xcode (with command line tools), Homebrew, `uv`, and `xcodegen`.

```bash
xcode-select --install          # if Xcode is not installed yet
brew install uv xcodegen

git clone https://github.com/BoraSarang/VocalCut.git
cd VocalCut
scripts/setup-dev.sh --install
```

`setup-dev.sh` prepares Python 3.12 + pinned dependencies, downloads static ffmpeg and the model, regenerates the engine bundle, then builds and installs **Debug** to `~/Applications/VocalCut.app`.

For a Release build:

```bash
scripts/setup-dev.sh
scripts/install.sh Release
```

To inspect the current state without changing anything:

```bash
scripts/setup-dev.sh --check
```

The first setup needs network access (Python/wheels, ffmpeg 86 MB, model 80 MB) and can take 5–20 minutes depending on your connection. After that the app runs offline.

## Usage

1. Launch `~/Applications/VocalCut.app`.
2. Drag an audio file onto the window.
3. Optional: click **Trim** on the queued row, choose a section, and apply.
4. Click **Start** in the queue header.
5. When it finishes, preview the result in the mixer or reveal the files in Finder.

Output defaults to `~/Music/VocalCut`. The original file is never modified.

### Performance reference

| Machine | Track | Fast | Standard | High |
|---|---|---|---|---|
| Dev Mac (M-series) | 3 min 20 s song | 26.4 s | 49.9 s | 109.6 s |
| 4-vCPU macOS VM | 16 s voice sample | 14.8 s | 28.6 s | — |

PyTorch uses Apple Silicon GPU (MPS) automatically when available.

## How it works

```
SwiftUI app ──NDJSON over stdout──▶ engine/run.py ──▶ ffmpeg (decode / trim)
                                           │
                                           ├─▶ demucs.separate (htdemucs, 2 stems)
                                           └─▶ WAV files on disk
```

- The engine is a Python wrapper (`engine/run.py`) that invokes `python -m demucs.separate` once per file and reports progress as NDJSON events (`done`, `error`, `finished`).
- Audio is decoded and trimmed by a bundled static ffmpeg; separation runs on 44.1 kHz stereo WAV.
- The model (`adefossez/HTDemucs`, `955717e8.safetensors`) is fetched once at setup time and pinned by SHA-256 in `scripts/fetch-model.sh`.

## Project layout

```
app/                 SwiftUI app (XcodeGen project definition in app/project.yml)
engine/              run.py, pinned deps (uv.lock), generated bundle (gitignored)
scripts/             setup, fetch, bundle, install, VM smoke tests
docs/                plan, development setup, mockups
```

See [`docs/DEV_SETUP.md`](docs/DEV_SETUP.md) for moving the project to another Mac and [`docs/plans/PLAN_v0.1.md`](docs/plans/PLAN_v0.1.md) for the milestone plan.

## Limitations

- Vocals are written by default; the instrumental stem is opt-in (Settings → Output). 4-stem output is not in the UI yet.
- Builds are ad-hoc signed until Developer ID signing and notarization land (M4). A downloaded build may need **right-click → Open** the first time.
- The app is intentionally personal-use: no accounts, no telemetry, no cloud.

## Third-party

- [Demucs](https://github.com/adefossez/demucs) 4.1.0 — MIT, model weights from `adefossez/HTDemucs`
- [PyTorch](https://pytorch.org) 2.15.0 — BSD-3-Clause
- [ffmpeg-static](https://github.com/eugeneware/ffmpeg-static) b6.1.1 — LGPL (static ffmpeg/ffprobe)
- [Hugging Face Hub](https://github.com/huggingface/huggingface_hub) — Apache-2.0
- [NumPy](https://numpy.org) — BSD-3-Clause

## License

[MIT](LICENSE) © 2026 BoraSarang

---

## 한국어

**VocalCut**은 macOS용 **로컬 보컬/반주 분리** 앱입니다. 오디오 파일을 끌어다 놓으면 [Demucs](https://github.com/adefossez/demucs) `htdemucs`로 **보컬**과 **반주**를 나눠 WAV로 저장합니다. 앱 안에 Python 런타임·PyTorch·모델·정적 ffmpeg가 모두 들어 있어, 실행할 때 네트워크가 필요 없습니다.

### 주요 기능

- 드래그 앤 드롭으로 여러 파일 큐에 추가
- 실제 파형에서 시작/끝을 정해 **그 구간만** 분리
- Fast / Standard / High 프리셋 (`--shifts 1/2/4`)
- 보컬·반주 동시 재생 미리듣기 — 트랙별 게인, M/S, 원곡과 A/B 크로스페이드
- `원본 (보컬).wav`로 `~/Music/VocalCut`에 저장, 덮어쓰지 않음 — 반주 저장은 설정에서 켜는 옵션
- 한국어·영어 UI (시스템 언어를 따름), 라이트 모드 고정

### 요구 사항

- **Apple Silicon(arm64) Mac** — Intel Mac 미지원
- macOS 14 Sonoma 이상

### 빌드

Xcode, Homebrew, `uv`, `xcodegen`이 필요합니다.

```bash
brew install uv xcodegen
git clone https://github.com/BoraSarang/VocalCut.git
cd VocalCut
scripts/setup-dev.sh --install   # Debug 앱을 ~/Applications에 설치
```

Release 빌드는 `scripts/setup-dev.sh` 후 `scripts/install.sh Release`를 실행합니다. 최초 준비에만 네트워크를 사용하며(휠·ffmpeg 86 MB·모델 80 MB), 이후 앱은 오프라인으로 동작합니다.

### 사용

앱 실행 → 오디오 드롭 → (선택) 행의 **자르기**로 구간 지정 → 큐 헤더의 **변환 시작** → 완료 후 미리듣기/폴더 열기.

### 문서

- [`docs/DEV_SETUP.md`](docs/DEV_SETUP.md) — 다른 Mac에서 이어서 개발하기
- [`docs/plans/PLAN_v0.1.md`](docs/plans/PLAN_v0.1.md) — 마일스톤과 검증 기록

### 라이선스

[MIT](LICENSE) © 2026 BoraSarang
