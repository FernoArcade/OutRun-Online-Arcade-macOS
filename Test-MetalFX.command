#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p out
{
xcrun clang++ -std=c++17 -fobjc-arc tools/macos/test-metalfx.mm -framework MetalFX -framework Metal -framework Foundation -o out/test-metalfx
./out/test-metalfx
} 2>&1 | tee out/metalfx-test.log
