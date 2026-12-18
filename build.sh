#!/bin/sh
# 编 arm64 dylib，全 strip，零符号零字符串
set -e
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
clang -arch arm64 -isysroot "$SDK" -mmacosx-version-min=12.0 \
  -dynamiclib -std=c++17 -fobjc-arc -O2 -fvisibility=hidden \
  -I src src/cheat.mm src/overlay.mm src/mtesp.mm \
  -framework UIKit -framework QuartzCore -framework Foundation -framework Metal -framework CoreGraphics \
  -Wl,-S -Wl,-x \
  -install_name @executable_path/Frameworks/DeltaTech.dylib \
  -o DeltaTech.dylib
echo "ok: DeltaTech.dylib"