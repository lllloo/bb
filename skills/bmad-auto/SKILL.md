---
name: bmad-auto
description: 在 BMad 專案裡把票樹上可開工的票一次派給其他 agent 無人值守建置：由 BMad 的 bmad-agent-dev 挑票、讀結果、回報，worker 改用 Herdr 各開 worktree 平行派出去。只在使用者輸入 /bmad-auto（plugin 安裝為 /bb:bmad-auto），或明講要把可開工的票都派下去時使用；只建一則票、不在 Herdr 裡、或專案沒有 BMad 票樹時不要用。
disable-model-invocation: true
---

# bmad-auto：把可開工的票都派下去

把 BMad 原廠的無人值守流程（`bmad-agent-dev`）接上 `herdr-delegate`：票怎麼挑、結果怎麼讀、怎麼回報照原廠，worker 怎麼起照 `herdr-delegate`，各線在自己的 worktree 平行跑。

本檔只負責把兩邊接起來，細節看那兩邊與當下的狀況。使用者用引數指定的（範圍、線數、要不要整併）優先。

## 前提

缺哪一項就說明並停下：

- 在 Herdr 裡（`HERDR_ENV=1`）。
- 專案有 BMad 票樹（`_bmad/method/scripts/tickets.py`），並裝了 `bmad-agent-dev` 與 `bmad-build-auto`。
- `_bmad/` 與票樹都進了版控：worktree 裡只有進版控的檔案。

## 做法

1. 讀完 `../herdr-delegate/SKILL.md`。讀不到就停下，告訴使用者缺 `herdr-delegate`：派工的機制都在那裡，不在這裡另寫一套。
2. 載入專案的 `bmad-agent-dev` skill，請它把可開工的票無人值守跑完，連同使用者的引數。
3. 照它的無人值守流程做到回報為止，與下一節不合的地方以下一節為準。

## 與那兩邊不同的地方

- 各線平行跑。原廠一次只起一個 worker，是因為每次執行都要乾淨的工作樹；這裡每條線照 `herdr-delegate` 有自己的 worktree 與分支。所以可開工的票一次取齊，哪些各開一條線、哪些併成一條線依序做、同時跑幾條，自己判斷。
- 列出清單後直接派，不等使用者確認：使用者啟動本 skill 就是同意。有疑慮時仍可以先問。
- 沒有人在場。要人核可才能往下走的票，跳過並列進回報，不停下來等；交辦內容也要告訴對方，要人決定的事寫進回報、照保守預設繼續，不在畫面上等人回答。
- 回報時把各線的待決事項合成一份，同一題只列一次。預設到這裡就停，不合併。

## 容易漏掉的

- 對方的 plan 與票的狀態寫在它自己的 worktree 與分支裡，主 checkout 看不到。讀結果要去 worktree 讀；併回基底之前，後續的票也不會變成可開工，這一點要告訴使用者。
- 對同一條線再送一次時換新的回報檔：等待腳本看到舊的回報檔就會當成做完。
