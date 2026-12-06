import { Suspense } from "react";
import { connection } from "next/server";
import { getGreeting, getReport } from "@/lib/data";
import { getDynamicEnv } from "@/lib/dynamic-env";
import { getGreetingSplit } from "@/lib/split/greeting";
import { getReportSplit } from "@/lib/split/report";

async function Results() {
  await connection(); // ビルド時ではなく、リクエストごとに実行させる
  const [a, b, c, d, e] = await Promise.all([
    getReport(),
    getGreeting(),
    getDynamicEnv("GREETING"),
    getReportSplit(),
    getGreetingSplit(),
  ]);
  return (
    <ul>
      <li id="a">A getReport (lib/data.ts): {a.generatedAt}</li>
      <li id="b">B getGreeting (lib/data.ts): {b.generatedAt} {b.greeting}</li>
      <li id="c">C getDynamicEnv (lib/dynamic-env.ts): {c.generatedAt} {c.value}</li>
      <li id="d">D getReportSplit (lib/split/report.ts): {d.generatedAt}</li>
      <li id="e">E getGreetingSplit (lib/split/greeting.ts): {e.generatedAt} {e.greeting}</li>
    </ul>
  );
}

export default function Page() {
  return (
    <main>
      <h1>cross-deployment cache playground</h1>
      <Suspense fallback={<p>loading...</p>}>
        <Results />
      </Suspense>
    </main>
  );
}
