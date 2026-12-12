#!/bin/bash
# Download the pinned htdemucs checkpoint into VocalCut's local model cache.
# Usage: scripts/fetch-model.sh
# Cache: ~/Library/Application Support/VocalCut/models (HF_HOME layout, ~80 MB)
# One-time network use per machine; the app itself runs offline (HF_HUB_OFFLINE=1).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VENV="$ROOT/engine/.venv"
MODELS="${VOCALCUT_MODELS_DIR:-$HOME/Library/Application Support/VocalCut/models}"
CHECKPOINT_NAME="955717e8.safetensors"
EXPECTED_SHA256="d9fa14133cfcc034a6758923bb3a8ca9f8dfd0b582134643bbf83f72c17576dd"

if [ ! -x "$VENV/bin/python" ]; then
    echo "개발용 가상환경이 없습니다: $VENV" >&2
    echo "먼저 실행하세요: scripts/setup-dev.sh  (또는 cd engine && uv sync --frozen)" >&2
    exit 1
fi
mkdir -p "$MODELS"

checkpoint() {
    find "$MODELS/hub/models--adefossez--HTDemucs/snapshots" \
        -type f -name "$CHECKPOINT_NAME" 2>/dev/null | head -1 || true
}

verify() {
    local path="$1" actual
    actual="$(shasum -a 256 "$path" | cut -d' ' -f1)"
    if [ "$actual" != "$EXPECTED_SHA256" ]; then
        echo "오류: 모델 체크포인트 해시가 다릅니다" >&2
        echo "  기대: $EXPECTED_SHA256" >&2
        echo "  실제: $actual" >&2
        echo "  파일: $path" >&2
        echo "  demucs 4.1.0의 HTDemucs 체크포인트가 바뀌었는지 확인하세요." >&2
        exit 1
    fi
}

EXISTING="$(checkpoint)"
if [ -n "$EXISTING" ]; then
    verify "$EXISTING"
    echo "모델 이미 준비됨: $EXISTING"
    exit 0
fi

echo "모델 다운로드: adefossez/HTDemucs ($CHECKPOINT_NAME, 약 80 MB, 1회)"
HF_HOME="$MODELS" HF_HUB_DISABLE_TELEMETRY=1 "$VENV/bin/python" - <<'PY'
from demucs.pretrained import get_model

get_model("htdemucs")
PY

EXISTING="$(checkpoint)"
if [ -z "$EXISTING" ]; then
    echo "오류: 다운로드 후 체크포인트를 찾지 못했습니다: $MODELS" >&2
    exit 1
fi
verify "$EXISTING"
echo "모델 준비 완료: $EXISTING"
