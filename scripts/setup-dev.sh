#!/bin/bash
# Prepare a fresh Apple Silicon Mac for VocalCut development.
# Usage: scripts/setup-dev.sh [--install] [--check]
#   (no args)  Python deps -> static ffmpeg -> model -> engine bundle
#   --install  also build and install the app (Debug, ~/Applications/VocalCut.app)
#   --check    verify tools, model, ffmpeg and bundle without changing anything
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL=0
CHECK=0

usage() {
    sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'
}

for arg in "$@"; do
    case "$arg" in
        --install) INSTALL=1 ;;
        --check) CHECK=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "알 수 없는 인자: $arg" >&2; usage >&2; exit 2 ;;
    esac
done

fail() { echo "오류: $*" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "macOS 전용 스크립트입니다"
[ "$(uname -m)" = "arm64" ] || fail "Apple Silicon(arm64) 전용입니다 — Intel Mac은 지원하지 않습니다"
command -v uv >/dev/null 2>&1 || fail "uv가 필요합니다: brew install uv"
command -v xcodebuild >/dev/null 2>&1 || fail "Xcode가 필요합니다 (xcode-select --install 또는 App Store)"
command -v xcodegen >/dev/null 2>&1 || fail "xcodegen이 필요합니다: brew install xcodegen"

MODELS="${VOCALCUT_MODELS_DIR:-$HOME/Library/Application Support/VocalCut/models}"
CHECKPOINT="$(find "$MODELS/hub/models--adefossez--HTDemucs/snapshots" \
    -type f -name "955717e8.safetensors" 2>/dev/null | head -1 || true)"

if [ "$CHECK" = "1" ]; then
    echo "macOS $(sw_vers -productVersion) / $(uname -m)"
    xcodebuild -version | head -1
    echo "uv: $(uv --version)"
    echo "xcodegen: $(xcodegen --version)"
    if [ -x "$ROOT/engine/.venv/bin/python" ]; then
        echo "venv: $("$ROOT/engine/.venv/bin/python" -V 2>&1)"
    else
        echo "venv: 없음 (uv sync 필요)"
    fi
    if [ -x "$ROOT/engine/vendor/ffmpeg/ffmpeg" ]; then
        echo "ffmpeg: $("$ROOT/engine/vendor/ffmpeg/ffmpeg" -version | head -1)"
    else
        echo "ffmpeg: 없음 (scripts/fetch-ffmpeg.sh 필요)"
    fi
    if [ -n "$CHECKPOINT" ]; then
        echo "model: $CHECKPOINT"
    else
        echo "model: 없음 (scripts/fetch-model.sh 필요)"
    fi
    if [ -f "$ROOT/engine/bundle/run.py" ] && [ -x "$ROOT/engine/bundle/python/bin/python3" ]; then
        echo "engine bundle: $(du -sh "$ROOT/engine/bundle" | cut -f1)"
    else
        echo "engine bundle: 없음 (scripts/make-engine-bundle.sh 필요)"
    fi
    echo "확인 완료"
    exit 0
fi

echo "[1/4] Python 3.12 + 의존성 (engine/uv.lock 고정)"
uv python install 3.12
(cd "$ROOT/engine" && uv sync --frozen)

echo "[2/4] 정적 ffmpeg/ffprobe"
"$ROOT/scripts/fetch-ffmpeg.sh"

echo "[3/4] htdemucs 모델 (약 80 MB, 캐시 있으면 생략)"
"$ROOT/scripts/fetch-model.sh"

echo "[4/4] 엔진 번들 재생성"
"$ROOT/scripts/make-engine-bundle.sh"

if [ "$INSTALL" = "1" ]; then
    echo "[+] 앱 빌드·설치 (Debug)"
    "$ROOT/scripts/install.sh" Debug
else
    echo "준비 완료. 앱까지 빌드·설치하려면: scripts/setup-dev.sh --install"
fi
