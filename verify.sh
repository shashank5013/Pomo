#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/Coverage build/ModuleCache
xcrun swiftc -swift-version 6 -warnings-as-errors -parse-as-library \
  -target arm64-apple-macosx14.0 -module-cache-path build/ModuleCache \
  -profile-generate -profile-coverage-mapping Sources/*.swift -o build/Coverage/Pomo
LLVM_PROFILE_FILE="$PWD/build/Coverage/Model.profraw" build/Coverage/Pomo --verify
LLVM_PROFILE_FILE="$PWD/build/Coverage/Views.profraw" build/Coverage/Pomo --render-previews Previews
LLVM_PROFILE_FILE="$PWD/build/Coverage/Native.profraw" build/Coverage/Pomo --smoke-test
xcrun llvm-profdata merge -sparse build/Coverage/Model.profraw build/Coverage/Views.profraw \
  build/Coverage/Native.profraw -o build/Coverage/Pomo.profdata
xcrun llvm-cov report build/Coverage/Pomo -instr-profile=build/Coverage/Pomo.profdata \
  -ignore-filename-regex='Verification.swift' > build/Coverage/Report.txt
cat build/Coverage/Report.txt
