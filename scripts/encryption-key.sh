#!/usr/bin/env bash
# NEXT_SERVER_ACTIONS_ENCRYPTION_KEY の渡し方とキャッシュの再利用を確かめる
# 事前に `docker compose up -d` で Redis を起動しておく（最初に Redis の全データを消す）
set -euo pipefail
cd "$(dirname "$0")/.."
trap 'git checkout -- app/about/page.tsx' EXIT

step() { echo; echo "=================== $1"; }
K1=$(openssl rand -base64 32)
K2=$(openssl rand -base64 32)
K3=$(openssl rand -base64 32)
K4=$(openssl rand -base64 32)

# deploy <build 時のキー> <start 時のキー>（空文字なら渡さない）
# CLEAN=1 のときは .next を消してからビルドする（CI や Docker のまっさらなビルドを想定）
deploy() {
  local build_key=$1 start_key=$2
  if [ "${CLEAN:-0}" = 1 ]; then rm -rf .next; fi
  sed -i.bak -E "s/about v[0-9]+/about v$RANDOM/" app/about/page.tsx && rm app/about/page.tsx.bak
  env ${build_key:+NEXT_SERVER_ACTIONS_ENCRYPTION_KEY=$build_key} GREETING=hello \
    npx next build > build.log 2>&1
  echo "BUILD_ID: $(cat .next/BUILD_ID)"
  env ${start_key:+NEXT_SERVER_ACTIONS_ENCRYPTION_KEY=$start_key} GREETING=hello \
    npx next start -p 3000 > server.log 2>&1 &
  local pid=$!
  until curl -s -o /dev/null http://localhost:3000/about; do sleep 0.5; done
  ./scripts/show.sh
  grep '\[remote-cache\]' server.log || true
  kill $pid; wait $pid 2>/dev/null || true
}

docker compose exec -T redis redis-cli FLUSHALL > /dev/null

step "1. キー K1 を build と start の両方に渡す"
deploy "$K1" "$K1"
step "2. 同じキー K1 で、無関係なページだけを変えてデプロイ"
deploy "$K1" "$K1"
step "3. 別のキー K2 を build と start の両方に渡す"
deploy "$K2" "$K2"
step "4. 別のキー K3 を build にだけ渡す（start には渡さない）"
deploy "$K3" ""
step "5. さらに別のキー K4 を build にだけ渡す（start には渡さない）"
deploy "$K4" ""
step "6. 同じキー K4 を build にだけ渡し、無関係なページだけを変えてデプロイ"
deploy "$K4" ""
step "7. キーを設定せず、.next を消してからデプロイ"
CLEAN=1 deploy "" ""
step "8. キーを設定せず、.next を消してからもう一度デプロイ"
CLEAN=1 deploy "" ""
step "9. 手順5・6と同じキー K4 を build にだけ渡し、.next を消してからデプロイ"
CLEAN=1 deploy "$K4" ""
step "10. 同じキー K4 を build と start の両方に渡す（渡し方だけを変える）"
deploy "$K4" "$K4"
