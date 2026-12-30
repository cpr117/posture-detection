#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/fixtures
base=https://raw.githubusercontent.com/CMU-Perceptual-Computing-Lab/openpose/master/examples/media
for id in 459 415 192; do
  file="build/fixtures/$id.jpg"
  if [[ ! -s "$file" ]]; then
    curl -fLsS --max-time 30 "$base/COCO_val2014_000000000$id.jpg" -o "$file"
  fi
done
if [[ ! -s build/fixtures/pose.jpg ]]; then
  curl -fLsS --max-time 30 https://storage.googleapis.com/mediapipe-assets/pose.jpg -o build/fixtures/pose.jpg
fi
for name in pointing_up victory fist; do
  file="build/fixtures/$name.jpg"
  if [[ ! -s "$file" ]]; then
    curl -fLsS --max-time 30 "https://storage.googleapis.com/mediapipe-assets/$name.jpg" -o "$file"
  fi
done
if [[ ! -s build/fixtures/ok.jpg ]]; then
  curl -fLsS --max-time 30 'https://upload.wikimedia.org/wikipedia/commons/1/1c/LG_WHISEN_%EC%86%90%EC%97%B0%EC%9E%AC_%EC%A7%80%EB%A9%B4_%EA%B4%91%EA%B3%A0_%EC%B4%AC%EC%98%81_%EC%82%AC%EC%A7%84_%2830%29_hand_only.jpg' -o build/fixtures/ok.jpg
fi
go build -buildmode=c-archive -o build/body.a ./mac/Bridge
if [[ "${1:-}" == --benchmark ]]; then
  MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -swift-version 5 -O -import-objc-header build/body.h \
    mac/Services/PoseDetector.swift mac/Tests/DetectionBenchmark.swift build/body.a -o build/benchmark_detection
  exec build/benchmark_detection build/fixtures/{459,415,192,pose,ok,pointing_up,victory,fist}.jpg
fi
xcrun swiftc -import-objc-header build/body.h mac/Services/PoseDetector.swift mac/Views/CameraPreview.swift mac/Tests/BodyCheck.swift build/body.a -o build/check_body
exec build/check_body build/fixtures/{459,415,192,pose,ok,pointing_up,victory,fist}.jpg
