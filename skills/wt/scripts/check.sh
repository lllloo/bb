#!/usr/bin/env bash
# 列出移除一個 worktree 之前要知道的事實。只輸出，不刪、不改工作目錄、分支與設定；
# 要不要丟掉由讀輸出的人決定。
#
# 用法：check.sh <worktree 路徑> [--branch <分支>] [--base <整合分支完整 ref>]
#
#   --branch  要一起刪的分支。不給就用 worktree 目前所在的分支。
#   --base    整合分支的完整 ref，例如 refs/heads/main、refs/remotes/origin/main。
#             不給就讀 branch.<分支>.wt-base 的記錄。
#
# 不做 git fetch：比對的是本機現有的 ref，要最新狀態請先抓。
#
# 結束碼：0 每一項都查了、2 有項目沒查成（輸出裡標「未完成」）、
#         1 路徑不是可移除的 worktree、64 用法錯誤
set -u

usage() { echo "用法：$0 <worktree 路徑> [--branch <分支>] [--base <整合分支完整 ref>]" >&2; exit 64; }

path="" branch="" base="" base_from=""
while [ $# -gt 0 ]; do
  case "$1" in
    --branch) [ $# -ge 2 ] || usage; branch="$2"; shift 2 ;;
    --base)   [ $# -ge 2 ] || usage; base="$2"; base_from="參數"; shift 2 ;;
    -*)       usage ;;
    *)        [ -z "$path" ] || usage; path="$1"; shift ;;
  esac
done
[ -n "$path" ] || usage

p=$(CDPATH= cd -- "$path" 2>/dev/null && pwd -P) || { echo "路徑不存在：$path" >&2; exit 1; }
# 離開 worktree 再查：這支腳本自己的工作目錄才不會出現在程序清單裡。
cd / || exit 1

g() { git -C "$p" "$@"; }

top=$(g rev-parse --path-format=absolute --show-toplevel 2>/dev/null) || { echo "不是 git 工作目錄：$p" >&2; exit 1; }
top=$(CDPATH= cd -- "$top" && pwd -P)
[ "$top" = "$p" ] || { echo "不是 worktree 的根目錄：$p（根目錄是 $top）" >&2; exit 1; }
gitdir=$(g rev-parse --path-format=absolute --git-dir)
common=$(g rev-parse --path-format=absolute --git-common-dir)
[ "$gitdir" != "$common" ] || { echo "這是主 checkout，不是另外開的 worktree：$p" >&2; exit 1; }

incomplete=0
unfinished() { echo "  未完成：$1"; incomplete=1; }

head_ref=$(g symbolic-ref -q HEAD || true)
head_sha=$(g rev-parse --verify -q HEAD || true)
[ -n "$branch" ] || branch="${head_ref#refs/heads/}"
branch_ref=""
[ -z "$branch" ] || branch_ref="refs/heads/$branch"

echo "worktree：$p"
if [ -n "$head_ref" ]; then echo "HEAD：$head_ref"; else echo "HEAD：detached ${head_sha:-（沒有提交）}"; fi
echo "分支：${branch:-（沒有，HEAD 是 detached 且沒給 --branch）}"

# 整合分支：參數優先，否則讀開 worktree 時記下的基底。
if [ -z "$base" ] && [ -n "$branch" ]; then
  base=$(g config --local --get "branch.$branch.wt-base" || true)
  [ -z "$base" ] || base_from="wt-base 記錄"
fi
base_ok=0
if [ -z "$base" ]; then
  echo "整合分支：沒有記錄，也沒給 --base"
