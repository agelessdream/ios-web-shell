#!/bin/bash
set -euo pipefail
xcodebuild -project WebShell.xcodeproj -scheme WebShell -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath build/Sim CODE_SIGNING_ALLOWED=NO build | tee build/simulator-build.log
xcrun simctl list devices available -j > build/devices.json
python3 - <<'PY' > build/selected.txt
import json
pool={}
for runtime,items in json.load(open('build/devices.json'))['devices'].items():
    if 'iOS-' not in runtime: continue
    n=int(runtime.split('iOS-')[1].split('-')[0])
    phones=[i for i in items if 'iPhone' in i['name']]
    if n>=17 and phones: pool[n]=phones
assert pool
for version in sorted({max(pool),17}&pool.keys()):
    devices=pool[version]
    small=next((i for i in devices if 'SE' in i['name']),devices[0])
    big=next((i for i in devices if 'Max' in i['name']),devices[-1])
    for device in {i['udid'] for i in [small,big]}: print(version,device)
PY
bundle=org.example.tabbedwebshell
# 每轮重新安装，断言结果不复用上一次的文件。
await_marker() {
  for i in {1..90}; do
    if test -s "$1"; then return 0; fi
    sleep 0.25
  done
  echo "Missing marker: $(basename "$1")"
  cat "$dir/Documents/stage.txt" || true
  return 1
}
bench=0
while read -r version device <&3; do
  xcrun simctl bootstatus "$device" -b </dev/null
  for mode in light dark; do
    xcrun simctl uninstall "$device" "$bundle" || true
    xcrun simctl install "$device" build/Sim/Build/Products/Debug-iphonesimulator/WebShell.app
    xcrun simctl ui "$device" appearance "$mode"
    xcrun simctl launch --terminate-running-process "$device" "$bundle" --fixture
    dir=$(xcrun simctl get_app_container "$device" "$bundle" data)
    await_marker "$dir/Documents/ok.txt"
    cp "$dir/Documents/ok.txt" "build/UI-$device-$mode.txt"
    xcrun simctl io "$device" screenshot "build/UI-$device-$mode.png"
    xcrun simctl terminate "$device" "$bundle"
  done
  if test "$bench" = 0; then
    bench=1
    for sample in {1..10}; do
      xcrun simctl uninstall "$device" "$bundle"
      xcrun simctl install "$device" build/Sim/Build/Products/Debug-iphonesimulator/WebShell.app
      dir=$(xcrun simctl get_app_container "$device" "$bundle" data)
      xcrun simctl launch "$device" "$bundle" --fixture --bench
      await_marker "$dir/Documents/cold.txt"
      xcrun simctl launch "$device" com.apple.Preferences
      sleep 1
      xcrun simctl launch "$device" "$bundle" --fixture --bench
      await_marker "$dir/Documents/warm-1.txt"
      printf '%s %s\n' "$(cat "$dir/Documents/cold.txt")" "$(cat "$dir/Documents/warm-1.txt")" >> build/offline-ms.txt
      xcrun simctl terminate "$device" "$bundle"
    done
  fi
  xcrun simctl shutdown "$device"
done 3< build/selected.txt
grep -q '^17 ' build/selected.txt || echo 'iOS 17 runtime unavailable; device acceptance still required' > build/missing-ios17.txt
