#!/bin/bash
# 맥에서 실행: bash build-app.sh            → build/CustomResolution.app
#             bash build-app.sh install    → 위 결과물을 /Applications 에도 설치
# 로그인 시 자동 실행은 /Applications 에 설치한 앱에서 켜는 것이 안전하다
# (build 폴더의 앱은 빌드할 때마다 지우고 새로 만들기 때문).
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="CustomResolution"
APP="build/$APP_NAME.app"

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# 앱 아이콘 (원본 그림을 바꾸면 python3 tools/make_icon.py 로 다시 만든다)
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# 내 맥에서 실행하기 위한 임시(ad-hoc) 서명
codesign --force --sign - "$APP"

echo ""
echo "완료: $APP"

if [[ "${1:-}" == "install" ]]; then
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP" /Applications/
    echo "설치: /Applications/$APP_NAME.app"
    echo "실행: open /Applications/$APP_NAME.app"
else
    echo "실행: open \"$APP\""
fi
