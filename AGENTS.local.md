# AGENTS.local.md — VocalCut
> 위치: /Users/lee/Documents/Apps/VocalCut/AGENTS.local.md
> 이 파일은 프로젝트 특화 규칙만 기록. 공통 가이드는 전역 라우터(`~/.config/opencode/AGENTS.md`)를 따른다.

## 1. 프로젝트 정보
- **프로젝트명**: **VocalCut** (가칭 — 최종 확정 전, 후보 `StemDeck`)
- **한 줄**: 오디오를 끌어다 놓으면 목소리만(또는 반주만) 뽑아 주는 **맥 로컬** 앱
- **플랫폼**: macos · macOS 14 Sonoma+ · Apple Silicon(arm64) 우선
- **기술 스택**: SwiftUI 단일 윈도우 + demucs 4.1.0 + torch 2.15 + Python 3.12(uv로 버전 고정)
- **선정 이유**: ffmpeg 필터 3종은 배경음이 남아 실패. Demucs(htdemucs, `--two-stems=vocals`)만 결과가 깨끗했으므로 그 경로를 앱에 고정한다. 서버·업로드 없이 맥 안에서만 동작.
- **design_profile**: **custom — warm paper** (아이보리 캔버스 + 잉크 블랙 + 시그널 오렌지 `#D64A20`, New York serif 강조. dynamic color 미사용, 시스템 UI는 native 유지)
- **작업 모드 기본값**: 정식
- **세션 모드**: 파일 모드 (bd 없음 → `.agent/SESSION.md` + `journal/`)
- **bundleId**: `com.borasarang.vocalcut`
- **설치 위치**: `~/Applications/VocalCut.app` (홈 앱. `/Applications`·DerivedData 경로 실행 금지. `scripts/install.sh [Debug|Release]`로 빌드·설치)
- **제품 성격**: **개인용 재사용 도구**. 계정·구독·클라우드 없음, 네트워크 요청 없음. 배포는 **GitHub Releases 직접 배포만**(Developer ID 서명 + 공증), **모든 앱 스토어 배포 금지**(전역 HARD).
- **정본 계획**: `docs/plans/PLAN_v0.1.md`

## 2. 구조
```
VocalCut/
├─ docs/plans/     계획서
├─ docs/mockups/   단일 HTML 목업
└─ (M2부터) app/   Xcode 프로젝트
```
- 엔진 래퍼는 `engine/run.py`(NDJSON 이벤트) + 앱 번들 `Contents/Resources/engine/`에 동봉.
- 임시 파일: `~/Library/Caches/VocalCut/tmp/`, 모델: `~/Library/Application Support/VocalCut/models/`.
