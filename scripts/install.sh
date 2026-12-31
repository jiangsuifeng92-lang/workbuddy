#!/bin/bash
# 首次安装：创建 Python 虚拟环境、装依赖、生成 gateway2/.env（随机管理密码与 API Key）。
# 用法：bash scripts/install.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GW="$ROOT/gateway2"
PY="${PYTHON_BIN:-python3}"

if ! command -v "$PY" >/dev/null 2>&1; then
  echo "找不到 python3，请先安装 Python 3.12 或更高版本。" >&2
  exit 1
fi
if ! "$PY" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 12) else 1)'; then
  echo "需要 Python 3.12 或更高版本，当前：$("$PY" --version 2>&1)" >&2
  exit 1
fi

echo "== 1/3 创建虚拟环境 gateway2/.venv =="
if [ ! -x "$GW/.venv/bin/python" ]; then
  "$PY" -m venv "$GW/.venv"
fi

echo "== 2/3 安装 Python 依赖 =="
"$GW/.venv/bin/python" -m pip install --disable-pip-version-check -q -r "$GW/requirements.txt"

echo "== 3/3 生成 gateway2/.env =="
if [ ! -f "$GW/.env" ]; then
  API_KEY="wb-$("$GW/.venv/bin/python" -c 'import secrets; print(secrets.token_hex(16))')"
  cat > "$GW/.env" <<EOF
CODEBUDDY2API_BIND=127.0.0.1
CODEBUDDY2API_PORT=8787
CODEBUDDY2API_AUTH_PATH=./auth
CODEBUDDY2API_KEY=$API_KEY
CODEBUDDY2API_ADMIN_CSRF=true
EOF
  chmod 600 "$GW/.env"
  echo "已生成 gateway2/.env（随机 API Key，同时作为控制台初始登录密码）"
else
  echo "已存在 gateway2/.env，保持不变"
fi

# 网页控制台：仓库里带了预构建的 gateway2/web/dist；缺失时才尝试本地构建
if [ ! -f "$GW/web/dist/index.html" ]; then
  if command -v npm >/dev/null 2>&1; then
    echo "未找到预构建网页，尝试用 npm 构建 gateway2/web ..."
    (cd "$GW/web" && npm install --no-audit --no-fund && npm run build)
  else
    echo "警告：缺少 gateway2/web/dist 且未装 npm，网页控制台将不可用。" >&2
  fi
fi

API_KEY="$(grep '^CODEBUDDY2API_KEY=' "$GW/.env" | head -1 | cut -d= -f2-)"

cat <<EOF

安装完成。

  启动网关：   bash scripts/start.sh
  管理面板：   http://127.0.0.1:8787/dashboard
  管理账号：   admin
  管理密码：   ${API_KEY:-（见 gateway2/.env 的 CODEBUDDY2API_KEY）}
  推理 API Key：${API_KEY:-（见 gateway2/.env 的 CODEBUDDY2API_KEY）}   ← 填到 New API 的渠道里
  （管理密码与推理 Key 相同，登录后可在控制台修改；都保存在 gateway2/.env）

启动网关后，用浏览器打开管理面板 → 「凭证」→「添加 WorkBuddy 账号」扫码添加账号。
EOF
