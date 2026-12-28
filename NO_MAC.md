# 맥이 없을 때 MotoWatch 설치하는 방법

결론부터 말하면, **본인 맥은 없어도 됩니다.** 다만 Xcode 빌드는 어딘가의 macOS에서 돌아야 하므로, 클라우드 맥(GitHub Actions, Codemagic 등)이 대신 빌드하고 TestFlight로 아이폰·애플워치에 설치하는 방식이 현실적입니다.

## 선택지 비교

| 방법 | 비용 | 전용 앱 설치 | 비고 |
| --- | --- | --- | --- |
| 기존 앱 조합 | 무료 | 아니오 | 지금 바로 사용 가능. 애플 지도 워치 안내 + 카카오/티맵 이륜차 음성 안내 |
| 클라우드 빌드 + TestFlight | Apple Developer Program 연 99달러 수준 + 빌드 서비스 무료/유료 | 예 | 맥 없이 전용 앱을 실기기에 설치하는 추천 경로 |
| 남의 맥 빌리기 | 무료 가능 | 예 | 무료 Apple ID 서명은 보통 7일마다 다시 설치 필요 |
| 맥 구매 | 비쌈 | 예 | 이 앱 하나 때문에 살 필요는 없음 |

## 추천 경로: GitHub Actions + TestFlight

준비물:

- GitHub 계정
- 유료 Apple Developer Program 가입
- iPhone + Apple Watch
- Kakao REST API 키 (실제 경로 검색용. 없으면 데모만 동작)

순서:

1. 이 프로젝트를 GitHub 저장소에 올립니다.
   - 공개 저장소는 GitHub Actions macOS 러너를 무료로 쓰기 쉽지만, 코드가 공개됩니다.
   - 비공개 저장소는 무료 사용량과 과금 조건을 확인하세요.
   - `Config.xcconfig`와 API 키는 절대 커밋하지 마세요.
2. 먼저 **Build check (cloud Mac)** 워크플로를 실행해 코드가 클라우드 맥에서 컴파일되는지 확인합니다.
3. Apple Developer Program에 가입합니다.
4. App Store Connect에서 앱 기록을 만듭니다.
   - 번들 ID 예: `com.본인이름.motowatch`
   - 워치 번들 ID는 자동으로 `com.본인이름.motowatch.watchkitapp`이 됩니다.
5. App Store Connect API 키를 만듭니다.
   - Users and Access → Integrations → App Store Connect API
   - `.p8` 파일은 한 번만 내려받을 수 있으니 안전하게 보관하세요. 채팅에 붙여넣지 마세요.
6. GitHub 저장소 Settings → Secrets and variables → Actions에 아래 값을 넣습니다.
   - `APPLE_TEAM_ID`
   - `BUNDLE_ID`
   - `APP_STORE_CONNECT_KEY_ID`
   - `APP_STORE_CONNECT_ISSUER_ID`
   - `APP_STORE_CONNECT_PRIVATE_KEY` (.p8 내용 전체)
   - `KAKAO_REST_API_KEY`
7. **TestFlight (cloud Mac)** 워크플로를 수동 실행합니다.
8. 빌드가 App Store Connect에서 처리되면 iPhone의 TestFlight 앱에서 설치합니다.
9. Apple Watch 앱에서 MotoWatch가 워치에도 설치됐는지 확인합니다. 필요하면 Watch 앱에서 수동 설치를 켭니다.

처음 서명 단계에서 오류가 날 수 있습니다. 그때는 워크플로 로그의 오류 문구를 그대로 복사해 오면, 코드나 설정을 고쳐서 다시 올릴 수 있습니다. 비밀 키 값 자체는 보내지 마세요.

## 대안: Codemagic

`codemagic.yaml` 템플릿도 넣어뒀습니다. Codemagic은 App Store Connect 연동으로 인증서와 프로비저닝 프로파일을 자동 생성하는 흐름이 비교적 단순합니다. GitHub Actions 서명이 막히면 이쪽이 더 쉬울 수 있습니다.

## 지금 당장 돈 안 쓰고 쓰는 방법

전용 앱이 설치되기 전에는 이렇게 쓰는 게 가장 현실적입니다.

1. 카카오내비/티맵에서 차량 종류를 이륜차로 설정합니다.
2. 헬멧 블루투스로 음성 안내를 듣습니다. 후방 단속카메라 경고도 음성으로 받는 쪽이 안전합니다.
3. 애플워치는 애플 지도 길안내의 화살표와 진동을 보조로 씁니다.
4. 단, 애플 지도의 자동차 경로는 오토바이가 갈 수 없는 도로를 포함할 수 있으니, 경로 판단은 이륜차 모드인 국내 내비를 우선하세요.

## 주의

- TestFlight 빌드는 일정 기간이 지나면 만료되므로, 계속 쓰려면 새 빌드를 올려야 합니다.
- Apple Developer Program 비용과 빌드 서비스 요금은 바뀔 수 있으니 가입 전에 공식 페이지에서 확인하세요.
- API 키와 `.p8` 개인키는 비밀번호와 같습니다. 저장소, 채팅, 스크린샷에 올리지 마세요.
