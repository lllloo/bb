---
name: git-tidy
description: 整理還沒送出去的 commit：看目前的狀態，自行判斷要不要 rebase、要不要壓平，做完回報；也包含合併分支時的預設。只在使用者輸入 /git-tidy，或明講要整理 commit、壓平、rebase 或合併分支時使用；一般提交、看 git 狀態或單純討論 git 時不要用。
disable-model-invocation: true
---

# git-tidy：整理 commit 與分支

- `/git-tidy`：看目前的狀態，自己判斷要整理什麼，做完回報。
- `/git-tidy <說明>`：使用者有指定時照指定的做，例如「只要 rebase」「合併到 develop」。

目標是讓還沒送出去的 commit 接在主線最新的後面，而且分法讓人看得懂。先看狀態再決定，沒必要的不做：

- 落後主線就 rebase；會動到已經 push 的 commit 時不做，回報並問。
- 還沒 push 的 commit 裡，有在修前面某個 commit 的（補漏、改錯、修措辭），就壓進它修的那個，不必相鄰；各自獨立的改動即使很小也分開留。
- 都不需要就說不用整理。

做的時候照這些預設；專案有規定時照專案的。主線指專案指定的整合分支。沒指定時，沒有 `develop` 就是預設分支；有 `develop`、而它不是預設分支時，先問使用者用哪一條再動：從分支看不出它該接哪一條，接錯會把另一條主線的 commit 帶進來。

rebase 和壓平前都要檢查會換編號的所有 commit，包含壓平時跟著重寫的後續 commit。先 `git fetch origin`，因為省略 remote 可能抓到目前分支上游所在的其他 remote。fetch 失敗就停下回報。

- 用 `git log HEAD --not --remotes` 篩出候選。清單只表示本機目前沒有遠端追蹤分支包含這些 commit。遠端分支刪掉、本機對應的追蹤分支也消失後，曾經 push 過的 commit 也會列出來。
- 只自動改寫清單內且能確認沒 push 過的 commit，例如這次工作中自己建立且一直沒推送的 commit。要改寫的 commit 有任何一個不在清單內、已知推過或無法確認，就在動手前一次列出相關編號與原因，問使用者是否允許改寫。改寫已推送的歷史可能需要 force push，允許改寫不代表允許推送。

- rebase：用 `git log origin/<主線>..HEAD` 列出要搬的 commit，接到 `origin/<主線>` 上，不用可能過時的本機主線。
- 壓平：不開備份分支，回報整理前的 commit 編號。
- 合併與 push 不在自行判斷的範圍，使用者講了才做：合進主線、推上遠端都可能觸發部署。整理完只回報接下來可以做什麼。
- 合併：把目前分支合進主線，用 `--no-ff`。合之前先 `git fetch origin`，本機主線落後就快轉到 `origin/<主線>`（`git merge --ff-only`），兩邊分叉就停下來問：合進舊的本機主線，遠端已有的 commit 會被排到分支那一側，分叉也不會被發現。只動講到的分支，不順手合進或推到其他分支；不開 MR／PR，除非明講。
