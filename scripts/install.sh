#!/bin/bash
# Build VocalCut and install it to ~/Applications (home app location).
# Usage: scripts/install.sh [Debug|Release]   (default: Debug)
# 규칙: rules/platforms/AGENTS.macos.md — 결과물은 ~/Applications/{AppName}.app 복사
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-Debug}"
APP="VocalCut"
DEST_DIR="$HOME/Applications"
DEST="$DEST_DIR/$APP.app"
BUILD_DIR="$ROOT/build"
PRODUCT="$BUILD_DIR/Build/Products/$CONFIG/$APP.app"
ENGINE_SRC="$ROOT/engine/bundle"

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "xcodegen이 필요합니다: brew install xcodegen" >&2
    exit 1
fi

cd "$ROOT/app"
xcodegen generate >/dev/null

xcodebuild \
    -project VocalCut.xcodeproj \
    -scheme VocalCut \
    -configuration "$CONFIG" \
    -derivedDataPath "$BUILD_DIR" \
    build

if [ ! -d "$PRODUCT" ]; then
    echo "빌드 산출물을 찾을 수 없습니다: $PRODUCT" >&2
    exit 1
fi
if [ ! -f "$ENGINE_SRC/run.py" ]; then
    echo "엔진 번들이 없습니다. 먼저 scripts/make-engine-bundle.sh를 실행하세요." >&2
    exit 1
fi

if pgrep -x "$APP" >/dev/null 2>&1; then
    echo "실행 중인 $APP 종료..."
    osascript -e "tell application \"$APP\" to quit" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5; do
        pgrep -x "$APP" >/dev/null 2>&1 || break
        sleep 0.5
    done
    pkill -x "$APP" >/dev/null 2>&1 || true
fi

mkdir -p "$DEST_DIR"
rm -rf "$DEST"
ditto "$PRODUCT" "$DEST"
# 자기완결 엔진(Python·패키지·모델)을 앱 안에 주입한다
ditto "$ENGINE_SRC" "$DEST/Contents/Resources/engine"
# 리소스가 바뀌었으므로 앱 번들을 ad-hoc으로 다시 봉인한다 (중첩 Mach-O는 이미 ad-hoc 서명됨)
codesign --force --sign - "$DEST"
codesign --verify --strict "$DEST"
# 빌드 산출물의 LaunchServices 등록을 제거해 홈 앱(~Applications)만 열리게 한다
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$PRODUCT" >/dev/null 2>&1 || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST" >/dev/null 2>&1 || true
echo "설치 완료: $DEST ($CONFIG, $(du -sh "$DEST" | cut -f1))"
