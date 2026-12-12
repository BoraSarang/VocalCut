#!/bin/zsh
# VocalCut self-containment smoke test — clean macOS guest (Parallels 등).
# 게스트에 앱이 이미 설치되어 있어야 한다. 필요 시 APP 경로를 수정할 것.
set -e
APP=${APP:-/Users/sarang/Applications/VocalCut.app}
ENG="$APP/Contents/Resources/engine"

echo "== guest: $(sw_vers -productVersion) $(uname -m)"
echo "== codesign"
codesign --verify --strict "$APP" && echo "codesign OK"
echo "== quarantine xattr"
xattr -l "$APP" 2>/dev/null || echo "none"

echo "== bundled tools"
"$ENG/bin/ffmpeg" -version | head -1
file "$ENG/python/bin/python3" | sed 's/.*: //'

T=$(mktemp -d /tmp/vcsmoke.XXXXXX)
"$ENG/bin/ffmpeg" -v error -f lavfi -i "sine=frequency=440:duration=3" -ac 2 -ar 44100 "$T/tone.wav"

echo "== first-run separate with clean PATH, trim 0.5-2.0s"
env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME=/tmp/vchome \
    "$ENG/python/bin/python3" "$ENG/run.py" "$T/tone.wav" \
    --out "$T/out" --preset fast --start 0.5 --end 2.0 --format wav --tmp "$T/tmp" \
    --bundled-models "$ENG/models" --model-dir /tmp/vchome/Library/Application\ Support/VocalCut/models \
    2>&1 | grep -E '"type": "(done|finished|error)"' || true

for f in "$T"/out/*.wav; do
    echo "$(basename "$f"): $("$ENG/bin/ffprobe" -v error -show_entries format=duration -of csv=p=0 "$f")s"
done
echo "== staged models"
du -sh /tmp/vchome/Library/Application\ Support/VocalCut/models 2>/dev/null || echo "missing"
rm -rf "$T" /tmp/vchome
echo "SMOKE_DONE"
