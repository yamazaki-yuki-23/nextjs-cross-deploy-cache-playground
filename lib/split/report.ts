import { cacheLife } from "next/cache";
import { formatTime } from "../format";

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// D: A と同じ処理を別ファイルに置いたもの
export async function getReportSplit() {
  "use cache: remote";
  cacheLife("days");
  await sleep(1000);
  return { generatedAt: formatTime(new Date()) };
}
