#!/bin/zsh
# 실제 목소리 샘플로 게스트에서 분리 테스트 (사용자 계정 실행).
# 전제: 호스트에서 `python3 -m http.server 8766` 으로 sample.mp3 를 서빙.
#       HOST_IP, APP, WORK 경로는 환경에 맞게 수정한다.
set -e
HOST_IP=${HOST_IP:-10.211.55.2}
APP=${APP:-/Users/sarang/Applications/VocalCut.app}
ENG="$APP/Contents/Resources/engine"
WORK=${WORK:-/Users/sarang/Desktop/VocalCutTest}
rm -rf "$WORK"
mkdir -p "$WORK"
chown -R sarang:staff "$WORK"
cd "$WORK"
runuser() { /usr/bin/sudo -u sarang /usr/bin/env -i HOME=/Users/sarang PATH=/usr/bin:/bin:/usr/sbin:/sbin "$@"; }

echo "== download sample"
curl -sS --fail -o in.mp3 "http://$HOST_IP:8766/sample.mp3"
mv in.mp3 "목소리 샘플.mp3"
chown sarang:staff "목소리 샘플.mp3"
DUR=$("$ENG/bin/ffprobe" -v error -show_entries format=duration -of csv=p=0 "목소리 샘플.mp3")
echo "input duration: ${DUR}s"

echo "== separate (standard preset)"
time runuser "$ENG/python/bin/python3" "$ENG/run.py" "목소리 샘플.mp3" \
    --out "$WORK/out" --preset standard --format wav --tmp "$WORK/tmp" \
    --bundled-models "$ENG/models" \
    --model-dir "/Users/sarang/Library/Application Support/VocalCut/models" \
    2>&1 | tee run.log | grep -E '"type": "(done|finished|error)"'

echo "== outputs"
for f in "$WORK"/out/*.wav; do
    echo "$(basename "$f"): $("$ENG/bin/ffprobe" -v error -show_entries format=duration -of csv=p=0 "$f")s"
done
chown -R sarang:staff "$WORK" 2>/dev/null || true
echo "REAL_SMOKE_DONE"
