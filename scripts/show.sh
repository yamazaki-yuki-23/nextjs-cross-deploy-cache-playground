#!/usr/bin/env bash
# トップページを取得し、各関数の結果（generatedAt と読んだ環境変数）だけを表示する
curl -s http://localhost:3000/ | grep -oE '<li id="[a-z]+">[^<]*(<!-- -->[^<]*)*' | sed -E 's/<li id="[a-z]+">//; s/<!-- -->//g'
