# customresolution

맥북 화면을 16:9로 바꾸고 해상도를 고를 수 있는 메뉴 막대 앱.

## 작동 방식

맥북 내장 화면은 16:10이라 macOS가 16:9 모드를 주지 않는다. 그래서 이 앱은

1. 원하는 해상도(예: 1920×1080)의 **가상 디스플레이**를 만들고
2. 내장 화면이 그 가상 디스플레이를 **미러링**하게 한다.

결과적으로 화면 전체가 16:9가 되고, 남는 위아래는 검은 띠가 된다(노치도 위쪽 띠 안에 들어간다).
화면 녹화나 스크린숏도 16:9로 찍힌다.

## 설치

설치용 DMG는 **[Releases](https://github.com/kstost/customresolution/releases/latest)** 에서 받는다.
자세한 설치·업데이트·제거 방법은 **[INSTALL.md](INSTALL.md)** 를 보세요.

빠른 요약 (소스에서 빌드, Xcode 또는 Command Line Tools 필요):

```bash
bash build-app.sh install          # 빌드 후 /Applications 에 설치
open /Applications/customresolution.app
bash make-dmg.sh                   # 배포용 build/customresolution-<버전>.dmg
```

Apple Silicon(arm64) 전용 빌드다.

## 커밋·푸시·배포

맥 터미널에서 프로젝트 폴더로 이동한 뒤 실행한다.

### 커밋

```bash
git status                       # 바뀐 파일 확인
git add -A                       # 바뀐 파일 전부 담기 (build/ 등은 .gitignore로 빠진다)
git commit -m "바뀐 내용 요약"
```

### 푸시

```bash
git push origin main
```

- 저장소에 쓰기 권한이 있는 GitHub 계정으로 로그인돼 있어야 한다. 비밀번호로는 푸시할 수 없으니, 로그인을 물으면 `gh auth login`으로 로그인한다.
- GitHub 쪽에 내 컴퓨터에 없는 커밋이 있어서 거부되면, `git pull --rebase origin main`으로 받아 합친 뒤 다시 푸시한다.

### 새 버전 배포 (DMG를 Releases에 올리기)

버전 태그를 푸시하면 GitHub Actions(`.github/workflows/release.yml`)가 macOS에서 DMG를 만들어 Releases에 올린다.
예: 0.2.0을 배포할 때

```bash
# 1. 앱 버전 올리기 (Resources/Info.plist의 CFBundleShortVersionString)
/usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.2.0' Resources/Info.plist

# 2. 커밋하고 푸시
git add -A && git commit -m "0.2.0" && git push origin main

# 3. 같은 버전으로 태그를 만들어 푸시 → DMG 만들기와 업로드가 시작된다
git tag v0.2.0 && git push origin v0.2.0
```

몇 분 뒤 GitHub 저장소의 **Actions** 탭에서 결과를 확인하고, **Releases**에서 `customresolution-0.2.0.dmg`를 확인한다.

- 태그와 Info.plist 버전이 다르면(예: 태그 v0.2.0, Info.plist 0.1.0) 올리지 않고 멈춘다.
- 같은 버전의 DMG를 다시 만들려면 Actions 탭에서 그 실행을 열고 **Re-run all jobs**를 누른다. 릴리스의 DMG가 새로 만든 것으로 바뀐다.

### 받은 사람에게 뜨는 보안 경고

지금 DMG의 앱은 임시(ad-hoc) 서명만 되어 있고 Apple 공증을 받지 않았다.
그래서 내려받은 사람이 처음 열면 "customresolution"이(가) 열리지 않음 / "Not Opened"
("Apple에서 악성 코드가 없음을 확인할 수 없습니다") 창이 뜨고 실행이 막힌다.
앱 문제가 아니며, 받은 사람이 [INSTALL.md의 처음 실행](INSTALL.md#2-처음-실행-보안-경고-넘기기) 단계대로 한 번 허용하면 된다.

이 경고를 아예 없애려면:

1. Apple Developer Program에 가입한다(연 $99).
2. Developer ID Application 인증서로 앱에 서명한다.
3. Apple 공증(notarization)을 받고, 결과를 DMG에 붙인다(staple).

인증서와 Apple 계정 정보를 GitHub 저장소의 Secrets에 넣으면, 이 과정을 릴리스 워크플로에 추가해 DMG를 만들 때 자동으로 할 수 있다.

## 메뉴

| 항목 | 설명 |
|---|---|
| 16:9 해상도 | 1024×576 ~ 1920×1080, 지금 화면과 글자 크기가 같은 16:9 해상도, HiDPI 해상도 (아래 표) |
| 기본 화면으로 되돌리기 | 원래 내장 화면으로 복귀 |
| 로그인 시 자동 실행 | 로그인하면 앱이 메뉴 막대에 자동으로 뜬다 (해상도는 바꾸지 않음) |
| 종료 | 앱을 끝내고 원래 화면으로 돌아간다 |
| 코드깎는노인 유튜브채널 | 브라우저로 [유튜브 채널](https://www.youtube.com/@CodingArtisan)을 연다 |

HiDPI 해상도는 포인트 하나를 2배로 촘촘하게 그려서, UI가 해상도의 절반 크기로 보인다. 녹화는 해상도 크기 그대로 된다.

| HiDPI 해상도 (녹화 크기) | UI 크기 | 화면에서 보이는 크기 |
|---|---|---|
| 1920×1080 | 960×540 | Full HD의 2배 |
| 2560×1440 | 1280×720 | 1280×720 (HD)와 같음 |
| 3840×2160 | 1920×1080 | 1920×1080 (Full HD)와 같음 |

해상도는 메뉴에서 고르는 즉시 바뀐다(확인 창 없음).
앱을 종료하거나 앱이 비정상 종료돼도 macOS가 원래 화면으로 되돌린다.

Full HD 영상에 UI를 크게 담고 싶으면 2560×1440 (UI 1280×720)으로 바꾸고, OBS 설정 > 비디오에서 출력 해상도를 1920×1080으로 녹화한다.
macOS는 화면을 1배·2배로만 그려서, 화면 자체를 1920×1080에 UI 1280×720(1.5배)으로 만들 수는 없다.

## 한계

- macOS **비공개 API**(`CGVirtualDisplay`)를 쓴다. 앱스토어에는 올릴 수 없고, macOS 업데이트로 동작이 바뀔 수 있다.
- 가상 화면은 60Hz라서 ProMotion(120Hz) 맥북에서는 스크롤이 덜 부드럽다.
- 가상 화면에서는 일부 DRM 영상(넷플릭스 등)이 재생되지 않을 수 있다.
- 덮개를 닫고 외장 모니터만 쓰는 상태에서는 동작하지 않는다(내장 화면 전용).
- macOS는 1배·2배 모드만 만든다. 그래서 4K 녹화에 UI 960×540(4배) 같은 조합은 안 된다.

## 파일 구성

```
Sources/VirtualDisplayBridge/   비공개 API를 감싼 Objective-C 코드
Sources/customresolution/
  App.swift             앱 시작점
  AppDelegate.swift     메뉴 막대 UI
  DisplayManager.swift  가상 디스플레이 생성, 미러링, 되돌리기
  Resolution.swift      해상도와 비율 계산
Resources/Info.plist    앱 번들 설정 (Dock 아이콘 없음)
Resources/AppIcon.*     앱 아이콘 (icon.png에서 만든 결과물)
icon.png                아이콘 원본 그림
tools/make_icon.py      icon.png → AppIcon.png / AppIcon.icns (python3, Pillow 필요)
build-app.sh            .app 만들기 (install: /Applications에 설치)
make-dmg.sh             설치용 DMG 만들기
.github/workflows/release.yml  버전 태그를 푸시하면 DMG를 만들어 Releases에 올림
```

## 라이선스

[MIT](LICENSE)