else
  case "$base" in
    refs/heads/*|refs/remotes/*)
      if [ "$base" = "$branch_ref" ]; then
        echo "整合分支：$base（$base_from）指向分支自己，無效"
      elif g rev-parse --verify -q "$base^{commit}" >/dev/null; then
        echo "整合分支：$base（$base_from）"; base_ok=1
      else
        echo "整合分支：$base（$base_from）已不存在，無效"
      fi ;;
    *) echo "整合分支：$base（$base_from）不是分支的完整 ref，無效" ;;
  esac
fi

# 一份提交清單，加上「併進整合分支會不會多出內容」的判定。
# squash 或 rebase 合回的分支，提交清單不是空的，內容卻已經在整合分支裡。
commits() {
  local label="$1" tip="$2" out tree rc
  echo
  echo "[還沒合回的提交] $label"
  if ! out=$(g log --oneline "$base..$tip" -- 2>&1); then
    unfinished "git log 失敗：$out"; return
  fi
  if [ -z "$out" ]; then echo "  無"; return; fi
  printf '%s\n' "$out" | sed 's/^/  /'
  tree=$(g merge-tree --write-tree "$base" "$tip" 2>/dev/null); rc=$?
  if [ $rc -eq 0 ] && [ "$tree" = "$(g rev-parse "$base^{tree}")" ]; then
    echo "  內容：已經在整合分支裡（併進去不會多出任何內容）"
  elif [ $rc -eq 0 ]; then
    echo "  內容：有整合分支沒有的內容"
  elif [ $rc -eq 1 ]; then
    echo "  內容：和整合分支有衝突，有整合分支沒有的內容"
  else
    unfinished "內容比對失敗（git merge-tree 結束碼 $rc），當成有整合分支沒有的內容"
  fi
}

if [ $base_ok -eq 1 ]; then
  if [ -n "$branch_ref" ]; then
    if g rev-parse --verify -q "$branch_ref^{commit}" >/dev/null; then
      commits "$branch_ref" "$branch_ref"
    else
      echo; echo "[還沒合回的提交] $branch_ref"; unfinished "分支不存在"
    fi
  fi
  # HEAD 不在這條分支上時多列一份：worktree 的 reflog 會跟著刪，
  # 不在任何分支上的提交移除後只剩 git fsck 找得到。
  if [ -n "$head_sha" ] && [ "$head_ref" != "$branch_ref" ]; then
    commits "worktree 的 HEAD（${head_ref:-detached}，不在 ${branch:-任何分支} 上）" "$head_sha"
  fi
else
  echo; echo "[還沒合回的提交]"; unfinished "沒有有效的整合分支，給 --base 再跑一次"
fi

echo
echo "[未提交與未追蹤的檔]"
if out=$(g status --short 2>&1); then
  if [ -z "$out" ]; then echo "  無"; else printf '%s\n' "$out" | sed 's/^/  /'; fi
else
  unfinished "git status 失敗：$out"
fi

echo
echo "[被 git 忽略的檔]（會跟著 worktree 一起刪，git 不會提示）"
if out=$(g ls-files --others --ignored --exclude-standard --directory 2>&1); then
  if [ -z "$out" ]; then echo "  無"; else printf '%s\n' "$out" | sed 's/^/  /'; fi
else
  unfinished "git ls-files 失敗：$out"
fi

# 只印 PID 和程序名：完整命令列可能含憑證。
echo
echo "[工作目錄在裡面的程序]（只涵蓋讀得到工作目錄的程序，容器裡的看不到）"
if readlink /proc/self/cwd >/dev/null 2>&1; then
  found=0
  for d in /proc/[0-9]*; do
    c=$(readlink "$d/cwd" 2>/dev/null) || continue
    case "$c" in
      "$p"|"$p"/*)
        comm=""; read -r comm 2>/dev/null <"$d/comm" || true
        echo "  ${d##*/} $comm"; found=1 ;;
    esac
  done
  [ $found -eq 1 ] || echo "  無"
else
  unfinished "這台機器沒有 Linux 的 /proc"
fi

# -prune：只印最上層那一個，不往下列。
echo
echo "[不屬於目前使用者的檔]（多半是容器以 root 建的，git worktree remove 刪不掉）"
if out=$(find "$p" ! -user "$(id -un)" -prune -print 2>&1); then
  if [ -z "$out" ]; then echo "  無"; else printf '%s\n' "$out" | sed 's/^/  /'; fi
else
  unfinished "find 失敗：$out"
fi

echo
if [ $incomplete -eq 0 ]; then echo "每一項都查了。"; exit 0; fi
echo "有項目沒查成，見上面標「未完成」的地方。"
exit 2
