#!/usr/bin/env bash
# 等一個 Herdr agent 交出回報檔，印出一行結果後結束。
#
# 用法：wait-agent.sh <agent 名稱或 pane ID> <回報檔路徑>
#
# 以回報檔出現當作完成，不看 agent 的狀態：agent 等背景工作時狀態也是 idle，
# 從狀態分不出「做完了」和「還在等」。
#
# 環境變數（單位：秒）：
#   WAIT_IDLE_GRACE=180     停下多久還沒有回報檔才回報
#   WAIT_BLOCKED_GRACE=200  blocked 持續多久才回報，避開會自動略過的確認框
#   WAIT_UNREACHABLE_GRACE=60  連續多久問不到 Herdr 才回報，避開 server 短暫連不上
#   WAIT_MAX=14400          總等待上限
#   WAIT_POLL=5             多久看一次
#
# 結束碼：0 回報檔已出現且對方已停下、10 持續 blocked、11 agent 不在了、
#         12 停下但沒有回報檔、13 持續問不到 Herdr、124 逾時、64 用法錯誤
set -u

target="${1:-}"
report="${2:-}"
if [ -z "$target" ] || [ -z "$report" ]; then
  echo "用法：$0 <agent 名稱或 pane ID> <回報檔路徑>" >&2
  exit 64
fi

idle_grace="${WAIT_IDLE_GRACE:-180}"
blocked_grace="${WAIT_BLOCKED_GRACE:-200}"
unreachable_grace="${WAIT_UNREACHABLE_GRACE:-60}"
max="${WAIT_MAX:-14400}"
poll="${WAIT_POLL:-5}"

# 只用 grep／sed 取狀態，不依賴 jq 或 python。
# 印出 agent 的狀態；Herdr 明確回 agent_not_found 印 gone；
# 其餘失敗（連不上 server、回應看不懂）什麼都不印，由呼叫端當成暫時問不到。
status() {
  local out st
  out=$(herdr agent get "$target" 2>&1)
  st=$(printf '%s\n' "$out" \
    | grep -oE '"agent_status"[[:space:]]*:[[:space:]]*"[a-z]+"' \
    | head -1 \
    | sed -E 's/.*"([a-z]+)"$/\1/')
  if [ -n "$st" ]; then
    printf '%s\n' "$st"
  elif printf '%s\n' "$out" | grep -q '"agent_not_found"'; then
    echo gone
  fi
}

start=$(date +%s)
last=""    # 上一次看到的狀態類別
since=$start

while :; do
  now=$(date +%s)

  if [ $(( now - start )) -ge "$max" ]; then
    echo "$target timeout"
    exit 124
  fi

  case "$(status)" in
    "")        cur=unreachable ;;
    gone)      cur=gone ;;
    blocked)   cur=blocked ;;
    idle|done) cur=stopped ;;
    unknown)   cur=unknown ;;
    *)         cur=working ;;
  esac

  # 回報檔出現後，等對方這一回合結束再回報：它寫完檔可能還在收尾，檔案內容還會變。
  # unknown 是 Herdr 判不出狀態，等不到它變成停下，回報檔在就當作完成。
  # 問不到 Herdr 時無從判斷對方停了沒，先不回報。
  if [ -s "$report" ] && [ "$cur" != working ] && [ "$cur" != unreachable ]; then
    echo "$target reported $report"
    exit 0
  fi
  if [ "$cur" = gone ]; then
    echo "$target gone"
    exit 11
  fi

  if [ "$cur" != "$last" ]; then
    last=$cur
    since=$now
  fi
  held=$(( now - since ))

  if [ "$cur" = blocked ] && [ "$held" -ge "$blocked_grace" ]; then
    echo "$target blocked"
    exit 10
  fi
  if [ "$cur" = stopped ] && [ "$held" -ge "$idle_grace" ]; then
    echo "$target idle"
    exit 12
  fi
  if [ "$cur" = unreachable ] && [ "$held" -ge "$unreachable_grace" ]; then
    echo "$target unreachable"
    exit 13
  fi

  sleep "$poll"
done
