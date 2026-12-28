#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

echo "MotoWatch 맥 설치 준비"
echo "번들 ID를 입력하세요. 예: com.seokwoo.motowatch"
read -r -p "Bundle ID: " BUNDLE_ID
if [ -z "$BUNDLE_ID" ]; then
  echo "번들 ID가 비어 있습니다."
  exit 1
fi

# 자리표시자 번들 ID를 본인 것으로 바꾼다 (워치는 .watchkitapp이 붙는다).
sed -i '' "s/com.example.motowatchnav/$BUNDLE_ID/g" project.yml

if [ ! -f Config.xcconfig ]; then
  cp Config.example.xcconfig Config.xcconfig
  echo "Config.xcconfig를 만들었습니다. 카카오 키가 있으면 넣어주세요. 없으면 데모만 됩니다."
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    brew install xcodegen
  else
    echo "XcodeGen이 없습니다. https://github.com/yonaskolb/XcodeGen 에서 설치하거나 Homebrew를 먼저 설치하세요."
    exit 1
  fi
fi

xcodegen generate
echo "프로젝트를 열었습니다. Xcode에서 Personal Team을 고르고 iPhone으로 Run 하세요."
open MotoWatchNav.xcodeproj
