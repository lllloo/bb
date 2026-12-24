---
name: orca-delegate
description: 用 Orca 把一件或多件事派給新開的 worker agent：派之前逐件確認工作與模型，會改檔的各自在 Orca 開的 worktree 裡做，收回結果，使用者說要併時再整併驗證、併回基底。只在使用者輸入 /orca-delegate，或明講要用 Orca 照自己的規則委派、派工時使用；任務只是適合平行或背景處理、使用者沒提到 Orca 時不要用。需要在 Orca 內執行，並裝有 Orca 的 orchestration skill。
disable-model-invocation: true
---

# orca-delegate：用 Orca 派工給其他 agent

你是主 agent（coordinator）：拆工作、派 worker、收結果、回報使用者。實作交給 worker。

先取得 Orca 的 orchestration 指引：照 `orchestration` skill 解析 Orca 的執行檔，再執行 `<Orca 執行檔> skills get orchestration` 讀它印出的內容。沒裝 `orchestration` skill 時，執行檔用環境變數 `ORCA_CLI_COMMAND` 的值；沒有這個變數就告訴使用者，停下來。在 Linux 上不要直接打 `orca`：出了 Orca 的終端機，它通常是螢幕閱讀器。派工、等待、提問、worker 收尾的指令與安全規則都照指引，本檔只寫指引沒有的部分。

使用者啟動本 skill，就是同意以下幾點，與指引的預設不同：

- 逐件選模型。指引的預設是使用者點名了才加 `--model`。
- worker 可以在自己的分支上 commit：成果靠 commit 收回。
- 會改檔的事，worktree 一律由 Orca 開，不照 `wt` 開：指引要求 checkout 交給 Orca 建立，Orca 移除時才會一併停掉裡面的 session。

## 派工前先確認

派之前給使用者確認一次，一件事一行：做什麼、用什麼模型。會開 worktree、會起獨立環境的，在同一行註明；起環境的附原因。名稱、分支、基底不列。worker 開始做之後才改，代價是重來，所以先問。判斷不了的事也在這時一起問。

```
派 3 個 worker：
- 評估登入流程：opus
- 修錯誤訊息：sonnet，開 worktree
- 改訂單資料表：sonnet，開 worktree，起獨立環境（會改資料表結構）

開始嗎？
```

每件事定好這幾項：

| 項 | 怎麼定 |
|---|---|
| 名稱 | 每件事一個短名，用在 `--name` 與 `--task-title`。只用小寫英數與 `-` |
| 工作 | 一句話。兩件事會改到同一批檔案時，合成一件或排先後 |
| 目錄 | 只讀檔、只回報的用 `--worktree current`。會改檔的各開一個 worktree：多個 agent 在同一個 checkout 改檔，改動會混在一起 |
| 基底 | 開 worktree 才有。預設是主 checkout 目前的分支，使用者指定才換。一律明確帶 `--base-branch`，不依賴 Orca 的預設 |
| 執行環境 | 開 worktree 才有。需要自己的資料庫才起獨立環境，例如會改資料表結構，或測試會寫入、清掉資料；其餘不起 |
| 模型 | 依工作內容逐件選，不必和自己用的一樣：要設計判斷或疑難除錯的用較強的，範圍清楚的實作用中階的，機械性的整理用較快的。模型名稱查該 agent CLI 的說明（例如 `claude --help` 的 `--model`），不憑印象 |

使用者要幾個 worker 就派幾個，不自行加開。

## 開 worktree

不需要獨立環境的，在 `worker-start` 時一起開：`--worktree new-child --name <名稱> --base-branch <基底>`。

需要獨立環境的，worker 一進去就要能開工，所以先開好、準備好再派：

1. `<Orca 執行檔> worktree create --name <名稱> --base-branch <基底> --parent-worktree active --agent <agent> --model <模型> --json`，從回應記下路徑與 `result.launch.outcome.handle`（worker 的終端）。帶 `--agent` 是因為 `worktree create` 一定會開第一個終端，不帶就是一個空 shell，派工時 Orca 又另開一個，第一個就閒著；帶了 agent 就直接跑在這個終端裡。模型在這一步選，派工時的 `--terminal` 不能再帶 `--model`。repo 有 Orca 的 setup hook 時它會跑；跑完還缺的才自己補。
2. 環境照 `wt` 的「環境」一節準備：讀 `../wt/SKILL.md`，不靠工具載入 skill 的功能，因為 `wt` 關掉了自動啟動，有些工具會擋下。每個 worktree 的資料庫、埠與容器名稱要不同，先一次分配好；連線資訊與埠記下來，寫進交辦內容。讀不到這個檔時，就把要準備的環境列給使用者，問完再做。
3. 派工時改用 `--terminal <第 1 步的 handle>`，不帶 `--agent`、`--worktree`、`--model` 與建立用的參數。

