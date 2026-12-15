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
if find build/web -type f \( -iname '*.ogg' -o -iname '*.mp3' -o -iname '*.wav' -o -iname '*.m4a' \) | grep -q .; then
  echo 'Unexpected bundled web audio' >&2; exit 1
fi
mkdir -p "$out"
cp -r build/web/. "$out/"
python3 tool/story_pages.py assets/data/index.json "$out" https://abdelrahman-moataz.github.io/Hams
touch "$out/.nojekyll"
