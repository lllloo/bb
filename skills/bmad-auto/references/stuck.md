# 線停下卻沒交件，或送來提問、權限提示

先分清楚是不是真的卡住。真的卡住的照 `SKILL.md` 的「整趟都要守」：留在原地，不代答、不重派。

- Herdr：畫面在等確認、停下卻沒交回報、agent 不見了，先照 `herdr-delegate` 讀畫面；在等背景工作的繼續等。
- Orca：沒送 `worker_done` 就停下的（帶 `stopReason` 的 `escalation`），先用 `worker-show`、`worker-read` 看現況，還在跑或在等背景工作的繼續等，其餘不照指引 retry。權限提示（帶 approval id 的 `escalation`）不核准、也不 `deny`。`question` 只在答案是狀態檔裡使用者已經答過的才回，其餘不回。留在原地的線不 `worker-release`。
