#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-run}"
name=PostureAssistant
app="$HOME/Applications/坐姿助手.app"
case "$mode" in
  run|--verify|--logs|--telemetry|--debug|--build) ;;
  *) echo "用法 $0 [--build|--verify|--logs|--telemetry|--debug]" >&2; exit 2 ;;
esac
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p build
stage="$(mktemp -d "$PWD/build/stage.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
bundle="$stage/坐姿助手.app"
contents="$bundle/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
go build -buildmode=c-archive -o "$stage/posture.a" ./mac/Bridge
xcrun swiftc -swift-version 5 -O -import-objc-header "$stage/posture.h" mac/{App,Services,Views}/*.swift "$stage/posture.a" -o "$contents/MacOS/$name"
cp mac/Info.plist "$contents/"
cp config/config.yaml "$contents/Resources/"
if [[ ! -f build/Posture.icns || script/icon.swift -nt build/Posture.icns ]]; then
  xcrun swift script/icon.swift
  iconutil -c icns build/Posture.iconset -o build/Posture.icns
fi
cp build/Posture.icns "$contents/Resources/"
plutil -lint "$contents/Info.plist"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
if [[ "$mode" == --build ]]; then
  mkdir -p dist
  app="$PWD/dist/坐姿助手.app"
fi
mkdir -p "$(dirname "$app")"
if [[ -e "$app" ]]; then
  [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == xin.xiezhi.posture ]] || exit 1
  if [[ "$mode" != --build ]]; then
    pkill -x "$name" || true
    for _ in {1..30}; do pgrep -x "$name" >/dev/null || break; sleep 0.1; done
    if pgrep -x "$name" >/dev/null; then echo "请先退出坐姿助手" >&2; exit 1; fi
  fi
  mv "$app" "$stage/previous.app"
fi
if ! mv "$bundle" "$app"; then
  if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" "$app"; fi
  exit 1
fi
echo "$app"
case "$mode" in
  --build) exit 0 ;;
  --debug) lldb -- "$app/Contents/MacOS/$name"; exit ;;
esac
open "$app"
case "$mode" in
  --verify) sleep 3; pgrep -x "$name" ;;
  --logs|--telemetry) /usr/bin/log stream --info --style compact --predicate 'subsystem == "xin.xiezhi.posture"' ;;
esac
