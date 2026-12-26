#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# 默认快速构建；完整验收传 full；工作流显式传入选定模式。
mode=${1-fast}
if [[ $# -gt 1 || ( "$mode" != fast && "$mode" != full ) ]]; then
  echo 'Usage: bash scripts/build.sh [fast|full]' >&2
  exit 2
fi
mkdir -p build
printf '%s\n' "$mode" | tee build/mode.txt
xcodebuild -version | tee build/xcode-version.txt
git rev-parse HEAD > build/revision.txt
plutil -lint App/Info.plist WebShell.xcodeproj/project.pbxproj
swiftc App/Policy.swift Tests/main.swift -o build/policy
build/policy | tee build/swift-tests.txt
node --test Tests/bridge.mjs | tee build/bridge-tests.txt
# 固定官方 CocoaPods AlipaySDK-iOS 15.8.30 的发行包，核验 SHA 后才解压。
curl --fail --silent --show-error --retry 3 --max-time 100 --proto '=https' -o build/alipay.zip 'https://mdn.alipayobjects.com/mobilecashier_res/afts/file/lEoLQ64WOGAAAAAAAAAAAAAADnW6AQBr'
echo '9391ce3555c86321d19a67eaf6b8a04702582476a90e19e3b75e141a33d98e70  build/alipay.zip' | shasum -a 256 -c -
unzip -qo build/alipay.zip 'AlipaySDK.xcframework/ios-arm64/*' 'AlipaySDK.bundle/*' LICENSE -d build/alipay
# 生成示例应用图标。
swift scripts/icon.swift
xcodebuild -project WebShell.xcodeproj -scheme WebShell -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/Release CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build | tee build/xcodebuild.log
app=build/Release/Build/Products/Release-iphoneos/WebShell.app
if grep -Eq '\.swift:[0-9]+:[0-9]+: warning:' build/xcodebuild.log; then echo "Swift warnings must be reviewed"; exit 1; fi
test -s "$app/Bridge.js"
ditto build/alipay/AlipaySDK.bundle "$app/AlipaySDK.bundle"
cp build/alipay/LICENSE "$app/AlipaySDK-LICENSE.txt"
test -s "$app/AlipaySDK.bundle/refresh@2x.png"
nm "$app/WebShell" > build/shell-symbols
grep -Fq '_OBJC_CLASS_$_AlipaySDK' build/shell-symbols || strings "$app/WebShell" | grep -F 'payOrder:fromScheme:callback:' > build/alipay-selector.txt
echo 'AlipaySDK-iOS 15.8.30 linked; resources verified' | tee build/alipay.txt
test ! -e "$app/embedded.mobileprovision"
test ! -d "$app/_CodeSignature"
if codesign -d "$app" 2>/dev/null; then echo "Unexpected signature"; exit 1; fi
lipo "$app/WebShell" -verify_arch arm64
xcrun vtool -show-build "$app/WebShell" | tee build/sdk.txt
grep -Eq 'minos +17\.0([.]0)?[[:space:]]*$' build/sdk.txt
python3 - "$app" <<'PY'
import sys,plistlib,pathlib
app=pathlib.Path(sys.argv[1])
p=plistlib.loads((app/'Info.plist').read_bytes())
assert p['CFBundleIdentifier']=='org.example.tabbedwebshell' and p['MinimumOSVersion'] in ('17.0','17.0.0')
print(p['CFBundleShortVersionString'],p['CFBundleVersion'])
assert not any(f.suffix in ('.mobileprovision','.p12','.pem','.key','.swift','.java') or f.is_symlink() for f in app.rglob('*'))
PY
mkdir -p build/Payload
ditto "$app" build/Payload/WebShell.app
(cd build && ditto -c -k --keepParent Payload WebShell-unsigned.ipa && unzip -tq WebShell-unsigned.ipa && shasum -a 256 WebShell-unsigned.ipa > SHA256.txt)
if [[ "$mode" == full ]]; then
  bash scripts/snapshot.sh
else
  echo 'Fast build: IPA verified; simulator checks skipped.'
fi
