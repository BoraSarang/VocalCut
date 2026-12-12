#!/bin/bash
# Fetch static arm64 ffmpeg/ffprobe into engine/vendor/ffmpeg.
# Usage: scripts/fetch-ffmpeg.sh [--force]
# Source: ffmpeg-static b6.1.1 (darwin-arm64 static builds, LGPL).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/engine/vendor/ffmpeg"
TAG="b6.1.1"
BASE="https://github.com/eugeneware/ffmpeg-static/releases/download/$TAG"
FORCE="${1:-}"

mkdir -p "$DEST"

fetch() {
    local name="$1"
    local out="$DEST/$name"
    if [ -x "$out" ] && [ "$FORCE" != "--force" ]; then
        echo "이미 있음: $out"
        return
    fi
    echo "다운로드: $name ($TAG)"
    curl -fL -C - --retry 10 --retry-delay 2 --retry-all-errors --max-time 1800 \
        -o "$out.gz" "$BASE/$name-darwin-arm64.gz"
    gunzip -f "$out.gz"
    chmod +x "$out"
    xattr -d com.apple.quarantine "$out" 2>/dev/null || true
    codesign --force --sign - "$out"
}

fetch ffmpeg
fetch ffprobe

if ! curl -fsL --max-time 60 -o "$DEST/LICENSE" "$BASE/darwin-arm64.LICENSE"; then
    echo "경고: LICENSE 다운로드 실패" >&2
fi

echo "검증..."
for bin in ffmpeg ffprobe; do
    "$DEST/$bin" -version 2>/dev/null | head -1
    if otool -L "$DEST/$bin" | tail -n +2 | grep -vqE '^\s*/usr/lib/|^\s*/System/'; then
        echo "오류: $bin 에 외부 동적 라이브러리 의존이 있습니다" >&2
        otool -L "$DEST/$bin" >&2
        exit 1
    fi
done
codesign --verify --strict "$DEST/ffmpeg" "$DEST/ffprobe"
echo "정적 ffmpeg 준비 완료: $DEST"
