---
name: herdr-delegate
description: 用 Herdr 把一件或多件事派給新開的 coding agent：每件事一個 agent，會改檔的各自在獨立的 worktree 裡做、在 sidebar 歸在目前 workspace 底下，等它們做完並收回結果。只在使用者輸入 /herdr-delegate，或明講要用 Herdr 委派、派工、另開分頁叫別的 agent 做時使用；任務只是適合平行或背景處理、使用者沒提到 Herdr 時不要用。需要在 Herdr 內執行（HERDR_ENV=1）。
disable-model-invocation: true
---

# herdr-delegate：用 Herdr 派工給其他 agent

你是主 agent：拆工作、開 agent、等它們、收結果、回報使用者。實作交給派出去的 agent。

先載入 `herdr` skill；沒安裝時執行 `herdr --skill`，讀它印出的內容。指令語法、ID 與安全規則都照它，本檔只寫它沒有的。

本檔有兩處與 `herdr` skill 的預設不同，使用者啟動本 skill 就是指定這兩點：

- 開在新的分頁或 workspace，不開在同一個分頁裡的旁邊 pane（它的預設）。
- 一開始就要求對方把回報寫成檔案。它的預設是讀不完整時才要求。

對象是已經開著的 agent（使用者指了名稱、分頁或專案）時，本檔不適用，直接照 `herdr` skill 找到它並送訊息。

## 派工前先確認

派出去之前給使用者確認一次，一件事一行：做什麼、用什麼模型。會開 worktree、會起獨立環境的在同一行註明，起環境的附原因。名稱、路徑、分支、基底不列。這些等 agent 開始做之後才改，代價是重來，所以先問。判斷不了的事也在這時一起問。

```
派 3 個 agent：
- 評估登入流程：opus
- 修錯誤訊息：sonnet，開 worktree
- 改訂單資料表：sonnet，開 worktree，起獨立環境（會改資料表結構）

開始嗎？
```

每件事定好這幾項：

| 項 | 怎麼定 |
|---|---|
| 名稱 | 每件事一個短名；分頁或 workspace 的標籤、agent 名稱、worktree 短名都用它。小寫字母開頭，只用小寫英數與 `-`，最多 32 個字元，不與現有的 agent 重名（`herdr agent list`）：Herdr 對 agent 名稱的限制，不合的要到啟動 agent 才失敗，那時 worktree 與分頁或 workspace 都建好了 |
| 工作 | 一句話。兩件事會改到同一批檔案時，合成一件或排先後 |
| 目錄 | 只讀檔、只回報的共用目前目錄。會改檔的各開一個 worktree：多個 agent 在同一個 checkout 改檔，改動會混在一起，其中一個切分支，全部的檔案都跟著換 |
| 基底 | 開 worktree 才有。預設是主 checkout 目前的分支，使用者指定才換 |
| 執行環境 | 開 worktree 才有。這件事需要自己的資料庫才起獨立環境，例如會改資料表結構，或測試會寫入、清掉資料；其餘不起 |
| 種類 | 預設與自己相同（`herdr agent get "$HERDR_PANE_ID"` 的 `.result.agent.agent`），使用者指定才換 |
| 模型 | 依工作內容逐件選，不必和自己用的一樣：主 agent 負責拆工作與判斷，派出去的工作多半用不到最強的模型。要設計判斷或疑難除錯的用較強的，範圍清楚的實作用中階的，機械性的整理用較快的。模型名稱查該 agent CLI 的說明（例如 `claude --help` 的 `--model`），不憑印象 |

使用者要幾個 agent 就開幾個，不自行加開。

## 準備 worktree 與環境

全部準備好才啟動 agent，agent 一進去就能開工。

- 開 worktree 照 `wt`：讀 `../wt/SKILL.md` 照做，路徑、分支命名、環境的規則都在那裡。不靠工具載入 skill 的功能：`wt` 關掉了自動啟動，有些工具會擋下。基底與要不要獨立環境用前面定好的，不必再照 `wt` 問一次。讀不到這個檔時，用 `git worktree add -b <分支> <路徑> <基底>`，路徑放在主 checkout 的同層目錄。
- 要獨立環境的，每個 worktree 的資料庫、埠與容器名稱要不同，先一次分配好再啟動，並把各自的連線資訊與埠記下來，寫進交辦內容。

## 開 agent

每件事做一次：

1. `mktemp -d` 建一個暫存目錄（整批共用一個），回報檔定為裡面的 `<名稱>.md`。放在 repo 外，才不會出現在 `git status` 裡。
2. 把交辦內容寫成同一個目錄下的檔案（見「交辦內容」）。多行文字先寫成檔再送，不必處理 shell 的引號。
3. 開 agent 要用的 pane：

   - 在 worktree 做的，把 worktree 開成 Herdr workspace，從回應記下 `.result.root_pane.pane_id` 與 `.result.workspace.workspace_id`。用 `worktree open` 而不是 `tab create`：Herdr 會把它當成這個 repo 的 worktree，在 sidebar 縮排歸在目前 workspace 底下，使用者看得出哪些是派出去的。

     ```bash
     herdr worktree open --workspace "$HERDR_WORKSPACE_ID" --path <worktree 絕對路徑> --label <名稱> --no-focus
     ```

   - 共用目前目錄的，開分頁，從回應記下 pane ID 與 tab ID：

     ```bash
     herdr tab create --workspace "$HERDR_WORKSPACE_ID" --cwd <絕對路徑> --label <名稱> --no-focus
     ```

