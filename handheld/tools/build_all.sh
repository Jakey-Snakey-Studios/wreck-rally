#!/bin/bash
# Rebuilds every generated asset of the handheld Wreck Rally from the web game, in order.
# Usage: tools/build_all.sh <web repo checkout>   (needs python3 + Pillow, ffmpeg, node + playwright with Chromium)
set -e
WEB=${1:-/home/user/wreck-rally}
HERE=$(cd "$(dirname "$0")" && pwd); GAME=$HERE/../wreck-rally; A=$GAME/assets; TMP=$(mktemp -d)
python3 "$HERE/prep_assets.py" "$WEB" "$A"                       # data.json (cars, tracks, themes, atlas), fx, sounds, music
python3 "$HERE/extract_fns.py" "$WEB/index.html" "$TMP/trk.js" TRACKS TH sRand seeded angN clamp buildTrack trackFeatures SCC paintRamp inSC
node "$HERE/build_tracks.js" "$TMP/trk.js" "$A/data.json"         # exact track geometry: samples, pads, ramps, shortcut, railway
python3 "$HERE/extract_fns.py" "$WEB/index.html" "$TMP/rules.js" DRV DX AIT TIERS WORLDS WS GUNS SPN SPTR PKC CARS
printf '\nconst SPCD={shot:3.5,flame:7,emp:10,oil:5};\n' >> "$TMP/rules.js"   # declared in a comma list the extractor skips
node "$HERE/build_rules.js" "$TMP/rules.js" "$A/data.json"        # the rule tables
rm -rf "$A/cars"; node "$HERE/render_cars.js" "$WEB" "$A/cars" "$HERE/carjobs.json"   # race car sprites in every driver colour
node "$HERE/bake_tracks.js" "$WEB" "$A/trk" 0 1 2 3 4             # each track's painted ground, in 1024 px tiles
python3 - "$A" <<'PY'
import json, sys, os, glob
A = sys.argv[1]; d = json.load(open(A + '/data.json')); d['trk'] = json.load(open(A + '/trk/tracks.json'))
json.dump(d, open(A + '/data.json', 'w')); os.remove(A + '/trk/tracks.json')
for f in glob.glob(A + '/trk/*.png'):   # tiles import as lossy WebP, 0.85
    if not os.path.exists(f + '.import'):
        open(f + '.import', 'w').write('[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.85\nflags/filter=true\nflags/mipmaps=false\n')
PY
node "$HERE/bake_faces.js" "$WEB" "$A/faces"                      # driver faces and the player's portrait
for f in "$A"/faces/d*.png; do [ -f "$f.import" ] || printf '[params]\n\nflags/filter=false\n' > "$f.import"; done
node "$HERE/bake_emoji.js" "$A"                                  # medal emoji from Noto Color Emoji
rm -rf "$TMP"; echo "assets rebuilt; open the project in Godot once to import them"
