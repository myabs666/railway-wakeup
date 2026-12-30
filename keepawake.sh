#!/usr/bin/env bash
# keepawake: 定期向外发送少量数据，尝试阻止 Railway cloud agent 因空闲而休眠。
# 用法: keepawake.sh {start|stop|status|log}
set -u

STATE_DIR="${KEEP_STATE_DIR:-$HOME/.keepawake}"
PID_FILE="$STATE_DIR/pid"
LOG_FILE="$STATE_DIR/log"
STAT_FILE="$STATE_DIR/stat"

URL="${KEEP_URL:-${RAILWAY_PUBLIC_DOMAIN:+https://$RAILWAY_PUBLIC_DOMAIN/}}"
BYTES="${KEEP_BYTES:-10240}"      # 每次发送的字节数
INTERVAL="${KEEP_INTERVAL:-7}"    # 两次发送之间的秒数

die() { echo "错误: $*" >&2; exit 1; }
now() { date '+%F %T'; }

log() {
  echo "$(now) $*" >>"$LOG_FILE"
  # 日志超过 500 行时只保留最后 200 行
  if [ "$(wc -l <"$LOG_FILE")" -gt 500 ]; then
    tail -n 200 "$LOG_FILE" >"$LOG_FILE.tmp" && mv "$LOG_FILE.tmp" "$LOG_FILE"
  fi
}

# 运行中则输出 PID。核对命令行，避免重启后 PID 被别的进程占用。
running_pid() {
  local pid
  pid=$(cat "$PID_FILE" 2>/dev/null) || return 1
  [ -r "/proc/$pid/cmdline" ] || return 1
  tr '\0' ' ' 2>/dev/null <"/proc/$pid/cmdline" | grep -q 'keepawake.* __run' || return 1
  echo "$pid"
}

run_loop() {
  local ok=0 fail=0 state=ok last t sent
  last=$(date +%s)
  trap 'log "已停止"; exit 0' TERM INT
  log "启动: $URL，每 ${INTERVAL}s 发送 ${BYTES} 字节"
  while true; do
    t=$(date +%s)
    [ $((t - last)) -gt 60 ] && log "注意: 中断了 $((t - last)) 秒"
    last=$t

    # 只关心数据是否发出去了，服务器返回什么状态码都可以
    sent=$(head -c "$BYTES" /dev/zero |
      curl -s -m 5 -o /dev/null -w '%{size_upload}' \
        -H 'Content-Type: application/octet-stream' --data-binary @- "$URL")

    if [ "${sent:-0}" -ge "$BYTES" ] 2>/dev/null; then
      ok=$((ok + 1))
      [ $state = fail ] && log "恢复发送"
      state=ok
    else
      fail=$((fail + 1))
      [ $state = ok ] && log "发送失败（只发出 ${sent:-0} 字节）"
      state=fail
    fi
    printf '成功 %d 次，失败 %d 次，最后一次 %s\n' "$ok" "$fail" "$(now)" >"$STAT_FILE"

    sleep "$INTERVAL" & wait $!
  done
}

start() {
  local pid
  if pid=$(running_pid); then echo "已经在运行 (PID $pid)"; return 0; fi
  for c in curl setsid; do command -v $c >/dev/null || die "缺少命令 $c"; done
  [ -n "$URL" ] || die "没有目标地址，请这样运行: KEEP_URL=https://你的域名/ $0 start"
  [[ $BYTES =~ ^[0-9]+$ && $BYTES -ge 8192 ]] || die "KEEP_BYTES 必须是不小于 8192 的整数"
  [[ $INTERVAL =~ ^[0-9]+$ && $INTERVAL -ge 1 && $INTERVAL -le 9 ]] || die "KEEP_INTERVAL 必须是 1 到 9"
  rm -f "$STAT_FILE"
  KEEP_URL="$URL" KEEP_BYTES="$BYTES" KEEP_INTERVAL="$INTERVAL" KEEP_STATE_DIR="$STATE_DIR" \
    setsid -f bash "$(readlink -f "$0")" __run </dev/null >/dev/null 2>&1
  sleep 1
  pid=$(running_pid) || die "启动失败，查看 $LOG_FILE"
  echo "已启动 (PID $pid)"
}

stop() {
  local pid
  if pid=$(running_pid); then
    kill "$pid" || die "无法停止 PID $pid"
    # 进程可能正在发送数据，等它真正退出
    for _ in $(seq 1 100); do
      running_pid >/dev/null || break
      sleep 0.1
    done
    running_pid >/dev/null && die "进程没有退出 (PID $pid)"
    echo "已停止"
  else
    echo "没有在运行"
  fi
  rm -f "$PID_FILE"
}

status() {
  local pid
  if pid=$(running_pid); then
    echo "运行中 (PID $pid，已运行 $(ps -o etime= -p "$pid" | tr -d ' '))"
  elif [ -f "$PID_FILE" ]; then
    echo "进程不在了：机器可能休眠或重启过，也可能进程被结束了"
  else
    echo "没有在运行"
  fi
  [ -f "$STAT_FILE" ] && cat "$STAT_FILE"
  return 0
}

mkdir -p "$STATE_DIR" || die "无法创建 $STATE_DIR"
case "${1:-}" in
  start)  start ;;
  stop)   stop ;;
  status) status ;;
  log)    tail -n 30 "$LOG_FILE" 2>/dev/null || echo "还没有日志" ;;
  __run)  echo $$ >"$PID_FILE"; run_loop ;;
  *)      echo "用法: $0 {start|stop|status|log}"; exit 1 ;;
esac
