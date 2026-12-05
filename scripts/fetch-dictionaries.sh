#!/bin/bash
# 获取/更新 rime-ice 词库（GPL-3.0，与本项目兼容）。
# 仓库已内置核心词库；此脚本用于更新到上游最新或补全 ext/tencent 大词库。
set -uo pipefail
cd "$(dirname "$0")/.."
DEST="Sources/LingTypeEngine/Dictionary"
mkdir -p "$DEST"

fetch_blob() {
  local path="$1" name="$2"
  local sha
  sha=$(curl -s --max-time 60 -H "User-Agent: lingtype" \
    "https://api.github.com/repos/iDvel/rime-ice/contents/$path" \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['sha'])" 2>/dev/null)
  [ -z "$sha" ] && { echo "✗ 无法获取 $path sha"; return 1; }
  for i in 1 2 3 4 5; do
    curl -s --max-time 400 -H "User-Agent: lingtype" \
      "https://api.github.com/repos/iDvel/rime-ice/git/blobs/$sha" -o /tmp/blob.json \
      && python3 -c "
import json,base64
d=json.load(open('/tmp/blob.json'))
open('$DEST/$name','wb').write(base64.b64decode(d['content']))
print('✓ $name')
" 2>/dev/null && return 0
    sleep 3
  done
  echo "✗ $name 下载失败"
}

fetch_blob cn_dicts/8105.dict.yaml 8105.dict.yaml
fetch_blob cn_dicts/41448.dict.yaml 41448.dict.yaml
fetch_blob cn_dicts/base.dict.yaml base.dict.yaml
fetch_blob cn_dicts/others.dict.yaml others.dict.yaml
# 可选大词库（取消注释）：
# fetch_blob cn_dicts/ext.dict.yaml ext.dict.yaml
# fetch_blob cn_dicts/tencent.dict.yaml tencent.dict.yaml
echo "完成。重新构建即可生效。"