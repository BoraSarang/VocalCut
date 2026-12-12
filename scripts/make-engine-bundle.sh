#!/bin/bash
# Rebuild engine/bundle — the self-contained Python engine shipped inside VocalCut.app.
# Usage: scripts/make-engine-bundle.sh
# Sources: uv-managed CPython 3.12 (portable), engine/.venv site-packages, engine/run.py,
#          ~/Library/Application Support/VocalCut/models (or VOCALCUT_MODELS_SRC).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUNDLE="$ROOT/engine/bundle"
VENV="$ROOT/engine/.venv"
MODELS_SRC="${VOCALCUT_MODELS_SRC:-$HOME/Library/Application Support/VocalCut/models}"
PY_VERSION="3.12"

command -v uv >/dev/null 2>&1 || { echo "uv가 필요합니다: brew install uv" >&2; exit 1; }
[ -x "$VENV/bin/python" ] || { echo "개발용 가상환경이 없습니다: $VENV" >&2; exit 1; }

echo "Python $PY_VERSION 준비..."
uv python install "$PY_VERSION" >/dev/null
PY_ROOT="$(ls -d "$HOME/.local/share/uv/python/cpython-${PY_VERSION}"-macos-aarch64-none 2>/dev/null | head -1 || true)"
[ -n "$PY_ROOT" ] || { echo "이식 가능한 CPython $PY_VERSION을 찾을 수 없습니다" >&2; exit 1; }

echo "번들 스테이징: $BUNDLE"
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/python"
ditto "$PY_ROOT" "$BUNDLE/python"
rsync -a --exclude '_virtualenv*' --exclude '__pycache__/_virtualenv*' \
    "$VENV/lib/python3.12/site-packages/" "$BUNDLE/python/lib/python3.12/site-packages/"
cp "$ROOT/engine/run.py" "$BUNDLE/run.py"

# 정적 ffmpeg/ffprobe — 다른 맥에서도 Homebrew 없이 동작하도록 동봉
FFSRC="$ROOT/engine/vendor/ffmpeg"
if [ -x "$FFSRC/ffmpeg" ] && [ -x "$FFSRC/ffprobe" ]; then
    mkdir -p "$BUNDLE/bin"
    cp "$FFSRC/ffmpeg" "$FFSRC/ffprobe" "$BUNDLE/bin/"
    chmod +x "$BUNDLE/bin/ffmpeg" "$BUNDLE/bin/ffprobe"
    for bin in ffmpeg ffprobe; do
        xattr -dr com.apple.quarantine "$BUNDLE/bin/$bin" 2>/dev/null || true
        codesign --force --sign - "$BUNDLE/bin/$bin" >/dev/null 2>&1
        "$BUNDLE/bin/$bin" -version >/dev/null
    done
    echo "정적 ffmpeg 동봉: $BUNDLE/bin"
else
    echo "경고: 정적 ffmpeg가 없습니다 — scripts/fetch-ffmpeg.sh 먼저 실행" >&2
fi

# 런타임에 쓰이지 않는 것만 제거 (헤더, pip, 테스트)
SP="$BUNDLE/python/lib/python3.12/site-packages"
rm -rf "$SP/torch/include" "$SP/torch/test" "$SP/pip" "$SP"/pip-*.dist-info
rm -rf "$BUNDLE/python/lib/python3.12/test" "$BUNDLE/python/include" "$BUNDLE/python/share"

if [ -d "$MODELS_SRC" ]; then
    echo "모델 동봉: $MODELS_SRC"
    ditto "$MODELS_SRC" "$BUNDLE/models"
else
    echo "경고: 모델 폴더가 없어 동봉하지 않습니다: $MODELS_SRC" >&2
fi

echo "검증..."
"$BUNDLE/python/bin/python3" -c "import torch, demucs.separate; print('engine bundle ok — torch', torch.__version__)"
du -sh "$BUNDLE"
