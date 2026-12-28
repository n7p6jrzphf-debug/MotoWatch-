# 윈도우 PC로 MotoWatch 무료 설치하기

맥 없이, 돈 안 쓰고, 제가 만든 앱을 쓰는 방법입니다.

흐름은 이렇습니다.

1. GitHub의 클라우드 맥이 앱 설치 파일(IPA)을 만듭니다.
2. 윈도우 PC의 설치 도구가 무료 Apple ID로 서명합니다.
3. USB로 아이폰에 설치하고, 워치 앱도 함께 설치합니다.
4. 무료 서명은 7일마다 만료되므로, 일주일에 한 번 같은 IPA를 다시 설치합니다.

워치 앱까지 설치하는 윈도우 도구는 아직 실험적인 커뮤니티 도구입니다.
iOS/watchOS 버전에 따라 실패할 수 있습니다. 실패하면 오류 문구를
복사해서 보내주세요. 비밀번호는 절대 보내지 마세요.

## 1단계: GitHub에서 IPA 만들기

1. 이 폴더의 내용물을 GitHub 저장소 맨 위에 올립니다.
   `.github` 폴더가 맨 위에 있어야 합니다.
2. 저장소의 **Actions** 탭으로 갑니다.
3. **Build unsigned IPA for Windows** 를 고르고 **Run workflow** 를 누릅니다.
4. 끝나면 아래 **Artifacts** 에서 `MotoWatch-unsigned-ipa` 를 내려받습니다.
5. 압축을 풀면 `MotoWatch-unsigned.ipa` 파일이 나옵니다.

공개 저장소는 클라우드 맥 빌드를 무료로 쓰기 쉽지만 코드가 공개됩니다.
카카오 API 키는 코드에 넣지 말고 GitHub Secrets의
`KAKAO_REST_API_KEY` 에 넣으세요. 키가 없으면 데모 모드만 동작합니다.

## 2단계: 윈도우 PC 준비

1. iTunes 또는 Apple Devices 앱을 설치합니다.
   아이폰 연결 드라이버(Apple Mobile Device Service)가 필요합니다.
2. 워치 앱 설치를 지원하는 iloader 포크를 내려받습니다.
   - https://github.com/AndreySemjonov/iloader/releases
   - 공식 iloader가 아니라 커뮤니티 포크입니다. 다른 사이트에서 받지 마세요.
3. 가능하면 본 계정 말고 **서명 전용 무료 Apple ID**를 따로 만들어 쓰세요.
   설치 도구에 Apple ID 비밀번호를 입력해야 하기 때문입니다.
   비밀번호를 Muse나 다른 사람에게 보내지 마세요.

## 3단계: 아이폰과 워치에 설치

1. iPhone을 USB 케이블로 윈도우 PC에 연결하고 **신뢰**를 누릅니다.
2. iPhone 설정 → 개인정보 보호 및 보안 → **개발자 모드**를 켭니다.
3. 워치에서도 개발자 모드 안내가 뜨면 켜고 재시동합니다.
   워치는 잠금 해제 상태로 아이폰 가까이에 두세요.
4. iloader를 실행하고 서명용 Apple ID로 로그인합니다.
   애플이 보내는 6자리 인증 코드를 입력합니다.
5. 기기 목록에서 본인 iPhone을 고릅니다.
6. **More installation options → Install once** 에서
   `MotoWatch-unsigned.ipa` 를 고릅니다.
7. 아이폰 앱이 먼저 설치되고, 이어서 워치 앱이 설치됩니다.
8. 처음 실행이 막히면 iPhone 설정 → 일반 → VPN 및 기기 관리에서
   본인 Apple ID를 **신뢰**합니다.
9. 워치에서 MotoWatch를 열어 데모가 도는지 확인합니다.

## 7일마다 할 일

무료 Apple ID 서명은 7일 뒤 만료되어 앱이 안 열립니다.
지우지 말고 iloader에서 같은 IPA를 **Install once** 로 다시 설치하세요.
설정은 보통 유지됩니다.

## 실패하면

- 오류 문구와 어느 단계에서 멈췄는지 복사해서 보내주세요.
- Apple ID, 비밀번호, 인증 코드는 보내지 마세요.
- 워치 설치만 실패하면 아이폰 앱만 먼저 확인하고,
  그다음 맥 빌리기나 TestFlight를 대안으로 봅니다.
