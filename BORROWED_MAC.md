# 맥을 빌려서 MotoWatch 무료로 설치하기

돈을 안 쓰고 제가 만든 앱을 쓰는 방법입니다.
친구, 회사, 학교, 도서관 등에서 맥을 잠깐 빌리면 됩니다.
유료 개발자 계정은 필요 없습니다. 무료 Apple ID로 서명합니다.

단, 무료 서명은 **7일마다 만료**됩니다. 일주일에 한 번 맥에서
다시 실행(Run)해 줘야 앱이 계속 열립니다.

## 준비물

- 맥 (Xcode 설치 가능해야 함)
- iPhone + Apple Watch
- 케이블
- 본인 Apple ID (무료)

## 순서

1. 이 폴더를 맥으로 복사합니다.
2. 터미널에서 아래를 실행합니다.

   ```bash
   bash install_on_borrowed_mac.sh
   ```

   스크립트가 번들 ID를 묻고, Xcode 프로젝트를 만들어 엽니다.
   XcodeGen이 없으면 Homebrew로 설치를 시도합니다.

3. Xcode가 열리면 Settings → Apple Accounts에서 본인 Apple ID로 로그인합니다.
4. 프로젝트의 두 타깃(MotoWatchNav, MotoWatchNavWatch)에서
   Signing & Capabilities → Team을 본인 **Personal Team**으로 고릅니다.
5. iPhone을 케이블로 연결하고 "이 컴퓨터를 신뢰"를 누릅니다.
6. iPhone과 워치에서 개발자 모드를 켭니다.
   - iPhone: 설정 → 개인정보 보호 및 보안 → 개발자 모드
   - 워치도 안내가 뜨면 켜고 재시동합니다.
7. Xcode 상단에서 실행 대상을 본인 iPhone으로 고르고 ▶ Run을 누릅니다.
8. iPhone 앱이 설치되면 Watch 앱에서 MotoWatch가 워치에도
   설치됐는지 확인합니다. 안 보이면 Watch 앱에서 수동 설치를 켭니다.
9. 처음 실행이 막히면 iPhone 설정 → 일반 → VPN 및 기기 관리에서
   본인 Apple ID를 신뢰합니다.

## 7일 뒤

앱이 안 열리면 만료된 것입니다. 지우지 말고 맥에서 다시 Run 하세요.
데이터는 보통 유지됩니다.

## 주의

- 남의 맥에 본인 Apple ID로 로그인한 뒤에는 작업이 끝나면
  Xcode에서 계정을 제거하고 로그아웃하세요.
- 카카오 API 키를 넣을 경우 Config.xcconfig에 넣습니다.
  남의 맥에 키 파일이 남지 않게 끝나면 폴더를 지우세요.