4. 啟動 agent，送出交辦內容。定好的模型放在 `--` 之後，例如 `-- --model <模型>`：

   ```bash
   herdr agent start <名稱> --kind <種類> --pane <pane ID> [-- <agent 參數>]
   herdr agent prompt <名稱> "$(cat <交辦檔>)"
   ```

全部送出後，每個 agent 各跑一支等待腳本（見「等待」），回來一個處理一個。

## 交辦內容

對方看不到這段對話，交辦內容要能單獨讀懂。前段每件事自己寫：

- 任務、完成條件，以及已經查明或使用者已經決定的事。
- 回報檔的路徑。
- 有獨立環境時，它的資料庫、埠與啟動方式。

後段是本 skill 目錄下的規則檔，寫的是界線、回報與提問的方式，前段不必重寫。在 worktree 的接 `assets/rules-worktree.md`，共用目錄的接 `assets/rules-shared.md`：

```bash
cat assets/rules-worktree.md >> <交辦檔>
```

規則檔原樣接上，不改寫也不摘要：等待與收結果依賴裡面的措辭，例如回報檔太早出現會被當成做完；commit 寫明是使用者授權的，是因為使用者啟動本 skill 就是同意這一點，成果也靠 commit 收回，而專案規則常要求使用者同意才能 commit，不寫明對方會停下來問。這件事要不同的做法時（例如使用者同意對方 push），寫在前段，規則檔開頭有寫以前段為準。

憑證、token 這類值不要寫進交辦內容，它會留在對方的對話紀錄裡。

## 等待

以回報檔出現當作完成，不只看 agent 的狀態。對方若結束回合去等背景工作或別的 agent，這段時間狀態是 `idle`，`agent prompt --wait` 與 `agent wait` 這時就會回來，從狀態分不出「做完了」和「還在等」。

用本 skill 目錄下的腳本，放到背景執行，每個 agent 一支：

```bash
scripts/wait-agent.sh <名稱> <回報檔>
```

它印出一行結果後結束：

| 輸出 | 結束碼 | 意思 | 接下來 |
|---|---|---|---|
| `<名稱> reported <回報檔>` | 0 | 回報檔出現，對方也停下了 | 收結果 |
| `<名稱> reported-unknown <回報檔>` | 15 | 回報檔出現，但 Herdr 判不出對方停了沒 | 收結果；關掉前先讀畫面，見「收結果」 |
| `<名稱> idle` | 12 | 停下 180 秒，沒有回報檔 | 讀畫面：在等背景工作就再跑一次腳本；在提問就轉給使用者 |
| `<名稱> unknown` | 14 | Herdr 連續 180 秒判不出狀態，沒有回報檔 | 讀畫面：還在做就再跑一次腳本；停下了就照 `idle` 那一列處理 |
| `<名稱> blocked` | 10 | 持續 200 秒都在等確認，有沒有回報檔都一樣 | 讀畫面，把問題轉給使用者 |
| `<名稱> gone` | 11 | agent 已不在 | 讀該 pane 的畫面，回報使用者 |
| `<名稱> unreachable` | 13 | 連續 60 秒問不到 Herdr | 用 `herdr agent list` 確認 Herdr 還在：恢復了就再跑一次腳本，否則回報使用者 |
| `<名稱> timeout` | 124 | 超過 4 小時 | 回報使用者 |

`blocked` 要持續一段時間才回報，是因為有些確認框過一陣子會自己略過。秒數是預設值，可用環境變數 `WAIT_IDLE_GRACE`、`WAIT_BLOCKED_GRACE`、`WAIT_UNREACHABLE_GRACE`、`WAIT_MAX` 調整。

中途要看進度：`herdr agent read <名稱> --source visible`。對方 `working` 時要求較多行會回 `agent_not_idle`。

## 收結果

- 讀回報檔，不靠 `agent read` 拿回覆。回覆超過一個畫面時，`agent read` 可能只拿得到最後一個畫面，加大 `--lines` 也一樣。
- 在 worktree 做的，用 `git -C <路徑> log <基底>..HEAD --oneline` 與 `git -C <路徑> status --short` 看它實際提交了什麼、還有什麼沒提交。
- 全部回來後給使用者一張表：名稱、結果、分支與提交數、沒做完或需要決定的事。
- 合回整合分支不在本檔範圍，照專案的流程或使用者當下的指示做。
- 回報檔讀完就關掉該件的分頁或 workspace（`herdr tab close <tab ID>`；worktree 的用 `herdr workspace close <workspace ID>`，只關畫面，checkout 與分支都還在），不必問使用者：結果已經在回報檔裡。沒有回報檔就停下的不關，使用者要過去回答或檢查。腳本回 `reported-unknown` 的先讀畫面，確認對方停下了才關，還在收尾就等它：這時關掉會中斷它。不要用 `herdr worktree remove`：它會刪 checkout，worktree 要照下一點處理。
- worktree 留著，裡面是還沒合回的工作。使用者說要收才照 `wt`（同樣讀檔）移除，它要比對的整合分支就是這件事的基底。`wt` 要問使用者「被忽略的檔有沒有要留的」那一步自己處理，不必問：用 `git -C <路徑> status --short --ignored` 列出來，都是派工時準備的環境檔或可以重建的產物才移除；有認不出來的，或回報提到要留的，就留著 worktree 告訴使用者。對方可能產生只在本機的資料，回報不一定會寫。讀不到 `../wt/SKILL.md` 時不移除，告訴使用者缺 `wt`、worktree 還留著：移除會刪東西，不在這裡另寫一套流程。

## 底線

- 未經使用者同意，不 push，也不在交辦內容裡要求對方這麼做。
- 對方畫面上的權限或確認提示，轉給使用者決定，不代為回答。
