---
name: wt
description: 為一件工作開獨立的 git worktree 與分支，並準備好能工作的環境；也能列出與移除。只在使用者輸入 /wt，或明講要開、列出、移除 worktree 時使用；使用者沒提到 worktree 時不要自行開。
disable-model-invocation: true
---

# wt：開 git worktree

一件工作一個 worktree、一條分支，和主 checkout 互不干擾。專案的 `AGENTS.md`、`CLAUDE.md`、`README` 或 `scripts/` 對 worktree 有規定或腳本時照專案的，本檔只補專案沒寫的部分。

- `/wt <短名或要做的事>`：開。
- `/wt`：列出每個 worktree 的路徑、分支、有無未提交變更、是否已合回。
- `/wt rm <短名>`：移除。

合回整合分支不在本檔範圍，照專案的流程或使用者當下的指示做。

列出與移除要知道每條分支的整合分支：優先用使用者這次指定的，否則逐支讀取 `git config --local --get "branch.<分支>.wt-base"`。記錄必須是指向其他現存分支的完整 ref：指向分支自己時比對不出任何提交，會被當成已合回；用完整 ref 是避免 Git 把同名 tag 當成分支。沒有有效記錄時，依專案文件選擇，沒有就問。列出時每個 worktree 跑一次「移除」第 1 步的腳本，照它的輸出回報。

開、列出、移除之前都先 `git fetch`：遠端追蹤分支不會自己更新，不抓會從舊的提交開出去，在遠端合回的分支也仍然看起來沒合回。抓不到時告訴使用者用的是舊狀態。本地整合分支與它的上游不一致時，告訴使用者差幾個提交：開的時候問從哪一邊開，比對的時候問要不要先更新。

## 開

| 項目 | 預設 |
|---|---|
| 短名 | 使用者給了就用；只描述工作時自己取，小寫英數與 `-`，例如「登入頁錯誤訊息不顯示」取 `login-error` |
| 路徑 | 主 checkout 的同層目錄 `<主 repo 目錄名>-<短名>`，例如 `my_app-login-error` |
| 分支 | `<類型>/<短名>`，類型從工作內容判斷（`feat`、`fix`、`chore`、`docs`），例如 `fix/login-error` |
| 基底 | 使用者指定或專案文件寫的整合分支；都沒有就問，不要猜：基底決定分支帶著哪些提交，從 repo 看不出使用者要哪一個 |

主 checkout 是 `dirname "$(git rev-parse --path-format=absolute --git-common-dir)"`：人在另一個 worktree 裡時，目前的目錄不是主 checkout，照它取名會疊成 `my_app-a-b`。

問基底時，把主 checkout 目前的分支與 `origin` 的預設分支列成選項，連同要用的短名、路徑、分支一起給使用者確認，問完再建立。

```bash
git worktree add -b <分支> <路徑> <基底完整 ref>
```

- 新分支建立成功後，用 `git config --local "branch.<分支>.wt-base" "<基底完整 ref>"` 記下基底。本地分支例如 `refs/heads/main`，遠端追蹤分支例如 `refs/remotes/origin/main`。Git 刪分支時會一併清掉設定。沿用既有分支時不覆寫，這次選的基底未必是它的整合分支。
- 基底是遠端追蹤分支時加 `--no-track`，新分支才不會把整合分支當上游。
- 要讓目前的 session 進去工作：Claude Code 用 `EnterWorktree` 帶 `path`，其他工具把工作目錄換成該路徑。

開好後回報路徑、分支，以及基底是哪個提交。

## 環境

worktree 只有進版控的檔案，`.env`、相依套件、資料庫都不會跟過來。