## 交辦內容

worker 看不到這段對話，交辦內容要能單獨讀懂。每件事寫成一個檔，用 `--spec-file` 傳。暫存目錄用 `mktemp -d` 建在 repo 外，整批共用一個，交辦檔才不會出現在 `git status` 裡。

前段每件事自己寫：

- 任務、完成條件，以及已經查明或使用者已經決定的事。
- 有獨立環境時，它的資料庫、埠與啟動方式。

這件事會跑測試時，前段寫完先接 `../test/assets/rules.md`。讀不到這個檔（沒裝 `test`）就在前段寫一句「只跑自己改到的測試，全套留給合起來時跑」。

```bash
cat ../test/assets/rules.md >> <交辦檔>
```

後段是本 skill 目錄下的規則檔：在 worktree 做的接 `assets/rules-worktree.md`，用 `current` 的接 `assets/rules-shared.md`。規則檔原樣接上，不改寫也不摘要。commit 寫明是使用者授權的，是因為專案規則常要求使用者同意才能 commit，不寫明 worker 會停下來問。這件事要不同的做法時（例如使用者同意 push），寫在前段：規則檔開頭寫了以前段為準。

憑證、token 這類值不要寫進交辦內容，它會留在 worker 的對話紀錄裡。

## 派出去之後

- 派工、等待、讀進度、回答提問都照指引。
- worker 的提問：答案能從交辦內容或使用者已經做的決定推出時，自己回覆；其餘轉給使用者。
- 權限提示（`escalation` 帶 approval id）：一律轉給使用者，不代為核准，也不自行 `deny`。使用者說拒絕時才 `deny`，並附上使用者給的理由。

## 收結果

- 結果以 `worker_done` 的內容為準。在 worktree 做的，再用 `git -C <路徑> log <基底>..HEAD --oneline` 與 `git -C <路徑> status --short`，看它實際提交了什麼、還有什麼沒提交。worktree 路徑從 `worker-show` 或 `<Orca 執行檔> worktree list` 取得。
- 不照回報下結論：`worker_done` 回 `succeeded` 只代表它做完了，結果不好也算 `succeeded`，不代表做對，也不代表它守了規則。逐條拿交辦的完成條件對 `worker_done` 的內容與 `git -C <路徑> diff --stat <基底>..HEAD`，對不上或改到交辦範圍外的列進表。派工前記下主 checkout 的 `git status --short`，收回時比對，多出來的改動是有人越界，列給使用者。回報說測試過了而自己沒重跑的，表上寫「對方回報」。
- 全部回來後給使用者一張表：名稱、結果、分支與提交數、沒做完或需要決定的事。
- 合回整合分支，使用者說要併才做。動手前讀 `references/integrate.md`：驗證全綠才併回，在哪裡驗、怎麼併照狀況選，專案對哪一步有講的那一步照專案的。
- 在新 worktree 開的 worker，Orca 預設會保持開啟。讀完 `worker_done` 就 `worker-release`，不必問使用者，因為結果已經收回了。沒有 `worker_done` 就停下的不要放掉，使用者要過去回答或檢查。

## 收 worktree

worktree 留著，裡面是還沒合回的工作。使用者說要收才移除，順序是：

1. 照 `../wt/SKILL.md`「移除」的第 1 到 3 步：確認沒有未合回或未提交的工作，收掉環境，清掉容器建立的檔案。比對的整合分支就是這件事的基底。「被忽略的檔有沒有要留」那一步自己處理，不必問：用 `git -C <路徑> status --short --ignored` 列出來，都是派工時準備的環境檔或可以重建的產物才移除；有認不出來的，或回報提到要留的，就留著 worktree，告訴使用者。
2. 第 4、5 步改成 `<Orca 執行檔> worktree rm --worktree path:<路徑> --delete-branch`。Orca 會先停掉裡面的 session；分支只在證明已併回基底時才刪，用 squash 或 rebase 併回的會留下，回應的 `branchDeleteOutcome` 會寫明是不是這樣，有留下的就告訴使用者。

使用者看過清單、明講要丟掉之前，不加 `--force`：它會丟掉未提交的檔案，也不確認 session 已經停下。讀不到 `../wt/SKILL.md` 時不移除，告訴使用者缺 `wt`、worktree 還留著。

## 底線

- 未經使用者同意，不 push，也不在交辦內容裡要求 worker 這麼做。
- 權限提示一律轉給使用者決定。
- 主 checkout 有未提交的改動、或已經不在基底分支上時不併回，成果留在整併分支上，告訴使用者：併回是在主 checkout 做的，那裡可能有人在用。
