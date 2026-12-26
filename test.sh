#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
clang -mmacosx-version-min=12.0 -Wall -Wextra -c Sources/Metrics.c -o build/test.o
swiftc -import-objc-header Sources/Metrics.h Sources/Sampler.swift Sources/Details.swift Sources/Analysis.swift Tests/main.swift build/test.o -o build/test
build/test
