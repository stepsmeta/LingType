#!/bin/bash
# 发布构建：Release + Developer ID 签名 + 公证 + staple。
# 前置（一次性）：
#   1. developer.apple.com → Certificates → + → Developer ID Application（需 Account Holder 角色）
#      生成 CSR 上传 → 下载安装到钥匙串。本机当前只有 Apple Development/Distribution，缺这张。
#   2. xcrun notarytool store-credentials AC_PASSWORD --apple-id <id> --team-id <team> --password <app-specific-password>
# 用法：./scripts/release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${LINGTYPE_SIGN_IDENTITY:-Developer ID Application}"
NOTARY_PROFILE="${LINGTYPE_NOTARY_PROFILE:-AC_PASSWORD}"

if ! security find-identity -v -p codesigning | grep -q "Developer ID Application"; then
  echo "✗ 未找到 Developer ID Application 证书。"
  echo "  请先在 developer.apple.com 创建（Account Holder 角色），或本地开发改用 ./scripts/install.sh"
  exit 1
fi

xcodegen generate
for scheme in LingTypeIME LingTypeHost; do
  echo "==> build $scheme (Release)"
  xcodebuild -project LingType.xcodeproj -scheme "$scheme" \
    -configuration Release -derivedDataPath build CODE_SIGNING_ALLOWED=NO build | tail -2
  app="build/Build/Products/Release/$scheme.app"
  xattr -cr "$app"
  # Hardened Runtime + 时间戳（公证硬性要求）；嵌套 dylib/framework 后续接入 MLX 时逐一签
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$app"
  echo "==> notarize $scheme"
  ditto -c -k --keepParent "$app" "build/$scheme.zip"
  xcrun notarytool submit "build/$scheme.zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  echo "    done: $app"
done

echo "发布产物在 build/Build/Products/Release/。上传 GitHub Releases + 更新 Homebrew tap + Sparkle appcast。"