# VM 스모크 테스트

개발 맥이 아닌 **깨끗한 macOS(arm64)** 에서 앱 파일 하나만으로 동작하는지 확인하는 절차.
2026-12-12 Parallels macOS 27.2.1 게스트에서 실제로 통과한 스크립트를 보존한 것이다.

## 전제

- 게스트에 `VocalCut.app`이 설치되어 있고, 사용자 계정(예: `sarang`)으로 실행 가능
- 호스트에서 게스트로 파일을 전송할 HTTP 서버(공유 폴더 미사용)
- 스크립트 안의 `APP`, `WORK`, `HOST_IP`, 사용자명은 환경에 맞게 수정

## 순서

1. 게스트에 앱 전송 — 호스트에서 `tar` + `python3 -m http.server 8765`, 게스트에서 `curl | tar`
2. `engine-smoke.sh` — 서명·quarantine·번들 ffmpeg/ffprobe·PATH 제한·트림 분리(3초 톤)
3. `real-sample.sh` — 실제 목소리 mp3 를 표준 프리셋으로 분리, 길이 검사
4. `app-args.sh` — 앱과 동일 인자(한국어 라벨)로 실행해 `(보컬)`/`(반주)` 파일명·포맷 확인

## 통과 기준

- `codesign --verify --strict` 통과, quarantine xattr 없음
- `{"type": "done"}` + `{"type": "finished", "ok": 1, "failed": 0}`
- 출력 길이 = 트림 구간 또는 원본 길이
- `pcm_s16le` 44.1kHz 2ch 16-bit, 한글 파일명 유지
- 모델이 `~/Library/Application Support/VocalCut/models` 로 1회 스테이징
