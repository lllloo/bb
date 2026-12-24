# bb

個人工作流，包成一包 plugin。內容是 [Agent Skills](https://agentskills.io)，一 skill 一目錄：`skills/<name>/SKILL.md`。

| skill | 說明 |
|---|---|
| `wt` | 為一件工作開獨立的 git worktree 與分支並準備環境，也能列出與移除 |
| `herdr-delegate` | 用 Herdr 把一件或多件事派給新開的 agent：每件事一個分頁，會改檔的各在獨立的 worktree，等它們做完並收回結果，說要併時再整併驗證、併回基底 |
| `orca-delegate` | 用 Orca 把一件或多件事派給新開的 worker：派前逐件確認工作與模型，會改檔的各在 Orca 開的 worktree，收回結果，說要併時再整併驗證、併回基底 |
| `bmad-auto` | 在 BMad 專案裡把票樹上可開工的票派給其他 agent 無人值守建置並持續做：開始前把有彈性的事問一次，分線、各開 worktree 派出去，各線做完就收、審查、分批整併驗證後併回本機基底，空位補上下一張；待決事項彙整成一份 |
| `ask-pm` | 把要 PM 決定的問題整理成可以直接貼的訊息、一頁提問頁，或一份放進專案讓 PM 自己問 AI 的題目檔；提問頁能開給同一個區網的人看 |
| `talk` | 另開一個 session 讓自己進去談一件事，主 agent 繼續做原本的事；談完對方把決定整理成一份送回來，session 說收才收 |
| `ask-me` | 把等自己決定的事在對話裡一題一題問完：每題先講現況與例子，畫面有差別的先開圖，全部問完再一起處理 |
| `reflect` | 回頭看實際跑過的紀錄，找出既有的 skill 哪裡該改，每條附次數與原文，一次談一項，同意才改 |
| `automate` | 翻自己最近打的訊息，找出反覆手動在做、卻沒有 skill 在管的事，分清楚該新增 skill 還是放全域指示，每條附次數與原文，一次談一支，同意才寫檔 |
| `correct` | 找出 agent 在專案裡反覆犯的錯，改成讓它做不到；做法沿用 pstack 的 correct，只補先列清單、一次談一項、同意才改 |
| `git-tidy` | 整理還沒送出去的 commit：看目前的狀態自行判斷要不要 rebase、壓平，做完回報；合併與 push 要另外講 |
| `test` | 專案的測試怎麼跑：這個階段該跑哪些、平行數開多少、回報寫什麼；也能評估測試怎麼跑比較省時間，同意後寫進專案文件 |

### `bmad-auto` 的前提

要在 [Herdr](https://github.com/herdrdev/herdr) 或 Orca 裡執行，專案要有 BMad 的票樹（`_bmad/method/scripts/tickets.py`）並裝了 `bmad-agent-dev` 與 `bmad-build-auto`，`_bmad/` 與票樹要進版控。挑票、讀結果、回報由 `bmad-agent-dev` 做，派工的機制在 Herdr 裡照 `herdr-delegate`、在 Orca 裡照 `orca-delegate`，所以用哪一邊就要一起裝那一支。

### `correct` 的前提

要裝有 [pstack](https://github.com/cursor/plugins/tree/main/pstack)：找錯、選做法、證明擋得住都照它的 `correct`，本 skill 只寫與它不同的地方。沒裝時會說明並停下。

### `herdr-delegate` 的前提

要在 [Herdr](https://github.com/herdrdev/herdr) 裡執行。操作 Herdr 的語法與安全規則沿用官方的 `herdr` skill，沒安裝時會改讀 `herdr --skill` 印出的內容。開 worktree 時照 `wt`。會跑測試的交辦會接上 `test` 的規則檔，沒裝 `test` 時只帶一句「只跑自己改到的測試」。

### `orca-delegate` 的前提

要在 Orca 裡執行。派工、等待、提問的機制沿用 Orca 的 `orchestration` skill（`orca skills get orchestration` 印出的版本），本 skill 只補確認、選模型、交辦規則、收結果與併回。worktree 由 Orca 開；準備環境與移除前的檢查照 `wt`，所以 `wt` 要一起裝。會跑測試的交辦會接上 `test` 的規則檔。

## 參考

這個專案是參考 [pstack](https://github.com/cursor/plugins/tree/main/pstack) 的想法做的：把自己的工作流整理成一包 skill，再照實際用的狀況調整。內容是照自己的做法寫的，不是 pstack 的翻譯。

## 安裝

### Claude Code（plugin，整包）

```
/plugin install bb --marketplace lllloo/bb
```

裝完的指令帶前綴 `bb:`，例如 `/bb:wt`。skill 都不會自動啟動，要打指令才會執行。

更新：

```
claude plugin marketplace update bb
claude plugin update bb@bb
```

`plugin.json` 不寫 `version`，以 commit 為版本，push 後更新即生效。

### 其他工具（`npx skills`，逐支）

```
npx skills add lllloo/bb -g --skill <name>
```

實體落在 `~/.agents/skills/<name>/`，各工具的探索點 symlink 由 `npx skills` 自建。更新走 `npx skills update -g`。

同一台機器的 Claude Code 兩種方式擇一，都裝會同時出現 `/wt` 與 `/bb:wt`。
