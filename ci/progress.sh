#!/usr/bin/env bash
# 构建进度上报（给 GitHub Actions 用）
# 用法：source ci/progress.sh
#       progress 42 "编译" "Compiling Tweak.xm (3/5)"
#
# 原理：往当前 commit 写一条 commit status，context 固定为 build/progress，
#      description 格式 "百分比|阶段|最后一行日志"（最多 140 字）。
#      构建眼每 8 秒读一次，所以能在运行中看到真实百分比。
#
# 需要 workflow 顶部有：
#   permissions:
#     contents: read
#     statuses: write

progress() {
  local pct="${1:-0}"
  local stage="${2:-构建中}"
  local detail="${3:-}"
  [ -z "${GITHUB_TOKEN:-}" ] && return 0
  [ -z "${GITHUB_REPOSITORY:-}" ] && return 0
  [ -z "${GITHUB_SHA:-}" ] && return 0

  # 限流：2 秒内最多一次
  local now=${SECONDS:-0}
  if [ -n "${__PROGRESS_LAST:-}" ] && [ $((now - __PROGRESS_LAST)) -lt 2 ]; then
    return 0
  fi
  __PROGRESS_LAST=$now

  local text="${pct}|${stage}|${detail}"
  text=$(printf '%s' "$text" | cut -c1-140)

  local payload
  payload=$(jq -n --arg text "$text" \
    '{state:"pending", context:"build/progress", description:$text}')

  curl -sS -m 6 -o /dev/null \
    -X POST \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -d "$payload" \
    "https://api.github.com/repos/${GITHUB_REPOSITORY}/statuses/${GITHUB_SHA}" \
    || true
}

# 跑一次带进度的命令：make_progress total_files 30 70 "编译"
# 会把每一行 "Compiling xxx" 换算成 30%~70% 区间的百分比
run_with_progress() {
  local total="$1"
  local from="$2"
  local to="$3"
  local stage="$4"
  shift 4

  local count=0
  local line
  "$@" 2>&1 | while IFS= read -r line; do
    echo "$line"
    case "$line" in
      *Compiling*|*"Building"*|*"Linking"*)
        count=$((count + 1))
        local span=$((to - from))
        local denom=$total
        [ "$denom" -lt 1 ] && denom=1
        local pct=$((from + count * span / denom))
        progress "$pct" "$stage" "$line"
        ;;
    esac
  done
  return ${PIPESTATUS[0]:-0}
}
