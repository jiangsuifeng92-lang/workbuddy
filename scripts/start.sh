#!/bin/bash
# 前台启动 WorkBuddy 账号池网关（监听 127.0.0.1:8787）。Ctrl+C 停止。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GW="$ROOT/gateway2"

if [ ! -x "$GW/.venv/bin/python" ]; then
  echo "还没安装依赖，请先执行：bash scripts/install.sh" >&2
  exit 1
fi

cd "$GW"
# 本机回环地址不要走系统代理，避免本地调用被代理软件接管
export NO_PROXY="${NO_PROXY:+$NO_PROXY,}127.0.0.1,localhost"
export no_proxy="$NO_PROXY"

echo "WorkBuddy 账号池网关 → http://127.0.0.1:8787/dashboard  （Ctrl+C 停止）"
exec "$GW/.venv/bin/python" converter.py --host 127.0.0.1 --port 8787
