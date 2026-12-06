import { cacheLife } from "next/cache";

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// C: 環境変数を変数経由で（動的に）読む
export async function getDynamicEnv(name: string) {
  "use cache: remote";
  cacheLife("days");
  await sleep(1000);
  return { value: process.env[name] ?? "(unset)", generatedAt: new Date().toISOString() };
}
