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

合回整合分支不在本檔範圍，照專案的流程或使用者當下的指示做。列出與移除時，優先用使用者這次指定的整合分支，否則逐支讀取 `git config --local --get "branch.<分支>.wt-base"`。記錄必須是指向其他現存分支的完整 ref。沒有有效記錄時，依專案文件選擇，沒有就問。比對時兩端都用完整 ref，避免 Git 把同名 tag 當成分支。

## 開

| 項目 | 預設 |
|---|---|
| 短名 | 使用者給了就用；只描述工作時自己取，小寫英數與 `-`，例如「登入頁錯誤訊息不顯示」取 `login-error` |
| 路徑 | 主 checkout 的同層目錄 `<主 repo 目錄名>-<短名>`，例如 `my_app-login-error` |
| 分支 | `<類型>/<短名>`，類型從工作內容判斷（`feat`、`fix`、`chore`、`docs`），例如 `fix/login-error` |
| 基底 | 使用者指定或專案文件寫的整合分支；都沒有就問，不要猜：基底決定分支帶著哪些提交，從 repo 看不出使用者要哪一個 |

主 checkout 是 `dirname "$(git rev-parse --path-format=absolute --git-common-dir)"`。

問基底時，把主 checkout 目前的分支與 `origin` 的預設分支列成選項，連同要用的短名、路徑、分支一起給使用者確認，問完再建立。

```bash
git worktree add -b <分支> <路徑> <基底完整 ref>
```

- 分支已存在時不加 `-b`：`git worktree add <路徑> <分支>`。
- 新分支建立成功後，用 `git config --local "branch.<分支>.wt-base" "<基底完整 ref>"` 記下基底。本地分支例如 `refs/heads/main`，遠端追蹤分支例如 `refs/remotes/origin/main`。Git 刪分支時會一併清掉設定。沿用既有分支時不覆寫，這次選的基底未必是它的整合分支。
- 基底是遠端追蹤分支時加 `--no-track`，新分支才不會把整合分支當上游；之後第一次 push 要帶 `-u`。
- 本地整合分支與 `origin` 不一致時，告訴使用者差幾個提交，問從哪一邊開。
- 要讓目前的 session 進去工作：Claude Code 用 `EnterWorktree` 帶 `path`，其他工具把工作目錄換成該路徑。

開好後回報路徑、分支，以及基底是哪個提交。

## 環境

worktree 只有進版控的檔案，`.env`、相依套件、資料庫都不會跟過來。

- 先問使用者要不要獨立的執行環境。只改程式不需要；要跑測試或實測才需要。
- 專案有 worktree 的環境腳本就用它。
- 沒有腳本時，`.env` 這類本機檔告知使用者後從主 checkout 複製；相依套件重裝或整個複製，不要 symlink，否則自動載入會沿實體路徑解析回主 checkout。
- 每個 worktree 的對外埠要不同，也要避開主 checkout 在用的。用腳本自動挑空埠時，先一次分配好再平行啟動：空埠在服務起來前不算被佔，同時挑會挑到同一個。
- Compose 的 project 名稱預設取目錄名，worktree 目錄不同就不會撞。複製來的 `.env` 有 `COMPOSE_PROJECT_NAME`，或設定檔寫了 `name:`、`container_name:` 時，兩邊會變成同一組容器，這幾個值每個 worktree 要改成不同的。volume 寫了固定的 `name:` 時也要改：固定的名稱不會加上 project 前綴，兩邊用的是同一個資料卷。
- 綁定主 checkout 的驗證（固定埠、固定容器名稱的那些）不在 worktree 跑：它們連到的是主 checkout 的服務，測到的不是這個 worktree 的程式。告訴使用者留到合回後在主 checkout 跑。

## 移除

照這個順序做：

