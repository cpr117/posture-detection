#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=14.0

mkdir -p build
stage="$(mktemp -d "$PWD/build/live-camera.XXXXXX")"
installed="$HOME/Applications/坐姿助手.app"
bundle="$stage/坐姿助手.app"
name=PostureAssistant
original="$installed/Contents/MacOS/$name"
executable="$bundle/Contents/MacOS/$name"
report="$stage/timings.tsv"
restart=0

cleanup() {
  pkill -TERM -f -x "$executable" 2>/dev/null || true
  # 应用在主窗口出现后才启动检测。
  if (( restart )); then open "$installed"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir -p "$bundle/Contents/"{MacOS,Resources}
cp mac/Info.plist "$bundle/Contents/"
cp config/config.yaml "$bundle/Contents/Resources/"
go build -trimpath -buildvcs=false -buildmode=c-archive -o "$stage/posture.a" ./mac/Bridge
xcrun swiftc -swift-version 5 -O -D CAMERA_BENCHMARK -import-objc-header "$stage/posture.h" \
  mac/{App,Services,Views}/*.swift mac/Tests/LiveCameraTiming.swift "$stage/posture.a" -o "$executable"
codesign --force --sign "${CODE_SIGN_IDENTITY:--}" --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
rm "$stage/posture.a" "$stage/posture.h"

printf '实时相机测量目录 %s\n' "$stage"
uptime
if pgrep -f -x "$original" >/dev/null; then
  restart=1
  pkill -TERM -f -x "$original" || true
  for _ in {1..50}; do pgrep -f -x "$original" >/dev/null || break; sleep 0.1; done
  if pgrep -f -x "$original" >/dev/null; then
    echo '已安装的坐姿助手仍在运行，未启动测量。' >&2
    exit 1
  fi
fi
touch "$report" "$stage/errors.log"
open -n "$bundle" --stdout "$report" --stderr "$stage/errors.log"
for _ in {1..100}; do
  if grep -qx 'done' "$report"; then break; fi
  if grep -Eq '^camera_not_ready$|^status[[:space:]][12]$' "$report"; then break; fi
  sleep 1
done
cat "$report"
if ! grep -qx 'done' "$report" || ! awk -F '\t' '
  $1=="round" { rounds++; if ($7 + $8 + $9 != 0 || $12 < 5) bad++ }
  $1=="metric" && $3=="vision" && $4>0 { vision++ }
  $1=="metric" && $3=="capture_to_publish" && $4>0 { published++ }
  $1=="metric" && $3=="canvas" && $4>0 { canvas++ }
  END { exit !(rounds==10 && vision==10 && published==10 && canvas==5 && bad==0) }
' "$report"; then
  echo '实时数据未通过检查，请查看相机授权、计时记录和错误日志。' >&2
  exit 1
fi