- 先問使用者要不要獨立的執行環境。只改程式不需要；要跑測試或實測才需要。
- 專案有 worktree 的環境腳本就用它。
- 沒有腳本時，`.env` 這類本機檔告知使用者後從主 checkout 複製；相依套件預設重裝；確定換了位置還能用的（例如 `node_modules`）才整個複製：有些環境把建立時的路徑寫在裡面，例如 Python 的 venv，複製後啟用的仍是主 checkout 那一份。不要 symlink，否則自動載入會沿實體路徑解析回主 checkout。
- 每個 worktree 的對外埠要不同，也要避開主 checkout 在用的。用腳本自動挑空埠時，先一次分配好再平行啟動：空埠在服務起來前不算被佔，同時挑會挑到同一個。
- Compose 的 project 名稱預設取目錄名，worktree 目錄不同就不會撞。複製來的 `.env` 有 `COMPOSE_PROJECT_NAME`，或設定檔寫了 `name:`、`container_name:` 時，兩邊會變成同一組容器，這幾個值每個 worktree 要改成不同的。volume 寫了固定的 `name:` 時也要改：固定的名稱不會加上 project 前綴，兩邊用的是同一個資料卷。
- 綁定主 checkout 的驗證（固定埠、固定容器名稱的那些）不在 worktree 跑：它們連到的是主 checkout 的服務，測到的不是這個 worktree 的程式。告訴使用者留到合回後在主 checkout 跑。

## 移除

照這個順序做：

1. 移除前先跑檢查腳本（路徑相對於本 skill 的目錄），它只列事實，不刪、不改任何東西：

   ```bash
   scripts/check.sh <路徑> --branch <分支> [--base <整合分支完整 ref>]
   ```

   沒給 `--base` 時它讀 `wt-base` 的記錄。腳本跑不起來，或輸出裡有「未完成」的項目時，停下排查或告訴使用者哪一項沒查，不當成沒問題。照輸出逐項處理：

   - **還沒合回的提交**：列給使用者，停下來問要先合回，還是丟掉；使用者看過後明講要丟掉才繼續，第 5 步改用 `-D`。標了「內容已經在整合分支裡」的是用 squash 或 rebase 合回的，告訴使用者這一點，同樣等他確認。HEAD 不在 `<分支>` 上時腳本會多列一份 HEAD 的：worktree 自己的 reflog 會跟著刪，不在任何分支上的提交移除後只剩 `git fsck` 找得到。HEAD 換到的另一條分支不在這次移除的範圍，使用者點名才刪。
   - **未提交與未追蹤的檔**：同樣列給使用者，明講要丟掉才繼續，第 4 步加 `--force`：`git worktree remove` 碰到這些檔會拒絕。
   - **被 git 忽略的檔**（`.env` 這類本機檔）：會跟著 worktree 一起刪，git 不會提示。告訴使用者，問有沒有改過、要留下來的。
   - **工作目錄在裡面的程序**：移除後它們會失去工作目錄。只略過確定會在第 4 步退出的目前 session，其他的列給使用者，問要先停掉還是等它跑完；程序結束後重跑腳本，有新變更就重新確認。腳本只印 PID 和程序名，不要另外去查完整命令列，裡面可能有憑證。
   - **不屬於目前使用者的檔**：第 3 步處理。

   有沒有合回以這一步為準，不靠 `git branch -d` 把關：它比對的是分支的上游，沒有上游時比對目前的 HEAD，不比對整合分支。
2. 收環境：用專案的腳本，或停掉並移除這個 worktree 的容器與資料卷。資料卷只移除確定是這個 worktree 自己的；名稱和主 checkout 相同的是共用的，刪掉的是主 checkout 的資料。
3. 腳本列出不屬於目前使用者的檔時，是容器以 root 建立的東西（相依套件、建置輸出）。確認它們都是被 git 忽略的產物後，用一次性容器刪掉：

   ```bash
   docker run --rm -v <路徑>:/w alpine rm -rf /w/<目錄>
   ```

   這一步要在移除之前做。`git worktree remove` 碰到刪不掉的檔案會中途失敗，這時 worktree 的登記已經消失，目錄卻只刪了一半。
4. `git worktree remove <路徑>`。目前的工作目錄在這個 worktree 裡時先退回主 checkout（Claude Code 用 `ExitWorktree` 帶 `action: "keep"`）：在裡面移除也會成功，但工作目錄跟著消失，之後的指令都會報錯。
5. `git branch -d <分支>`。第 1 步沒有列出還沒合回的提交、`-d` 卻拒絕時，是它比對的對象不是整合分支，改用 `-D`。

## 底線

- 未經使用者同意，不 merge、不 push；移除流程以外不刪分支。
- 還有未合併或未提交工作的 worktree，使用者看過清單、明講要丟掉之前，不用 `--force`、`git branch -D`、`rm -rf` 處理。
- 只動使用者點名的，或這次自己開的 worktree；其他的可能有別的 session 正在用。
