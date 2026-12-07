---
name: wt
description: git worktree 工作流：為一件工作開獨立的 worktree 與分支、準備環境、合回前試算衝突、移除。只在使用者輸入 /wt，或明講要開、列出、合回、移除 worktree 時使用；使用者沒提到 worktree 時不要自行開。
---

# wt：git worktree 工作流

一件工作一個 worktree、一條分支。專案的 `AGENTS.md`、`CLAUDE.md`、`README` 或 `scripts/` 對 worktree 有規定或腳本時照專案的，本檔只補專案沒寫的部分。

- `/wt`：列出每個 worktree 的路徑、分支、有無未提交變更、是否已合回。
- `/wt <短名>`：開。
- `/wt merge <短名>`：合回。
- `/wt rm <短名>`：移除。

## 開

| 項目 | 預設 |
|---|---|
| 路徑 | 主 checkout 的同層目錄 `<主 repo 目錄名>-<短名>`，例如 `my_app-login-fix` |
| 分支 | `<類型>/<短名>`，例如 `fix/login-fix` |
| 基底 | 使用者指定或專案文件寫的整合分支；都沒有就問，不要猜 |

主 checkout 是 `dirname "$(git rev-parse --path-format=absolute --git-common-dir)"`。

```bash
git worktree add -b <分支> <路徑> <基底>
```

- 分支已存在時不加 `-b`：`git worktree add <路徑> <分支>`。
- 基底是 `origin/…` 時加 `--no-track`，新分支才不會把整合分支當上游；之後第一次 push 要帶 `-u`。
- 本地整合分支與 `origin` 不一致時，告訴使用者差幾個提交，問從哪一邊開。
- 要讓目前的 session 進去工作：Claude Code 用 `EnterWorktree` 帶 `path`，其他工具把工作目錄換成該路徑。

## 環境

worktree 只有進版控的檔案，`.env`、相依套件、資料庫都不會跟過來。

- 先問使用者要不要獨立的執行環境。只改程式不需要；要跑測試或實測才需要。
- 專案有 worktree 的環境腳本就用它。
- 沒有腳本時，`.env` 這類本機檔告知使用者後從主 checkout 複製；相依套件重裝或整個複製，不要 symlink，否則自動載入會沿實體路徑解析回主 checkout。
- 同時起多個環境時，先分配好每個的對外埠再啟動。臨時挑空埠在服務起來前不佔埠，平行執行會挑到同一個。
- 容器的 project 名稱，以及設定檔裡寫死的容器名稱，每個 worktree 要不同。
- 綁定主 checkout 的驗證（固定埠、固定容器名稱的那些）不在 worktree 跑，記成「合回後待辦」。

## 合回

1. 試算衝突：`git merge-tree --write-tree <整合分支> <分支>`。結束碼 0 可以乾淨合併，1 有衝突並列出檔案；這個指令不動任何分支。
2. 向使用者報告試算結果與合併方式，同意後才合。每一次合併都要當次同意。
3. 多支時一支一支合，合完一支再對新的整合分支試算下一支。
4. 合完跑專案的驗證與「合回後待辦」。文字合得起來不代表行為正確。不自動 push。

## 移除

照這個順序做：

1. `git log <整合分支>..<分支> --oneline` 與 `git -C <路徑> status --short` 都是空的才繼續，否則停下來問。
2. 收環境：用專案的腳本，或停掉並移除這個 worktree 的容器與資料卷。
3. `git worktree remove <路徑>`。出現 `Permission denied` 是容器以 root 建立的檔案，用一次性容器刪掉再移除：

   ```bash
   docker run --rm -v <路徑>:/w alpine rm -rf /w/<目錄>
   ```

4. `git branch -d <分支>`。分支要等 worktree 移除後才刪得掉。

## 底線

- 未經使用者同意，不 merge、不 push、不刪分支。
- 還有未合併或未提交工作的 worktree，不用 `--force`、`git branch -D`、`rm -rf` 處理。
- 只動使用者點名的，或這次自己開的 worktree。
