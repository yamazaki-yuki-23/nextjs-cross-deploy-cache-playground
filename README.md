# nextjs-cross-deploy-cache-playground

Next.js 16.5 で入ったクロスデプロイキャッシュ（`'use cache: remote'` のキャッシュをデプロイ後も再利用する機能）を、セルフホスト環境で確かめるためのリポジトリです。

`next build` → `next start` を「1 回のデプロイ」とみなします。ファイルや環境変数を変えながらデプロイを繰り返し、前回のキャッシュが再利用されるかを Redis のキャッシュハンドラのログで確認します。

## 環境

- Next.js 16.5.0（`next build` の既定の Turbopack でビルド）
- React 19.3.1
- Node.js 26.12.0（キャッシュハンドラの `.ts` を Node.js の型除去でそのまま読み込むため、22.18 以降が必要）
- Redis 8.6.1（検証時点の Docker の `redis:alpine` イメージ）

## 構成

| ファイル | 内容 |
|---|---|
| `next.config.ts` | `cacheComponents: true` と、`remote` 用のキャッシュハンドラを設定 |
| `cache-handlers/redis-handler.ts` | Redis に保存する最小限のキャッシュハンドラ（TypeScript）。`HIT` / `MISS` / `SET` をログに出す。タグによる再検証は実装していない |
| `lib/data.ts` | A `getReport`（`lib/format.ts` を import）と B `getGreeting`（`process.env.GREETING` を読む）を同じファイルに置いたもの |
| `lib/dynamic-env.ts` | C `getDynamicEnv`。`process.env[name]` で環境変数を動的に読む |
| `lib/split/report.ts`、`lib/split/greeting.ts` | A・B と同じ処理を 1 ファイル 1 関数に分けた D・E |
| `app/page.tsx` | A〜E を呼び、それぞれの `generatedAt`（キャッシュを作った時刻）を表示する |
| `app/about/page.tsx` | キャッシュ関数と無関係なページ |

各関数は 1 秒待ってから値を返します。`generatedAt` が前のデプロイと同じなら、キャッシュが再利用されています。

## 実行方法

```bash
npm install
docker compose up -d          # Redis を起動
./scripts/scenario.sh         # 記事の検証手順をまとめて実行
./scripts/encryption-key.sh   # NEXT_SERVER_ACTIONS_ENCRYPTION_KEY の検証
./scripts/same-file-dynamic-env.sh  # 同じファイルで環境変数を動的に読む場合（Redis は使わない）
```

`scenario.sh` と `encryption-key.sh` は、最初に Redis の全データを `FLUSHALL` で消します。

`scripts/scenario.sh` は次の順にデプロイします。途中で変更したファイルは最後に `git checkout` で元に戻します。

1. 初回デプロイ（`GREETING=hello`）
2. `app/about/page.tsx` だけを変更してデプロイ
3. `lib/format.ts` だけを変更してデプロイ
4. コードはそのままで `GREETING=bye` にしてデプロイ
5. `GREETING=hello` に戻してデプロイ
6. ビルドせず、`GREETING=bye` で `next start` だけをやり直す

1 回だけデプロイしたい場合は `GREETING=hello ./scripts/deploy.sh` を実行します。

## 結果

| 手順 | A data.ts | B data.ts（env） | C 動的 env | D 分割 | E 分割（env） |
|---|---|---|---|---|---|
| 2. 無関係な変更 | 再利用 | 再利用 | 作り直し | 再利用 | 再利用 |
| 3. `lib/format.ts` を変更 | 作り直し | 作り直し | 作り直し | 作り直し | 再利用 |
| 4. `GREETING=bye` | 作り直し | 作り直し | 作り直し | 再利用 | 作り直し |
| 5. `GREETING=hello` に戻す | 再利用 | 再利用 | 作り直し | 再利用 | 再利用 |
| 6. 再起動のみ `GREETING=bye` | 再利用 | 再利用 | 再利用（値は `hello` のまま） | 再利用 | 再利用 |

ビルド結果の `.next/server/server-reference-manifest.json` を見ると、キャッシュ関数ごとに `durability`（コードのハッシュと、読む環境変数の名前）が記録されています。`lib/data.ts` の A と B は同じ値を共有しており、ファイル単位で判定されていることが分かります。

```bash
npx next build
node -e 'const m=require("./.next/server/server-reference-manifest.json");for(const v of Object.values(m.node))console.log(v.filename,JSON.stringify(v.durability))'
```

### 暗号化キーの検証（`scripts/encryption-key.sh`）

`NEXT_SERVER_ACTIONS_ENCRYPTION_KEY` を変えながら、無関係なページだけを変えてデプロイします。

| 手順 | A | B | C | D | E |
|---|---|---|---|---|---|
| 2. 同じキーを build と start に渡す | 再利用 | 再利用 | 作り直し | 再利用 | 再利用 |
| 3. 別のキーを build と start に渡す | 作り直し | 作り直し | 作り直し | 作り直し | 作り直し |
| 5. 別のキーを build にだけ渡す | 作り直し | 作り直し | 作り直し | 作り直し | 作り直し |
| 6. 同じキーを build にだけ渡す | 再利用 | 再利用 | 作り直し | 再利用 | 再利用 |
| 7・8. キーを設定せず、`.next` を消してからデプロイ | 作り直し | 作り直し | 作り直し | 作り直し | 作り直し |
| 9. 手順5・6と同じキーを build にだけ渡し、`.next` を消してからデプロイ | 再利用 | 再利用 | 作り直し | 再利用 | 再利用 |
| 10. 同じキーを build と start の両方に渡す（渡し方だけを変える） | 作り直し | 作り直し | 作り直し | 作り直し | 作り直し |

キーを build にだけ渡した場合も、値が変わるとキャッシュは作り直しになりました。キーを設定しない場合は、自動で作られたキーが `.next/cache/.rscinfo` に保存されて次のビルドで使い回されます。そのため `.next` を消すと（CI や Docker のまっさらなビルドと同じ状態）、毎回作り直しになります。また、キーの値が同じでも、`next start` に渡すかどうかを変えると作り直しになります。

## 関連記事

- Qiita: （公開後にリンクを追記）
