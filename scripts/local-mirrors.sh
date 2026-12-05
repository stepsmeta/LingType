#!/bin/bash
# 网络受限环境专用：把 SPM 依赖通过 codeload tarball 做成带 tag 的本地 git 仓库，
# 并用 SPM mirror 重定向（写入 .swiftpm/configuration/mirrors.json，仅本项目生效）。
# 仅当 GitHub git 协议不可达时需要；正常网络环境直接 swift package resolve 即可。
#
# 版本组合（Swift 6.2 工具链实测）：
#   mlx-swift-lm 3.33.0 + mlx-swift 0.33.0（manifest tools 6.3 → 本地降级为 6.2，见 patch_tools）
#   swift-transformers 1.4.0 / swift-huggingface 1.0.1 / swift-syntax 603.0.2 / yyjson 0.13.0
set -uo pipefail
cd "$(dirname "$0")/.."

patch_tools() {
  # mlx-swift 上游 manifest 声明 tools 6.3，(experimentalCGen) 无实际调用；
  # Swift 6.2 工具链下需降级版本头，否则 SwiftPM 拒绝解析。
  local dir="$1"
  python3 - "$dir/Package.swift" <<'EOF'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('// swift-tools-version: 6.3;(experimentalCGen)', '// swift-tools-version: 6.2', 1)
open(p, 'w').write(s)
EOF
}

mirror() {
  local slug="$1" tag="$2" name patch="${3:-}"
  name="$(basename "$slug")"
  local dir="vendor/mirrors/$name" tgz="/tmp/mirror-$name.tgz"
  echo "== mirror $slug @ $tag"
  rm -rf "$dir"; mkdir -p "$dir"
  local ok=0
  for i in 1 2 3 4 5; do
    if curl -sL --max-time 300 -o "$tgz" \
        "https://codeload.github.com/$slug/tar.gz/refs/tags/$tag" \
        && tar tzf "$tgz" >/dev/null 2>&1; then ok=1; break; fi
    echo "   retry $i"; sleep 3
  done
  if [ "$ok" != 1 ]; then echo "   ✗ download failed: $slug"; return 1; fi
  tar xzf "$tgz" -C "$dir" --strip-components=1
  [ "$patch" = "tools62" ] && patch_tools "$dir"
  ( cd "$dir" \
    && git init -q \
    && git add -A \
    && git -c user.name=lingtype -c user.email=dev@lingtype.local commit -qm "mirror $tag" \
    && git tag "$tag" )
  swift package config set-mirror --original "https://github.com/$slug" \
    --mirror "file://$PWD/$dir" 2>/dev/null
  swift package config set-mirror --original "https://github.com/$slug.git" \
    --mirror "file://$PWD/$dir" 2>/dev/null
  echo "   ✓ $dir"
}

mirror ml-explore/mlx-swift-lm 3.33.0
mirror ml-explore/mlx-swift 0.33.0 tools62
mirror huggingface/swift-transformers 1.4.0
mirror huggingface/swift-huggingface 1.0.1
mirror huggingface/swift-jinja 3.3.0
mirror huggingface/swift-xet 1.1.1
mirror apple/swift-collections 1.7.7
mirror apple/swift-crypto 4.5.2
mirror apple/swift-asn1 1.7.6
mirror swiftlang/swift-syntax 603.0.2
mirror ibireme/yyjson 0.13.0
mirror mattt/EventSource 1.6.1
mirror mattt/Replay 1.1.2
mirror apple/swift-numerics 1.1.1
mirror apple/swift-argument-parser 1.8.2
mirror swiftlang/swift-docc-plugin 1.5.0
swift package config set-mirror --original "https://github.com/apple/swift-docc-plugin" \
  --mirror "file://$PWD/vendor/mirrors/swift-docc-plugin" 2>/dev/null

# mlx-swift 的 MLX C++ 核心是 git submodule（tarball 不含），需按 tag 对应 commit 补入：
#   mlx   36969c094354086e15d2a327a9c50feb20b9cf11 → Source/Cmlx/mlx
#   mlx-c a26f2d584a14ec619ae8db9a09be03becd47598a → Source/Cmlx/mlx-c
# 提示：若重新打 tag 导致 SPM 报 "does not match previously recorded value"，
# 删除 ~/Library/org.swift.swiftpm/security/fingerprints/<pkg>-*.json 后重试。
echo "== done =="