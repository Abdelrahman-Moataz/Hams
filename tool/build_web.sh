#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-"$root/build/hams-pages"}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$root"
for path in lib web assets tool pubspec.yaml pubspec.lock; do cp -r "$path" "$work/"; done
cd "$work"
# The Android app can use bundled ambience. The Pages build streams every
# audio file, so remove that asset listing and directory from its staging tree.
sed -i.bak '/^    - assets\/ambience\/$/d' pubspec.yaml
rm -rf assets/ambience pubspec.yaml.bak
flutter pub get
flutter build web --release --base-href /Hams/ --pwa-strategy=none --no-pub
# The story clips are served next to the site, not bundled: the app streams
# them from /audio/. Build any that are missing, then copy them in.
if [ -n "${HAMS_AUDIO_DIR:-}" ]; then
  python3 tool/audio_web.py "$HAMS_AUDIO_DIR"
  mkdir -p build/web/audio
  cp "$HAMS_AUDIO_DIR"/*.m4a build/web/audio/
fi
# The ambience loops stream from the site too, at /audio/ambience/.
mkdir -p build/web/audio/ambience
cp "$root"/assets/ambience/*.m4a build/web/audio/ambience/
# Nothing under web/ may bundle audio: it all streams from /audio/.
if find build/web -type f \( -iname '*.ogg' -o -iname '*.mp3' -o -iname '*.wav' -o -iname '*.m4a' \) -not -path 'build/web/audio/*' | grep -q .; then
  echo 'Unexpected bundled web audio' >&2; exit 1
fi
mkdir -p "$out"
cp -r build/web/. "$out/"
python3 tool/story_pages.py assets/data/index.json "$out" https://abdelrahman-moataz.github.io/Hams
# The remote story index is served from the site as well, so the web build
# never reaches raw.githubusercontent at runtime.
mkdir -p "$out/content"
cp "$root/content/index.json" "$out/content/index.json"
touch "$out/.nojekyll"
