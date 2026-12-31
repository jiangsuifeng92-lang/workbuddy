#!/bin/bash
# macOS 可选：把账号池网关注册成 launchd 用户任务（开机/登录自启，崩溃自动拉起）。
# 注意：必须在「终端.app」里直接运行，自动化/沙箱环境里 launchctl bootstrap 会被系统拒绝。
# 卸载：launchctl bootout "gui/$(id -u)/com.workbuddy-pool.gateway"
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GW="$ROOT/gateway2"
LABEL="com.workbuddy-pool.gateway"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
UID_NUM="$(id -u)"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "本脚本仅用于 macOS；Linux 可用 systemd 自行注册：$GW/.venv/bin/python $GW/converter.py --host 127.0.0.1 --port 8787"
  exit 1
fi
if [ ! -x "$GW/.venv/bin/python" ]; then
  echo "还没安装依赖，请先执行：bash scripts/install.sh" >&2
  exit 1
fi

mkdir -p "$ROOT/logs" "$HOME/Library/LaunchAgents"
launchctl bootout "gui/$UID_NUM/$LABEL" 2>/dev/null || true

# 端口被手工进程占用时先停掉（否则 launchd 实例会启动失败并反复重启）
OLD_PID="$(/usr/sbin/lsof -ti tcp:8787 -sTCP:LISTEN 2>/dev/null | head -1 || true)"
if [ -n "$OLD_PID" ]; then
  echo "停止占用 8787 的进程 pid=$OLD_PID"
  kill "$OLD_PID" 2>/dev/null || true
  sleep 1
fi

cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array>
    <string>$GW/.venv/bin/python</string>
    <string>converter.py</string>
    <string>--host</string><string>127.0.0.1</string>
    <string>--port</string><string>8787</string>
  </array>
  <key>WorkingDirectory</key><string>$GW</string>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ThrottleInterval</key><integer>10</integer>
  <key>StandardOutPath</key><string>$ROOT/logs/gateway.out.log</string>
  <key>StandardErrorPath</key><string>$ROOT/logs/gateway.err.log</string>
  <key>EnvironmentVariables</key><dict>
    <key>HTTP_PROXY</key><string></string>
    <key>HTTPS_PROXY</key><string></string>
    <key>http_proxy</key><string></string>
    <key>https_proxy</key><string></string>
    <key>ALL_PROXY</key><string></string>
    <key>all_proxy</key><string></string>
    <key>NO_PROXY</key><string>127.0.0.1,localhost</string>
    <key>no_proxy</key><string>127.0.0.1,localhost</string>
  </dict>
</dict></plist>
EOF

if launchctl bootstrap "gui/$UID_NUM" "$PLIST"; then
  echo "已注册 $LABEL（日志：$ROOT/logs/gateway.*.log）"
else
  echo "注册失败：请确认是在终端.app 里直接运行本脚本；可重试 launchctl bootstrap gui/$UID_NUM $PLIST" >&2
  exit 1
fi
sleep 3
echo "8787 监听 pid：$(/usr/sbin/lsof -ti tcp:8787 -sTCP:LISTEN 2>/dev/null | head -1 || echo '尚未就绪，稍等几秒再查')"
