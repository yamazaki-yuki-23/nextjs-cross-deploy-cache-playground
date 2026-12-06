// 'use cache: remote' 用の最小限の Redis キャッシュハンドラ（検証用。本番利用は想定していない）
// - タグによる再検証（revalidateTag など）は実装していない
// - キャッシュキーは長いので、ログには SHA-256 の先頭 12 文字だけを出す
// - next start はこのファイルをビルドせずに import する。Node.js の型除去（v22.18 以降は既定で有効）で動かすため、
//   enum など型除去で消せない構文は使わない
import { createHash } from "node:crypto";
import { createClient } from "redis";
import type { CacheEntry, CacheHandler } from "next/dist/server/lib/cache-handlers/types";

type StoredEntry = Omit<CacheEntry, "value"> & { value: string };

const client = createClient({ url: process.env.REDIS_URL ?? "redis://localhost:6379" });
client.on("error", (err: Error) => console.error("[remote-cache] redis error:", err.message));
// ビルド中に Redis へ接続しないよう、最初に使うときに接続する
let connecting: Promise<unknown> | undefined;
const connect = () => (connecting ??= client.connect());
const pending = new Map<string, Promise<void>>();

const short = (key: string) => createHash("sha256").update(key).digest("hex").slice(0, 12);
const log = (...args: unknown[]) => console.log("[remote-cache]", ...args);

async function streamToBuffer(stream: ReadableStream<Uint8Array>): Promise<Buffer> {
  const chunks: Uint8Array[] = [];
  for await (const chunk of stream) chunks.push(chunk);
  return Buffer.concat(chunks);
}

const handler: CacheHandler = {
  async get(cacheKey) {
    await pending.get(cacheKey);
    await connect();
    const raw = await client.get(`use-cache:${cacheKey}`);
    if (!raw) {
      log("MISS", short(cacheKey));
      return undefined;
    }
    const { value, ...meta }: StoredEntry = JSON.parse(raw);
    log("HIT ", short(cacheKey));
    const bytes = Buffer.from(value, "base64");
    return {
      ...meta,
      value: new ReadableStream<Uint8Array>({
        start(controller) {
          controller.enqueue(new Uint8Array(bytes));
          controller.close();
        },
      }),
    };
  },

  async set(cacheKey, pendingEntry) {
    const task = (async () => {
      const entry = await pendingEntry;
      const value = await streamToBuffer(entry.value);
      await connect();
      const stored: StoredEntry = { ...entry, value: value.toString("base64") };
      await client.set(
        `use-cache:${cacheKey}`,
        JSON.stringify(stored),
        // expire が Infinity（時間で期限切れにならない）のときは TTL を付けない
        Number.isFinite(entry.expire) ? { EX: Math.max(1, Math.ceil(entry.expire)) } : {},
      );
      log("SET ", short(cacheKey));
    })();
    pending.set(cacheKey, task);
    try {
      await task;
    } finally {
      pending.delete(cacheKey);
    }
  },

  async refreshTags() {},
  async getExpiration() {
    return 0;
  },
  async updateTags() {},
};

export default handler;
