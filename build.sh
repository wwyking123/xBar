#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
derived="$PWD/build"
xcodebuild -project Engine/Thaw.xcodeproj -scheme Thaw \
  -configuration Release -destination 'platform=macOS' \
  -derivedDataPath "$derived" -onlyUsePackageVersionsFromResolvedFile \
  ARCHS="$(uname -m)" DEVELOPMENT_TEAM="" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- build

bundle="$derived/Build/Products/Release/xBar.app"
codesign --verify --deep --strict "$bundle"
echo "构建完成  $bundle"
