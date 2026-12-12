#!/bin/zsh
# 앱과 동일한 인자(한국어 라벨)로 실행해 출력 파일명·포맷을 확인.
# 앱 EngineRequest.arguments() 와 같은 옵션 구성을 유지한다.
set -e
APP=${APP:-/Users/sarang/Applications/VocalCut.app}
ENG="$APP/Contents/Resources/engine"
WORK=${WORK:-/Users/sarang/Desktop/VocalCutTest}
cd "$WORK" || exit 1
runuser() { /usr/bin/sudo -u sarang /usr/bin/env -i HOME=/Users/sarang PATH=/usr/bin:/bin:/usr/sbin:/sbin "$@"; }

runuser "$ENG/python/bin/python3" "$ENG/run.py" "목소리 샘플.mp3" \
    --out "$WORK/out3" --preset fast --format wav --tmp "$WORK/tmp3" \
    --name-pattern "{track} ({label})" --labels "vocals=보컬,instrumental=반주" \
    --stems "vocals,instrumental" --depth 16 --rate 44100 \
    --bundled-models "$ENG/models" \
    --model-dir "/Users/sarang/Library/Application Support/VocalCut/models"
echo "run.py exit=$?"

echo "== out3 listing"
/usr/bin/sudo -u sarang /bin/ls -1 "$WORK/out3"
echo "== format check"
for f in "$WORK"/out3/*.wav; do
    echo "$(basename "$f"): $("$ENG/bin/ffprobe" -v error -show_entries stream=codec_name,sample_rate,channels,bits_per_sample -show_entries format=duration -of default=nw=1 "$f" | tr '\n' ' ')"
done
echo "APPARGS_DONE"
