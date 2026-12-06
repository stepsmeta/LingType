#!/bin/bash
# 免编译安装：从 GitHub Release 下载预构建包并安装（Agent 友好，无需 Xcode）。
# 用法：./scripts/install-prebuilt.sh [版本tag，默认 latest]
set -euo pipefail
REPO="stepsmeta/LingType"
TAG="${1:-latest}"
BASE="https://github.com/$REPO/releases/latest/download"
if [ "$TAG" != "latest" ]; then
  BASE="https://github.com/$REPO/releases/download/$TAG"
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
echo "==> 下载预构建包 ($TAG)"
curl -fL --retry 3 -o "$TMP/host.zip" "$BASE/LingType-Host.zip"
curl -fL --retry 3 -o "$TMP/ime.zip" "$BASE/LingType-IME.zip"
ditto -x -k "$TMP/host.zip" "$TMP/host"
ditto -x -k "$TMP/ime.zip" "$TMP/ime"

echo "==> 安装输入法 → ~/Library/Input Methods"
mkdir -p "$HOME/Library/Input Methods"
killall LingTypeIME 2>/dev/null || true
rm -rf "$HOME/Library/Input Methods/LingTypeIME.app"
ditto "$TMP/ime/LingTypeIME.app" "$HOME/Library/Input Methods/LingTypeIME.app"
xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/LingTypeIME.app" 2>/dev/null || true
IME="$HOME/Library/Input Methods/LingTypeIME.app/Contents/MacOS/LingTypeIME"
"$IME" --register-input-source || true
"$IME" --enable-input-source || true

echo "==> 安装宿主 → /Applications"
killall LingTypeHost 2>/dev/null || true
rm -rf /Applications/LingType.app
if ! cp -R "$TMP/host/LingType.app" /Applications/LingType.app 2>/dev/null; then
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/LingType.app"
  cp -R "$TMP/host/LingType.app" "$HOME/Applications/LingType.app"
fi
xattr -dr com.apple.quarantine /Applications/LingType.app 2>/dev/null || true
open -a /Applications/LingType.app 2>/dev/null || open -a "$HOME/Applications/LingType.app"

echo ""
echo "✅ 安装完成。"
echo "· 若输入法未出现：注销重登后在 系统设置 → 键盘 → 输入法 添加 LingType。"
echo "· 首次截图/听写请允许 屏幕录制 / 麦克风 / 辅助功能 权限。"
"$IME" --list-input-sources || true