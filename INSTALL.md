# customresolution 설치 안내

맥북 화면을 16:9로 바꾸고 해상도를 고를 수 있는 메뉴 막대 앱입니다.

## 필요한 환경

| 항목 | 조건 |
|---|---|
| 기기 | Apple Silicon(M1 이후) 맥북. 내장 화면에서 동작합니다 |
| macOS | 13(Ventura) 이상 |
| 권한 | 따로 필요 없음 (화면 녹화·손쉬운 사용 권한을 묻지 않습니다) |

인텔 맥에서는 실행되지 않습니다.

---

## 방법 1. DMG로 설치 (일반 사용자)

### 1) 설치

1. [Releases 페이지](https://github.com/kstost/customresolution/releases/latest)에서 `customresolution-<버전>.dmg`를 내려받아 더블클릭해 엽니다.
2. 열린 창에서 **customresolution** 아이콘을 오른쪽 **Applications** 폴더로 끌어다 놓습니다.
3. DMG 창을 닫고, Finder 사이드바에서 DMG를 꺼냅니다(⏏).

> DMG 창 안에서 앱을 바로 실행하지 마세요. 반드시 응용 프로그램 폴더로 옮긴 뒤 엽니다.
> DMG를 꺼내면 앱도 함께 사라지고, 로그인 시 자동 실행도 제대로 되지 않습니다.

### 2) 처음 실행 (보안 경고 넘기기)

처음 열면 아래와 같은 경고 창이 뜨고 실행되지 않습니다.

| macOS 언어 | 창 제목 | 내용 | 버튼 |
|---|---|---|---|
| 한국어 | "customresolution"이(가) 열리지 않음 | Apple에서 악성 코드가 없음을 확인할 수 없습니다… | 휴지통으로 이동 / 완료 |
| 영어 | "customresolution" Not Opened | Apple could not verify "customresolution" is free of malware… | Move to Trash / Done |

앱이 고장 난 것이 아닙니다. 이 앱은 Apple 개발자 계정의 정식 서명과 공증(notarization)을 받지 않았기 때문에,
인터넷에서 받은 앱을 처음 열 때 macOS가 이렇게 막습니다. 한 번만 허용하면 다음부터는 그냥 열립니다.

**휴지통으로 이동(Move to Trash)은 누르지 마세요.** 앱이 지워집니다.

#### 방법 A. 시스템 설정에서 허용

1. 경고 창에서 **완료**(Done)를 누릅니다.
2. **시스템 설정 > 개인정보 보호 및 보안**(System Settings > Privacy & Security)으로 갑니다.
3. 아래쪽 보안 항목의 "customresolution이(가) 차단되었습니다"("customresolution" was blocked…) 옆
   **그래도 열기**(Open Anyway)를 누릅니다.
4. 암호(또는 Touch ID)를 입력하고, 다시 뜨는 창에서 **그래도 열기**(Open Anyway) 또는 **열기**(Open)를 누릅니다.

**그래도 열기** 버튼은 앱을 열려고 한 뒤 1시간쯤만 보입니다. 버튼이 없으면 앱을 한 번 더 열어 경고를 띄운 뒤 다시 확인하세요.

#### 방법 B. 터미널로 한 번에

앱을 응용 프로그램 폴더로 옮긴 뒤 실행합니다. 경고를 띄우는 표시(격리 속성)를 지우고 앱을 엽니다.

```bash
xattr -dr com.apple.quarantine /Applications/customresolution.app && open /Applications/customresolution.app
```

"손상되었기 때문에 열 수 없습니다"라는 창이 뜰 때도 이 명령으로 해결됩니다.

### 3) 실행 확인

메뉴 막대 오른쪽에 16:9 모양 아이콘이 생기면 설치가 끝난 것입니다. Dock에는 나타나지 않습니다.

아이콘이 보이지 않으면 메뉴 막대 아이콘이 많아서 노치 뒤에 가려진 것일 수 있습니다.
다른 메뉴 막대 앱을 몇 개 종료한 뒤 다시 확인하세요.

---

## 방법 2. 소스에서 빌드해 설치 (개발자)

### 준비

Xcode 또는 Command Line Tools가 필요합니다.

```bash
xcode-select --install
```

### 빌드와 설치

프로젝트 폴더에서 실행합니다.

```bash
bash build-app.sh install
open /Applications/customresolution.app
```

- `bash build-app.sh` 만 실행하면 `build/customresolution.app`만 만들고 설치하지 않습니다.
- 직접 빌드한 앱은 내 맥에서 만든 것이라 보안 경고가 뜨지 않습니다.

### 설치용 DMG 만들기

```bash
bash make-dmg.sh
```

`build/customresolution-<버전>.dmg`가 만들어집니다. 이 파일을 받은 사람은 [방법 1](#방법-1-dmg로-설치-일반-사용자)대로 설치합니다.

---

## 로그인 시 자동 실행

메뉴 막대 아이콘 > **로그인 시 자동 실행**을 누르면 켜고 끌 수 있습니다(켜져 있으면 체크 표시).

- 처음 켤 때 macOS가 "로그인 항목이 추가됨" 알림을 띄울 수 있습니다. 정상입니다.
- 허용이 필요하다는 안내가 뜨면 **시스템 설정 > 일반 > 로그인 항목**에서 customresolution을 켭니다.
- 로그인하면 **앱만 켜지고, 해상도는 기본 화면 그대로**입니다. 해상도는 메뉴에서 직접 고르세요.
- 응용 프로그램 폴더에 설치한 앱에서 켜세요. 다른 위치(예: `build` 폴더)의 앱으로 켜면, 그 앱을 지우거나 다시 빌드할 때 자동 실행이 풀릴 수 있습니다.

---

## 업데이트

1. 메뉴 막대 아이콘 > **종료**로 앱을 끕니다.
2. 새 버전을 방법 1 또는 방법 2로 설치합니다. 기존 앱을 덮어쓰면 됩니다.
3. 앱을 다시 엽니다. 로그인 시 자동 실행 설정은 그대로 유지됩니다.

응용 프로그램 폴더에 예전 아이콘이 계속 보이면 아래 명령으로 Finder를 새로 고칩니다.

```bash
touch /Applications/customresolution.app && killall Finder
```

---

## 제거

1. 메뉴 막대 아이콘 > **로그인 시 자동 실행**이 켜져 있으면 끕니다.
2. 메뉴 막대 아이콘 > **종료**로 앱을 끕니다. 화면은 원래대로 돌아옵니다.
3. 응용 프로그램 폴더의 **customresolution**을 휴지통으로 옮깁니다.
4. (선택) 앱 설정까지 지우려면 터미널에서 실행합니다.

```bash
defaults delete com.example.customresolution 2>/dev/null
```

---

## 문제 해결

| 증상 | 해결 |
|---|---|
| 화면이 이상하게 바뀌었다 | 메뉴 막대 아이콘 > **기본 화면으로 되돌리기** |
| 메뉴를 누를 수 없을 만큼 화면이 이상하다 | 터미널에서 `killall customresolution`. 앱이 꺼지면 macOS가 원래 화면으로 되돌립니다 |
| 메뉴 막대 아이콘이 안 보인다 | 노치 뒤에 가려졌을 수 있습니다. 다른 메뉴 막대 앱을 종료해 보세요 |
| "모드가 준비되지 않았습니다" 오류 | 오류 창의 진단 정보를 개발자에게 보내 주세요 |
| "열리지 않음"(Not Opened) / "악성 코드가 없음을 확인할 수 없습니다" 창이 뜨며 실행이 막힌다 | 정상입니다. [처음 실행](#2-처음-실행-보안-경고-넘기기) 단계대로 한 번 허용하세요. **휴지통으로 이동**은 누르지 마세요 |

> 이 앱은 macOS가 공개하지 않은 기능(가상 디스플레이)을 사용합니다.
> macOS를 업데이트한 뒤 동작이 달라질 수 있습니다.
