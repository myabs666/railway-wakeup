#!/usr/bin/env bash
# 下载并启动 keepawake.sh，显示一行结果后退出。
# 重复运行会用最新版本重启。

main() {
  local REPO="${KEEP_REPO:-myabs666/railway-wakeup}"
  local RAW="${KEEP_RAW:-https://raw.githubusercontent.com/$REPO/main}"
  local DIR="${KEEP_DIR:-$HOME/keepawake}"
  local STATE="${KEEP_STATE_DIR:-$HOME/.keepawake}"
  local out

  ok()   { printf '\033[32m[成功]\033[0m %s\n' "$*"; exit 0; }
  fail() { printf '\033[31m[失败]\033[0m %s\n' "$*"; exit 1; }

  mkdir -p "$DIR" || fail "无法创建目录 $DIR"
  curl -fsSL -m 30 "$RAW/keepawake.sh" -o "$DIR/keepawake.sh.new" 2>/dev/null ||
    fail "下载失败: $RAW/keepawake.sh"
  bash -n "$DIR/keepawake.sh.new" 2>/dev/null || fail "下载到的脚本不完整"
  mv "$DIR/keepawake.sh.new" "$DIR/keepawake.sh"
  chmod +x "$DIR/keepawake.sh"

  # 先停掉旧进程，保证结果反映的是这一次启动
  bash "$DIR/keepawake.sh" stop >/dev/null 2>&1
  out=$(bash "$DIR/keepawake.sh" start 2>&1) || fail "$out"

  # 等到第一次数据真正发出去，才算成功
  for _ in {1..12}; do
    grep -q '成功 [1-9]' "$STATE/stat" 2>/dev/null &&
      ok "保活已运行。查看: bash $DIR/keepawake.sh status"
    sleep 1
  done
  bash "$DIR/keepawake.sh" stop >/dev/null 2>&1
  fail "脚本启动了但数据发不出去，已停止。检查 KEEP_URL"
}

main "$@"
