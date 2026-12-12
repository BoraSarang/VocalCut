# Changelog

## Unreleased

- 타이틀바 브랜드를 본문 여백(28pt)에 정렬 — 숨김 타이틀바에서 신호등 아래로 내려온 브랜드가 78pt 인셋 때문에 본문보다 안쪽에서 시작하던 문제 (#1)

## v0.2.0 — 2026-12-12

첫 공개 릴리스. 개인용 macOS 앱으로, 소스와 문서를 함께 공개한다.

- Demucs 4.1.0(`htdemucs`) 기반 보컬/반주 분리, 전부 로컬·오프라인
- 자기완결 번들: CPython 3.12, PyTorch, 모델(80 MB), 정적 ffmpeg 6.0
- SwiftUI 4화면(큐 · 결과 · 미리보기 · 설정), warm paper 디자인
- 실제 파형 위 자르기, Fast/Standard/High 프리셋(`--shifts 1/2/4`)
- 보컬·반주 미리듣기 믹서(게인·M/S·원곡 A/B)
- 원본 이름 기반 출력(`원본 (보컬).wav`), 충돌 시 ` (2)`, 하위 폴더 없음
- **보컬만 기본 저장** — 반주 저장은 설정에서 켜는 옵션. v0.1 설정은 자동 마이그레이션
- 다른 맥 재현: `setup-dev.sh`, `fetch-model.sh`(SHA-256 검증), `uv.lock`, `docs/DEV_SETUP.md`
- 커밋 전 리뷰 수정: 전부 실패/취소된 큐가 큐 화면에 고착되던 종료 조건

알려진 제한: ad-hoc 서명(첫 실행 시 우클릭 → 열기), Intel Mac 미지원, Developer ID 공증은 M4.
