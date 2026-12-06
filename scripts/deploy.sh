#!/usr/bin/env bash
# 「デプロイ」を再現する: 本番ビルド → next start → トップページに 1 回アクセス → 停止
# 使い方: GREETING=hello ./scripts/deploy.sh [next build に渡す追加オプション]
set -euo pipefail
cd "$(dirname "$0")/.."

npx next build "$@" > build.log 2>&1
echo "BUILD_ID: $(cat .next/BUILD_ID)"

npx next start -p 3000 > server.log 2>&1 &
PID=$!
trap 'kill $PID 2>/dev/null || true' EXIT
until curl -s -o /dev/null http://localhost:3000/about; do sleep 0.5; done

./scripts/show.sh
grep '\[remote-cache\]' server.log || true
