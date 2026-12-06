#!/bin/bash
# 构建 + 签名 + 本地安装：IME → ~/Library/Input Methods（免管理员），Host → /Applications。
# 用法：./scripts/install.sh [Debug|Release]   （默认 Release）
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-Release}"
DD="build"

# 稳定签名身份：优先 Apple Development 证书（身份不变→TCC 授权持久，避免每次重建重新弹权限）。
# 无证书时回退 ad-hoc（仅本地开发，权限不持久）。
SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 'Apple Development' | sed -E 's/.*"(.*)".*/\1/')"
if [ -z "$SIGN_IDENTITY" ]; then SIGN_IDENTITY="-"; fi
echo "==> signing identity: $SIGN_IDENTITY"

echo "==> xcodegen"
xcodegen generate

# MLX 的 Metal shader 由 xcodebuild 编译；第三方宏需 -skipMacroValidation。
# 构建期跳过签名，产物清 xattr 后手动 ad-hoc 签名（本地开发；正式发布用 release.sh 走 Developer ID）。
build_and_sign() {
  local scheme="$1"
  echo "==> build $scheme ($CONFIG)"
  xcodebuild -project LingType.xcodeproj -scheme "$scheme" \
    -configuration "$CONFIG" -derivedDataPath "$DD" \
    -destination 'platform=macOS,arch=arm64' \
    -skipMacroValidation CODE_SIGNING_ALLOWED=NO build | tail -2
  local app="$DD/Build/Products/$CONFIG/$scheme.app"
  # 听写隔离子进程嵌入宿主 bundle（Speech 陷阱只死子进程，不帶崩宿主）
  if [ "$scheme" = "LingTypeHost" ]; then
    mkdir -p "$app/Contents/Helpers"
    cp ".build/release/LingTypeDictationHelper" "$app/Contents/Helpers/LingTypeDictationHelper"
    xattr -cr "$app/Contents/Helpers/LingTypeDictationHelper"
    codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$app/Contents/Helpers/LingTypeDictationHelper" 2>/dev/null || true
  fi
  # com.apple.provenance 偶发导致 codesign 拒绝 detritus；清理+签名重试
  local ok=0
  for attempt in 1 2 3; do
    xattr -cr "$app"
    if codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$app" 2>/dev/null; then ok=1; break; fi
    sleep 1
  done
  [ "$ok" = 1 ] || { echo "✗ codesign failed: $app"; exit 1; }
  echo "    signed: $app"
}

echo "==> build dictation helper (隔离进程)"
swift build -c release --product LingTypeDictationHelper > /dev/null

build_and_sign LingTypeIME
build_and_sign LingTypeHost

# 安装 IME
DEST="$HOME/Library/Input Methods"
mkdir -p "$DEST"
echo "==> install IME -> $DEST"
killall LingTypeIME 2>/dev/null || true
rm -rf "$DEST/LingTypeIME.app"
cp -R "$DD/Build/Products/$CONFIG/LingTypeIME.app" "$DEST/"
IME_BIN="$DEST/LingTypeIME.app/Contents/MacOS/LingTypeIME"
"$IME_BIN" --register-input-source
"$IME_BIN" --enable-input-source
"$IME_BIN" --list-input-sources || true

# 安装 Host
echo "==> install Host -> /Applications"
killall LingTypeHost 2>/dev/null || true
rm -rf "/Applications/LingType.app"
cp -R "$DD/Build/Products/$CONFIG/LingTypeHost.app" "/Applications/LingType.app"

# 分发包
echo "==> package zip"
mkdir -p dist
rm -f dist/LingType-macOS.zip
ditto -c -k --keepParent "/Applications/LingType.app" dist/LingType-Host.zip
ditto -c -k --keepParent "$DEST/LingTypeIME.app" dist/LingType-IME.zip
echo "    dist/LingType-Host.zip + dist/LingType-IME.zip"

echo ""
echo "完成。"
echo "· 输入法：若系统设置看不到 LingType，注销重登后在 键盘→输入法 添加。"
echo "· 宿主：open -a /Applications/LingType.app（菜单栏图标）。首次会请求麦克风/屏幕录制/辅助功能权限。"
echo "· 卸载：killall LingTypeIME LingTypeHost; rm -rf \"$DEST/LingTypeIME.app\" /Applications/LingType.app"