import type { NextConfig } from "next";
import path from "node:path";

const nextConfig: NextConfig = {
  cacheComponents: true,
  cacheHandlers: {
    // 'use cache: remote' の保存先を Redis にする（検証用の最小実装）
    remote: path.resolve("./cache-handlers/redis-handler.mjs"),
  },
};

export default nextConfig;
