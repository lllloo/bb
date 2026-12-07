#!/usr/bin/env bash
# 在 WSL 上把檔案開給同一個區網的人看，用完關掉。其他環境不需要這支腳本，見 SKILL.md。
#
#   share.sh start <檔案> [--replace] [--ip <IP>] [--port <埠>]   加進分享，印出網址
#   share.sh start                                               重新開始分享資料夾裡現有的檔案
#   share.sh stop [<檔名>]                                       移掉一個；不給檔名就全部移掉並停止
#   share.sh status
#
# 所有分享共用一個埠（預設 8765），用檔名區分：http://<區網 IP>:<埠>/<檔名>。
# start 把檔案複製到 Windows 的 %LOCALAPPDATA%\ask-pm\share，監聽的程式只回應這個資料夾裡的檔案，
# 其他路徑一律 404，而且只綁指定的那個區網 IP。檔案改了要再 start 一次（加 --replace）才會更新。
#
# 監聽的程式跑在 Windows 這一側：WSL 的 NAT 模式下，WSL 內的服務只有本機連得到，
# 區網上的其他電腦連不到。
#
# 兩支 .ps1 只用 ASCII：Windows PowerShell 5.1 讀沒有 BOM 的腳本時用系統的 ANSI 字碼頁，
# 檔案裡有中文會被讀壞。輸出也因此是英文的 key=value，意思寫在 SKILL.md。
set -euo pipefail

usage() { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

ascii() { case "$1" in *[!\ -~]*) return 1 ;; esac; }
check_name() {
  case "$1" in
    .*|*[!A-Za-z0-9._-]*) echo "檔名只能用英數與 . _ -，且不以 . 開頭：檔名會出現在網址裡，其他字元對方可能打不開。" >&2; exit 2 ;;
  esac
}

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
action=${1:-}; [ $# -gt 0 ] && shift
target=''; ip=''; port=''; replace=''
while [ $# -gt 0 ]; do
  case "$1" in
    --ip)      [ $# -ge 2 ] || usage
               case "$2" in *[!0-9.]*|'') echo "--ip 要給 IPv4 位址：$2" >&2; exit 2 ;; esac
               ip=$2; shift 2 ;;
    --port)    [ $# -ge 2 ] || usage
               case "$2" in *[!0-9]*|'') echo "--port 要給數字：$2" >&2; exit 2 ;; esac
               port=$2; shift 2 ;;
    --replace) replace=1; shift ;;
    -*)        usage ;;
    *)         [ -z "$target" ] || usage; target=$1; shift ;;
  esac
done

case "$action" in
  start)
    if [ -n "$target" ]; then
      [ -f "$target" ] || { echo "找不到檔案：$target" >&2; exit 2; }
      target=$(cd "$(dirname "$target")" && pwd)/$(basename "$target")
      check_name "$(basename "$target")"
      # 只擋新加進來的；stop 不擋，先前分享的大寫檔名才移得掉。
      case "$(basename "$target")" in
        *[[:upper:]]*) echo "檔名要用小寫：Windows 的檔名不分大小寫，網址比對卻分，只差大小寫的兩個檔會被當成同一個。" >&2; exit 2 ;;
      esac
    fi
    ;;
  stop)
    [ -z "$ip$port$replace" ] || usage
    [ -z "$target" ] || check_name "$target"
    ;;
  status) [ -z "$target$ip$port$replace" ] || usage ;;
  *) usage ;;
esac

ps=$(command -v powershell.exe || true)
[ -n "$ps" ] || ps=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
if [ ! -x "$ps" ] || ! command -v wslpath >/dev/null; then
  echo "找不到 powershell.exe 或 wslpath：這支腳本只給 WSL 用。其他環境不需要它，照 SKILL.md 直接起一個靜態伺服器。" >&2
  exit 2
fi

args=()
if [ -n "$target" ]; then
  if [ "$action" = start ]; then
    ascii "$target" || { echo "路徑裡有非 ASCII 字元，傳給 Windows 時會壞掉；先把檔案複製到純英數的路徑。" >&2; exit 2; }
    args+=(-Path "$(wslpath -w "$target")")
  else
    args+=(-Name "$target")
  fi
fi
[ -z "$ip" ] || args+=(-Ip "$ip")
[ -z "$port" ] || args+=(-Port "$port")
[ -z "$replace" ] || args+=(-Replace)
"$ps" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$(wslpath -w "$here/share.ps1")" "$action" ${args[@]+"${args[@]}"} | tr -d '\r'
