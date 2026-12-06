#!/bin/bash
# 构建 Release 并打包为 DMG（内含 LingType.app、LingTypeIME.app、一键安装器、卸载器）。
# 用法：./scripts/package-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG=Release
DD=build
SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 'Apple Development' | sed -E 's/.*"(.*)".*/\1/')"
[ -z "$SIGN_IDENTITY" ] && SIGN_IDENTITY="-"
echo "==> signing identity: $SIGN_IDENTITY"

xcodegen generate

build_app() {
  local scheme="$1"
  echo "==> build $scheme ($CONFIG)"
  xcodebuild -project LingType.xcodeproj -scheme "$scheme" \
    -configuration "$CONFIG" -derivedDataPath "$DD" \
    -destination 'platform=macOS,arch=arm64' \
    -skipMacroValidation CODE_SIGNING_ALLOWED=NO build | tail -2
  local app="$DD/Build/Products/$CONFIG/$scheme.app"
  if [ "$scheme" = "LingTypeHost" ]; then
    mkdir -p "$app/Contents/Helpers"
    cp ".build/release/LingTypeDictationHelper" "$app/Contents/Helpers/LingTypeDictationHelper"
    xattr -cr "$app/Contents/Helpers/LingTypeDictationHelper"
    codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$app/Contents/Helpers/LingTypeDictationHelper" 2>/dev/null || true
  fi
  local ok=0
  for attempt in 1 2 3; do
    xattr -cr "$app"
    if codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$app" 2>/dev/null; then ok=1; break; fi
    sleep 1
  done
  [ "$ok" = 1 ] || { echo "✗ codesign failed: $app"; exit 1; }
}

echo "==> build dictation helper (隔离进程)"
swift build -c release --product LingTypeDictationHelper > /dev/null

build_app LingTypeIME
build_app LingTypeHost

STAGE="dist/dmg/LingType"
rm -rf dist/dmg
mkdir -p "$STAGE"
cp -R "$DD/Build/Products/$CONFIG/LingTypeHost.app" "$STAGE/LingType.app"
cp -R "$DD/Build/Products/$CONFIG/LingTypeIME.app" "$STAGE/LingTypeIME.app"

cat > "$STAGE/安装 LingType.command" <<'INSTALLER'
#!/bin/bash
# LingType 一键安装：输入法 → ~/Library/Input Methods，宿主 → /Applications。
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
echo "==> 安装输入法…"
mkdir -p "$HOME/Library/Input Methods"
killall LingTypeIME 2>/dev/null
rm -rf "$HOME/Library/Input Methods/LingTypeIME.app"
ditto "$DIR/LingTypeIME.app" "$HOME/Library/Input Methods/LingTypeIME.app"
xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/LingTypeIME.app" 2>/dev/null
IME="$HOME/Library/Input Methods/LingTypeIME.app/Contents/MacOS/LingTypeIME"
"$IME" --register-input-source >/dev/null 2>&1 || true
"$IME" --enable-input-source >/dev/null 2>&1 || true

echo "==> 安装宿主 App…"
killall LingTypeHost 2>/dev/null
rm -rf /Applications/LingType.app
if cp -R "$DIR/LingType.app" /Applications/LingType.app 2>/dev/null; then
  :
else
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/LingType.app"
  cp -R "$DIR/LingType.app" "$HOME/Applications/LingType.app"
  echo "（已安装到 ~/Applications）"
fi
xattr -dr com.apple.quarantine /Applications/LingType.app 2>/dev/null || xattr -dr com.apple.quarantine "$HOME/Applications/LingType.app" 2>/dev/null
open -a /Applications/LingType.app 2>/dev/null || open -a "$HOME/Applications/LingType.app"

echo ""
echo "✅ 完成。"
echo "· 输入法若未出现在系统设置，请注销并重新登录，再到 键盘→输入法 添加 LingType。"
echo "· 首次截图/听写会请求 屏幕录制 / 麦克风 / 辅助功能 权限，请允许。"
echo ""
read -r -p "按回车关闭…" _
INSTALLER

cat > "$STAGE/卸载 LingType.command" <<'UNINSTALLER'
#!/bin/bash
set -u
killall LingTypeIME LingTypeHost 2>/dev/null
rm -rf "$HOME/Library/Input Methods/LingTypeIME.app"
rm -rf /Applications/LingType.app "$HOME/Applications/LingType.app"
echo "已卸载。如需彻底清除，可删除："
echo "  ~/Library/Application Support/LingType"
echo "  ~/Library/Input Methods/LingTypeIME.app"
read -r -p "按回车关闭…" _
UNINSTALLER

chmod +x "$STAGE/安装 LingType.command" "$STAGE/卸载 LingType.command"

cat > "$STAGE/请先读我.txt" <<'TXT'
LingType — 本地 AI 输入台（macOS · Apple Silicon）

安装：双击「安装 LingType.command」（若被 Gateway 拦截，右键 → 打开）。
安装后如需输入法：注销并重新登录，再到 系统设置 → 键盘 → 输入法 添加 LingType。
权限：首次截图/听写请允许 屏幕录制 / 麦克风 / 辅助功能。

卸载：双击「卸载 LingType.command」。
开源：https://github.com/stepsmeta/LingType （GPL-3.0）
TXT

echo "==> package prebuilt zips（install-prebuilt.sh 的下载源）"
mkdir -p dist
ditto -c -k --keepParent "$STAGE/LingType.app" dist/LingType-Host.zip
ditto -c -k --keepParent "$STAGE/LingTypeIME.app" dist/LingType-IME.zip

echo "==> create DMG"
rm -f dist/LingType.dmg
hdiutil create -volname "LingType" -srcfolder "$STAGE" -ov -format UDZO dist/LingType.dmg | tail -1
ls -lh dist/LingType.dmg dist/LingType-Host.zip dist/LingType-IME.zip