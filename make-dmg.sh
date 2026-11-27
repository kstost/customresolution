#!/bin/bash
# 맥에서 실행: bash make-dmg.sh
# 결과물: build/CustomResolution-<버전>.dmg
# DMG를 열면 앱과 "Applications" 바로가기가 보이고, 앱을 끌어다 놓으면 설치된다.
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="CustomResolution"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
APP="build/$APP_NAME.app"
DMG="build/$APP_NAME-$VERSION.dmg"
STAGING="build/dmg-staging"

# 앱을 새로 빌드한다
bash build-app.sh

# DMG에 넣을 내용: 앱 + 응용 프로그램 폴더 바로가기
rm -rf "$STAGING" "$DMG"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/$APP_NAME.app"
ln -s /Applications "$STAGING/Applications"

hdiutil create -volname "Custom Resolution" -srcfolder "$STAGING" -ov -format UDZO "$DMG"
rm -rf "$STAGING"

echo ""
echo "완료: $DMG"
