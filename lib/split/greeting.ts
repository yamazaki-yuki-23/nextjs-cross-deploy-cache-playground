import { cacheLife } from "next/cache";

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// E: B と同じ処理を別ファイルに置いたもの
export async function getGreetingSplit() {
  "use cache: remote";
  cacheLife("days");
  await sleep(1000);
  return { greeting: process.env.GREETING ?? "(unset)", generatedAt: new Date().toISOString() };
}
