#!/usr/bin/env bash
# 記事の検証手順をまとめて実行する。変更したファイルは最後に git で元に戻す
# 事前に `docker compose up -d` で Redis を起動しておく
set -euo pipefail
cd "$(dirname "$0")/.."
trap 'git checkout -- app/about/page.tsx lib/format.ts' EXIT

step() { echo; echo "=================== $1"; }

docker compose exec -T redis redis-cli FLUSHALL > /dev/null

step "1. 初回デプロイ (GREETING=hello)"
GREETING=hello ./scripts/deploy.sh

step "2. キャッシュ関数と無関係なページだけを変更してデプロイ"
sed -i.bak 's/about v1/about v2/' app/about/page.tsx && rm app/about/page.tsx.bak
GREETING=hello ./scripts/deploy.sh

step "3. lib/format.ts（A と D が import）だけを変更してデプロイ"
printf '// changed\n' >> lib/format.ts
GREETING=hello ./scripts/deploy.sh

step "4. コードはそのまま、GREETING=bye でデプロイ"
GREETING=bye ./scripts/deploy.sh

step "5. GREETING=hello に戻してデプロイ"
GREETING=hello ./scripts/deploy.sh

step "6. ビルドせず、GREETING=bye で再起動だけする"
GREETING=bye npx next start -p 3000 > server.log 2>&1 &
PID=$!
until curl -s -o /dev/null http://localhost:3000/about; do sleep 0.5; done
./scripts/show.sh
grep '\[remote-cache\]' server.log || true
kill $PID

step "7. webpack でビルドしてデプロイ (2 回)"
GREETING=hello ./scripts/deploy.sh --webpack
sed -i.bak 's/about v2/about v3/' app/about/page.tsx && rm app/about/page.tsx.bak
GREETING=hello ./scripts/deploy.sh --webpack
