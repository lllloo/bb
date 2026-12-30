# AI 規範

本 repo 只用 AGENTS.md，不要建立 CLAUDE.md。README 寫給安裝的人看，AI 的規則以本檔為準。

## 專案概述

個人工作流，包成一包 Claude Code plugin，內容是 [Agent Skills](https://agentskills.io)。GitHub `lllloo/bb`，**公開 repo**。

- `skills/<name>/SKILL.md`：一 skill 一目錄，目錄名即 skill 名。
- `.claude-plugin/plugin.json`：plugin manifest。不寫 `version`，以 commit 為版本。
- `.claude-plugin/marketplace.json`：marketplace manifest，`source` 指向 repo 根目錄。

本 repo 就是一個 plugin，核心是放個人工作流：plugin 能裝的（skill、指令、subagent、hooks、MCP server）都可以收，全域指示與設定檔不收。搬入前逐檔過一次下一節的檢查，不整包複製。

## 原則

### 第一性原理

這個 plugin 裡的每一樣東西，都要答得出「沒有它會出什麼事」，答不出來的不收。範圍包含 skill、指令、subagent、hook、MCP server，也包含檔案、manifest 欄位、README 的段落與本檔的規則。

- **從問題出發**：先寫清楚要解決什麼問題，再決定收什麼、寫什麼。工具有這個功能、別處有這一節、過去一直這樣做，都不是理由。
- **形式照機制選**：skill 是給 agent 讀的指示，agent 可能沒照做；hook 由 harness 執行，一定會發生；MCP server 提供工具；subagent 有獨立的 context。問題需要哪一種性質就用哪一種，不因為習慣一律寫成 skill。

### 依據

- **要有依據**：依據只有三種，工具或系統實際的行為、使用者做的決定、觀察到的失誤。
- **依據要驗證過**：工具的行為要實際跑過或查過文件才寫，不憑印象。
- **事實與約定分開**：工具行為是事實；命名格式、預設路徑是約定，標成「預設」，讓使用者與專案能覆寫。
- **依據消失就刪**：工具改版或使用者換了做法，對應的內容一併拿掉，不留著以防萬一。

### 自由度（degrees of freedom）

給 agent 的指示預設給高自由度：寫原則，也就是要達成什麼與原因，怎麼做讓 agent 看眼前的狀況決定。這是使用者的決定。

只有做錯收不回來、或順序不能換的，才給低自由度、寫確切的步驟。

- **原因寫在旁邊**：原因不明顯時跟規則寫在同一句。讀的人或 agent 知道原因，才處理得了沒列到的情況。
- **本來就會做對的不寫**：給 agent 的指示只留會改變行為的內容。新增前先確認少了它 agent 會做錯。
- **依賴的對象會換**：依賴的工具與 skill 會改版、會被取代。只寫要它做到什麼，不寫它現在怎麼做。

## 不得有私密資料

repo 公開，任何進版控的內容都等同發佈，包含提交訊息與作者資訊。以下一律不得出現：

- 客戶、公司、專案的名稱或代號，以及含這些代號的資料夾名、分支名。
- 私有 repo 的名稱與內容。
- 個人信箱、真實姓名等身分資訊。
- 本機絕對路徑、主機名、內部網域。
- 憑證、token、金鑰，以及 Notion 的頁面／資料庫 ID 與連結。

寫法：

- 範例一律用中性名稱，例如 `my_app`、`claude-code @ my_app`。
- skill 內容寫成通則，不寫「某專案踩過」這類專案專屬敘述；需要專案資訊時寫成執行時向使用者或設定檔取得。
- 從本機設定檔搬內容時，先剔除自動產生或描述本機環境的區塊，再放進來。
- 提交身分用 GitHub noreply 信箱。這是 repo 層級的 git 設定，不會跟著 clone 走，新裝置 clone 後先設定：

  ```
  git config --local user.name "lllloo"
  git config --local user.email "23072612+lllloo@users.noreply.github.com"
  ```

- 已推上去的私密資料無法靠新提交清除。發現時停下回報，由使用者決定是否改寫歷史或重建 repo，不自行 force push。

## 新增、修改、移除 skill

- `SKILL.md` 的 frontmatter 必填 `name`（與目錄名相同）與 `description`（寫清楚何時該啟動、何時不該）。
- frontmatter 預設加 `disable-model-invocation: true`，只在使用者打 `/bb:<name>` 時執行：使用者的決定。這個欄位是 Claude Code 的擴充，用 `npx skills` 裝到其他工具時不一定生效，所以 `description` 仍要寫清楚何時該啟動。
- skill 內引用自己的檔案用相對於 skill 目錄的路徑（如 `scripts/x.sh`），不用 `${CLAUDE_SKILL_DIR}` 這類只有單一工具會替換的變數：Agent Skills 規格的寫法，各工具都通用。
- 一支 skill 要照另一支 bb skill 做時，寫成讀 `../<name>/SKILL.md`，不靠工具載入 skill 的功能：有些工具會擋下關掉自動啟動的 skill，例如 Claude Code 的 Skill 工具。讀不到時的退路也要寫，`npx skills` 逐支安裝時另一支可能不在。
- 新增或移除 skill 時，同一個提交一併更新 `README.md` 的 skill 表格。skill 清單只列在這一處：README 的前綴說明與兩份 manifest 的 `description` 刻意不列 skill 名稱，不必跟著改。
- 改完後搜尋整個 repo，確認沒有殘留已移除 skill 的名稱。

## 驗證

沒有測試。改動後跑：

```
claude plugin validate .
git status --short
```

`validate` 目前只會有缺 `version` 的警告（marketplace 與 plugin 各報一次；刻意不寫，以 commit 為版本），可忽略。其餘警告或錯誤要處理。

## 提交與推送

- 語言：文件、註解、提交訊息用繁體中文，技術名詞與識別字保留原文。
- 提交訊息：只改單一 skill 時以 skill 名開頭，例如 `talk：session 說收才收`；跨 skill 或改 repo 結構時直接寫說明。
- commit 與 push 都要使用者明確要求才做。直接在 `main` 上提交，不開分支或 PR。
- push 後安裝端才看得到更新：
  - plugin：`claude plugin marketplace update bb`，再 `claude plugin update bb@bb`。
  - `npx skills`：`npx skills update -g`。
