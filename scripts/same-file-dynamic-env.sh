#!/usr/bin/env bash
# 環境変数を動的に読む関数を A・B と同じ lib/data.ts に置くと、
# manifest の durability（デプロイをまたいで再利用するための記録）がファイルごと消えることを確かめる
# Redis は使わない。変更した lib/data.ts は最後に git で元に戻す
set -euo pipefail
cd "$(dirname "$0")/.."
trap 'git checkout -- lib/data.ts' EXIT

show() {
  node -e 'const m=require("./.next/server/server-reference-manifest.json");for(const v of Object.values(m.node)){const d=v.durability&&Object.values(v.durability)[0];console.log(v.filename.padEnd(22),d?"codeHash: "+d.codeHash.slice(0,8)+"…":"（記録なし）")}' | sort
}

echo "=== C を lib/dynamic-env.ts に分けた状態（リポジトリの初期状態）"
GREETING=hello npx next build > build.log 2>&1
show

cat >> lib/data.ts <<'TS'

// C と同じ処理を lib/data.ts に追加する
export async function getDynamicEnvSameFile(name: string) {
  "use cache: remote";
  cacheLife("days");
  return { value: process.env[name] ?? "(unset)" };
}
TS

echo
echo "=== 環境変数を動的に読む関数を lib/data.ts に追加した状態"
GREETING=hello npx next build > build.log 2>&1
show
