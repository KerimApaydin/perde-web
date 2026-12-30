set -euo pipefail
test "$(uname -m)" = "$1"
sw_vers
for v in 4 5; do
  name="Perde-0$v-Mac-$2"
  hash=$3
  if [[ $v == 4 ]]; then hash=$4; fi
  curl -fsSL --retry 3 "https://github.com/KerimApaydin/perde-web/releases/download/v0.$v/$name.zip" -o "$name.zip"
  echo "$hash  $name.zip" | shasum -a 256 -c -
  ditto -x -k "$name.zip" "v$v"
  echo "Checking original v0.$v"
  if report=$(codesign --verify --deep --strict "v$v/Perde.app" 2>&1); then
    echo "::notice::v0.$v original signature valid"
  else
    echo "::warning::v0.$v signature $(echo "$report" | head -c 200 | tr '\n' ' ')"
  fi
  spctl --assess --type execute -vv "v$v/Perde.app" || echo "::warning::Original v0.$v policy rejection"
done
app=v5/Perde.app
cmp index.html "$app/Contents/Resources/app/Perde.html"
codesign --force --deep --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
ln -s /Applications v5/Applications
hdiutil create -fs HFS+ -srcfolder v5 -volname Perde -format UDZO "$name.dmg"
hdiutil verify "$name.dmg"
mount="$RUNNER_TEMP/perde-volume"
hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$name.dmg"
ditto "$mount/Perde.app" "$RUNNER_TEMP/Perde.app"
hdiutil detach "$mount"
app="$RUNNER_TEMP/Perde.app"
codesign --verify --deep --strict --verbose=1 "$app"
spctl -a -t exec -vv "$app" || echo '::warning::DMG application lacks Developer ID approval'
profile="$RUNNER_TEMP/profile"
open -n "$app" --args "--user-data-dir=$profile"
for i in {1..30}; do
  if ls "$profile"/drafts/resume-*.json >/dev/null 2>&1; then break; fi
  sleep 1
done
sleep 3
pgrep -f "$app/Contents/MacOS/Electron"
ls -l "$profile"/drafts/resume-*.json
echo 'Launch and editor checkpoint OK'
