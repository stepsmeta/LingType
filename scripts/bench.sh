#!/bin/bash
# M0 跑分：Qwen3.5-0.8B-4bit 端侧推理指标（加载/TTFT/生成速度/内存）。
# 注意：MLX 的 Metal shader 只能由 xcodebuild 编译（SwiftPM CLI 不支持），故走 xcodebuild。
# 前置（一次性）：xcodebuild -downloadComponent MetalToolchain
# 国内网络：依赖用 scripts/local-mirrors.sh；模型下载走 hf-mirror。
set -euo pipefail
cd "$(dirname "$0")/.."

export HF_ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
export LINGTYPE_MODEL="${LINGTYPE_MODEL:-mlx-community/Qwen3.5-0.8B-4bit}"

echo "==> build (Release, xcodebuild for Metal shaders)"
xcodebuild -scheme LingTypeBench -configuration Release \
  -derivedDataPath build-bench \
  -destination 'platform=macOS,arch=arm64' \
  -skipMacroValidation build 2>&1 | tail -2

echo "==> run benchmark (model: $LINGTYPE_MODEL, endpoint: $HF_ENDPOINT)"
cd build-bench/Build/Products/Release
./LingTypeBench