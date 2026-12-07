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

- rebase：先 `git fetch origin`，接到 `origin/<主線>` 上，不用本機的主線分支（可能是舊的）。fetch 要寫出 `origin`：不帶 remote 時抓的是目前分支上游所在的 remote，不一定是它。要搬的 commit（`git log origin/<主線>..HEAD`）裡有已經 push 過的就停下，回報是哪幾個，問使用者要怎麼做：rebase 會讓它們換編號，之後要 force push 才推得上去。還沒 push 的是 `git log HEAD --not --remotes` 列出的那些，其餘就是 push 過的。
- 壓平：只動還沒 push 的 commit。不開備份分支，回報整理前的 commit 編號。
- 合併與 push 不在自行判斷的範圍，使用者講了才做：合進主線、推上遠端都可能觸發部署。整理完只回報接下來可以做什麼。
- 合併：把目前分支合進主線，用 `--no-ff`。合之前先 `git fetch origin`，本機主線落後就快轉到 `origin/<主線>`（`git merge --ff-only`），兩邊分叉就停下來問：合進舊的本機主線，遠端已有的 commit 會被排到分支那一側，分叉也不會被發現。只動講到的分支，不順手合進或推到其他分支；不開 MR／PR，除非明講。
