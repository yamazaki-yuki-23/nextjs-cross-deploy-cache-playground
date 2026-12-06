import { cacheLife } from "next/cache";
import { formatTime } from "./format";

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// A: 環境変数を読まず、lib/format.ts を import している
export async function getReport() {
  "use cache: remote";
  cacheLife("days");
  await sleep(1000); // 遅い API 呼び出しの代わり
  return { generatedAt: formatTime(new Date()) };
}

// B: 環境変数 GREETING を名前で読む（A と同じファイル）
export async function getGreeting() {
  "use cache: remote";
  cacheLife("days");
  await sleep(1000);
  return { greeting: process.env.GREETING ?? "(unset)", generatedAt: new Date().toISOString() };
}
