#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
go mod download gocv.io/x/gocv
sample="${2:-$(go list -m -f '{{.Dir}}' gocv.io/x/gocv)/images/face.jpg}"
go build -buildmode=c-archive -o build/testcore.a ./mac/Bridge
xcrun swiftc -O -import-objc-header build/testcore.h mac/Services/PoseDetector.swift mac/Tests/Soak.swift build/testcore.a -o build/soak
exec build/soak "$sample" "${1:-600}"
