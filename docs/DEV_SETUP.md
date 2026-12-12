# 다른 Mac에서 이어서 개발하기

> 대상: **Apple Silicon Mac**, macOS 14 이상. Intel Mac은 지원하지 않는다(앱과 동일).
> 원칙: **소스 ~1.6 MB만 옮기고, 나머지 ~1.8 GB는 스크립트로 다시 만든다.**

## 1. 무엇이 소스이고 무엇이 산출물인가

| 경로 | 크기 | 성격 | 다른 Mac에서 |
|---|---:|---|---|
| `app/VocalCut/` | 1.4 MB | SwiftUI 소스·리소스 | 복사 |
| `app/project.yml` | 4 KB | XcodeGen 정의(정본) | 복사 |
| `engine/run.py` | 20 KB | 엔진 래퍼(NDJSON) | 복사 |
| `engine/pyproject.toml`, `engine/uv.lock` | 28 KB | 의존성·버전 고정(30개) | 복사 |
| `scripts/`, `docs/`, `AGENTS.local.md` | 90 KB | 빌드·검증·문서 | 복사 |
| `engine/.venv/` | 682 MB | 개발용 가상환경 | **재생성** — `uv sync --frozen` |
| `engine/bundle/` | 847 MB | 앱에 주입되는 엔진 | **재생성** — `make-engine-bundle.sh` |
| `engine/vendor/` | 86 MB | 정적 ffmpeg/ffprobe | **재다운로드** — `fetch-ffmpeg.sh` |
| `build/`, `app/VocalCut.xcodeproj/` | 157 MB | Xcode 산출물 | **재생성** |
| 모델 캐시 | 80 MB | htdemucs 체크포인트 | **재다운로드** — `fetch-model.sh` |

`engine/bundle`을 통째로 복사하지 않는다. ad-hoc 서명·quarantine·생성 시각이 섞여 들어가므로, 새 Mac에서는 항상 다시 만드는 것이 정본이다. (VM 검증에서는 복사본도 동작했지만 예외적인 확인일 뿐이다.)

## 2. 새 Mac 준비물

- Xcode (명령줄 도구 포함) — `xcodebuild -version`이 되어야 한다
- Homebrew
- `uv`, `xcodegen`

```bash
xcode-select --install            # 또는 App Store에서 Xcode
brew install uv xcodegen
```

## 3. 프로젝트 옮기기

아직 git 저장소가 아니므로 `rsync` 예시를 쓴다(저장소가 생기면 `git clone`으로 대체).

```bash
rsync -a \
  --exclude 'engine/.venv' \
  --exclude 'engine/bundle' \
  --exclude 'engine/vendor' \
  --exclude 'build' \
  --exclude 'app/VocalCut.xcodeproj' \
  /path/to/VocalCut/ newmac:~/Documents/Apps/VocalCut/
```

`.agent/`(세션 원장)는 로컬 기록이므로 옮기지 않아도 된다.

## 4. 한 번에 준비

```bash
cd ~/Documents/Apps/VocalCut
scripts/setup-dev.sh            # 의존성 + ffmpeg + 모델 + 엔진 번들
scripts/setup-dev.sh --install  # 위 + Debug 앱 빌드·설치
scripts/setup-dev.sh --check    # 현재 준비 상태만 확인(변경 없음)
```

첫 실행은 네트워크를 쓴다: CPython/휠(~수백 MB), ffmpeg 86 MB, 모델 80 MB. 회선에 따라 **5~20분** 걸릴 수 있다.

수동으로 같은 순서:

1. `cd engine && uv sync --frozen`
2. `scripts/fetch-ffmpeg.sh`
3. `scripts/fetch-model.sh`
4. `scripts/make-engine-bundle.sh`
5. `scripts/install.sh Debug` (또는 `Release`)

## 5. 버전 고정

| 항목 | 고정값 |
|---|---|
| Python | 3.12 (`requires-python >=3.12,<3.13`) |
| 패키지 | `engine/uv.lock` — demucs 4.1.0 · torch 2.15.0 · numpy 2.5.5 |
| 모델 | `adefossez/HTDemucs` · `955717e8.safetensors` · sha256 `d9fa1413…c17576dd` |
| ffmpeg | ffmpeg-static b6.1.1 (arm64 정적, ffmpeg 6.0) |
| 빌드 | Xcode 27.2 확인 · deployment target macOS 14.0 · Swift 5 모드 |
| 앱 | arm64 전용 · ad-hoc 서명 (`CODE_SIGN_IDENTITY=-`) |

`uv.lock`은 arm64 macOS 환경으로 제한돼 있다. Intel 제약(demucs가 x86_64에서 torch<2.3을 요구)과 충돌하지 않게 하기 위한 의도적 설정이다.

## 6. 기계 종속성 점검 결과

- **앱 번들은 다른 Mac에서 단독 동작**: Parallels macOS 27.2.1 arm64 게스트(개발 도구 없음)에서 서명 검증·번들 ffmpeg·트림·실제 목소리 분리까지 통과 (`docs/plans/PLAN_v0.1.md` §7-2).
- `libpython3.12.dylib`의 install name에 `/Users/lee/...` 경로가 남아 있지만, `python3` 실행 파일이 libpython을 동적 링크하지 않아 실행에 영향이 없다(VM에서 확인).
- 런타임에 Homebrew·시스템 Python·네트워크가 필요 없다. 모델은 앱 번들에 동봉되고 첫 실행 시 앱 지원 폴더로 복사된다.
- 모델 해시 검증은 `scripts/fetch-model.sh`가 한다. 체크포인트가 바뀌면 실패하므로, 의도적 변경이면 스크립트의 `EXPECTED_SHA256`을 함께 갱신한다.

## 7. 다음에 할 일

- git 저장소 초기화 + 첫 커밋 (아직 없음) — 소스만 추적하고 위 산출물은 `.gitignore`로 제외
- Developer ID 서명·공증 (M4)
- 호스트에서 실사용 테스트(드래그 → 변환 → 미리듣기)
