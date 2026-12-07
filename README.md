# bb

個人工作流，包成一包 plugin。內容是 [Agent Skills](https://agentskills.io)，一 skill 一目錄：`skills/<name>/SKILL.md`。

| skill | 說明 |
|---|---|
| `nt` | Notion 任務看板（Projects / Tasks）：認領、開立任務，回報進度與卡住 |
| `wt` | git worktree 工作流：開 worktree 與分支、準備環境、合併前試算衝突、清理移除 |

### `nt` 的前提

`nt` 本身只講怎麼操作 Notion，看板的規則（欄位、狀態、認領與完成的流程）寫在 Notion 工作區裡標題為 `nt README` 的頁面，每個 session 第一次用到看板時讀取。工作區裡沒有這一頁，或同名頁面不只一個，`nt` 會停下來問。

## 安裝

### Claude Code（plugin，整包）

```
/plugin install bb --marketplace lllloo/bb
```

裝完的指令帶前綴：`/bb:nt`、`/bb:wt`。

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

同一台機器的 Claude Code 兩種方式擇一，都裝會同時出現 `/nt` 與 `/bb:nt`。
