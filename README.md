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

배포 시 참고: 임시(ad-hoc) 서명이라 받은 사람은 처음 열 때 보안 경고를 한 번 넘겨야 한다.
경고 없이 배포하려면 Apple 개발자 계정의 Developer ID 서명과 공증(notarization)이 필요하다.
Apple Silicon(arm64) 전용 빌드다.

## 배포

버전 태그를 푸시하면 GitHub Actions(`.github/workflows/release.yml`)가 macOS에서 DMG를 만들어 Releases에 올린다.

1. `Resources/Info.plist`의 `CFBundleShortVersionString`을 새 버전으로 바꾸고 커밋·푸시한다.
2. 같은 버전으로 태그를 만들어 푸시한다.

```bash
git tag v0.1.0 && git push origin v0.1.0
```

태그와 Info.plist 버전이 다르면(예: 태그 v0.2.0, Info.plist 0.1.0) 올리지 않고 멈춘다.
같은 태그로 다시 실행하면 그 릴리스의 DMG를 새로 만든 것으로 바꾼다.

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