1. 移除前依序檢查三項。

   **1a. 確認提交與工作目錄狀態**

   `git log --oneline "<整合分支完整 ref>..refs/heads/<分支>" --` 與 `git -C <路徑> status --short` 都執行成功且沒有輸出才視為已合回且乾淨。先確認 worktree 的 HEAD 還在 `<分支>` 上：是 detached 或已經換了分支時，再多列一份 worktree 的 HEAD 對整合分支的清單，`<分支>` 自己的那一份照列，兩份都沒有輸出才算已合回：worktree 自己的 reflog 會跟著刪，不在任何分支上的提交移除後只剩 `git fsck` 找得到；只看 HEAD 又會漏掉 `<分支>` 上還沒合回的提交。HEAD 換到的另一條分支不在這次移除的範圍，使用者點名才刪。任一指令失敗就停下排查。有輸出就把內容列給使用者，停下來問要先合回，還是丟掉。使用者看過後明講要丟掉才繼續，這時第 4 步加 `--force`、第 5 步改用 `-D`：`git worktree remove` 碰到未提交或未追蹤的檔案會拒絕；`git branch -d` 比對的是分支的上游，沒有上游時比對目前的 HEAD，不比對整合分支，所以有沒有合回以這一步的清單為準，不靠 `-d` 把關。整合分支用 squash 或 rebase 合併時，內容已經合回，這份清單仍然不是空的，同樣由使用者確認後用 `-D`。

   **1b. 確認被忽略的檔案**

   第 1a 步的兩份清單都看不到被 git 忽略的檔（`.env` 這類本機檔），它們會跟著 worktree 一起刪，不會有提示。告訴使用者，問有沒有改過、要留下來的。

   **1c. 確認仍在使用工作目錄的程序**

   在 Linux 上找出工作目錄位於這個 worktree 內的程序。只列 PID 和程序名，完整命令列可能含憑證。

   ```bash
   (
     readlink /proc/self/cwd >/dev/null || exit 1
     p=$(CDPATH= cd -- "<路徑>" && pwd -P) || exit 1
     for d in /proc/[0-9]*; do
       c=$(readlink "$d/cwd" 2>/dev/null) || continue
       case "$c" in
         "$p"|"$p"/*) printf '%s %s\n' "${d##*/}" "$(cat "$d/comm" 2>/dev/null)" ;;
       esac
     done
   )
   ```

   只略過確定會在第 4 步退出的目前 session 和檢查指令本身。其他程序移除後會失去工作目錄，列給使用者，問要先停掉還是等它跑完。程序結束後重查提交和檔案，若有新變更就重新確認。

   這項檢查只涵蓋能讀取工作目錄的程序，容器仍照第 2 步處理。沒有 Linux 的 `/proc` 或檢查失敗時，告訴使用者未完成檢查。
2. 收環境：用專案的腳本，或停掉並移除這個 worktree 的容器與資料卷。資料卷只移除確定是這個 worktree 自己的；名稱和主 checkout 相同的是共用的，刪掉的是主 checkout 的資料。
3. 先找有沒有不屬於自己的檔案：`find <路徑> ! -user "$(id -un)" -print -quit`。有輸出就是容器以 root 建立的東西（相依套件、建置輸出）。確認它們都是被 git 忽略的產物後，用一次性容器刪掉：

   ```bash
   docker run --rm -v <路徑>:/w alpine rm -rf /w/<目錄>
   ```

   這一步要在移除之前做。`git worktree remove` 碰到刪不掉的檔案會中途失敗，這時 worktree 的登記已經消失，目錄卻只刪了一半。
4. `git worktree remove <路徑>`。目前的工作目錄在這個 worktree 裡時先退回主 checkout（Claude Code 用 `ExitWorktree` 帶 `action: "keep"`）：在裡面移除也會成功，但工作目錄跟著消失，之後的指令都會報錯。
5. `git branch -d <分支>`。分支要等 worktree 移除後才刪得掉。第 1a 步 `<分支>` 自己對整合分支的清單是空的、`-d` 卻拒絕時，是它比對的對象不是整合分支，改用 `-D`。

## 底線

- 未經使用者同意，不 merge、不 push；移除流程以外不刪分支。
- 還有未合併或未提交工作的 worktree，使用者看過清單、明講要丟掉之前，不用 `--force`、`git branch -D`、`rm -rf` 處理。
- 只動使用者點名的，或這次自己開的 worktree；其他的可能有別的 session 正在用。
