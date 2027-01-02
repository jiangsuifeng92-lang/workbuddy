# workbuddy-pool · WorkBuddy 多账号额度池

把多个 **WorkBuddy / CodeBuddy** 账号的可用额度聚合成一个 **OpenAI / Anthropic 兼容 API**：本机跑一个账号池网关（`gateway2`，8787 端口）负责多账号轮换、自动刷新凭证、自动签到；再配 **New API**（3000 端口，Docker 官方镜像）对外发令牌、管渠道、管模型，方便接到你自己的客户端或 API 系统里。

> 第一次用？直接看 **[USAGE.md](USAGE.md)（从零到调用的分步使用说明）**。

> 本项目是 [codebuddy2api](https://github.com/maiphucgiang/codebuddy2api)（MIT）的精简分支：保留 WorkBuddy 账号池与扫码授权，移除了 Trae 代理、本机运维等专属模块。New API 为独立的开源项目（AGPLv3），本仓库只提供 Docker Compose 部署文件，不包含其源码。

> ⚠️ **必读：加入池子的账号不能和你在桌面端/网页登录的账号重复。** 同一个 WorkBuddy 账号同一时间只能一处在线——如果它已经在你的 WorkBuddy 桌面端（或 Agent 里）登录着，再扫码加进池子，两边会**互相挤下线**，导致池子频繁掉线、请求失败。正确做法：池子用**其他账号**；如果只有这一个号，先在桌面端退出登录再用它扫码授权（池子靠保存的凭证自动刷新，不用一直开着桌面端）。

```
客户端 / 你的程序（OpenAI 协议，sk- 令牌）
        │
        ▼
  New API  :3000   —— 令牌 / 渠道 / 模型 / 用量统计
        │
        ▼
  账号池网关 :8787  —— WorkBuddy 多账号轮换、自动刷新凭证、自动签到
        │
        ▼
  WorkBuddy / CodeBuddy 上游（多个账号）
```

## 功能

- 多账号自动选路与轮换，凭证按账号独立保存、自动刷新，一个账号不行自动换下一个
- 网页控制台扫码添加账号（支持国内 / 国际站点），查看额度、签到状态，一键签到，个人账号默认自动签到
- 兼容 Chat Completions、Responses、Anthropic Messages，支持工具调用与流式输出
- 通过 New API 对外统一发 token，可按模型/额度/用户做分发
- 全程只监听本机回环地址，数据保存在本地

## 环境要求

| 组件 | 要求 |
|---|---|
| 系统 | macOS 12+ 或 Linux（原生运行）；Windows 建议用 WSL |
| Python | 3.12 或更高（账号池网关） |
| Docker + Compose | 可选，用于跑 New API（`docker compose`） |
| 网络 | 能访问 WorkBuddy / CodeBuddy 站点 |

## 快速开始

### 1. 安装并启动账号池网关

```bash
git clone https://github.com/jiangsuifeng92-lang/workbuddy.git
cd workbuddy
bash scripts/install.sh      # 建虚拟环境、装依赖、生成随机密码与 API Key
bash scripts/start.sh        # 启动网关，监听 127.0.0.1:8787
```

`install.sh` 会生成随机的 **推理 API Key**（`wb-` 开头），它同时是控制台 `admin` 的**初始登录密码**；两者都保存在 `gateway2/.env` 中（该文件不进版本库，注意备份）。

### 2. 添加 WorkBuddy 账号

浏览器打开 <http://127.0.0.1:8787/dashboard>，用 `admin` + `CODEBUDDY2API_KEY`（初始密码，登录后可在控制台修改）登录：

1. 进入「**凭证**」页 → 点「**添加 WorkBuddy 账号**」
2. 选择站点（国内 / 国际）→ 打开官方授权页，用**另一个** WorkBuddy 账号扫码授权
3. 重复以上步骤可以添加多个账号；页面上能看到每个账号的启用状态、签到状态与额度
4. 账号默认参与轮换，个人账号默认开启每小时自动签到；也可以点页面上的「一键签到（今日已签 x/y）」

注意事项：

- **同一个账号不能同时在 WorkBuddy 桌面端和池里在线**，会互相踢下线；要挂进池里的账号建议先在桌面端退出登录
- 账号文件保存在 `gateway2/auth/`，不要公开或提交到仓库

### 3. 启动 New API 并接入

> **New API 不包含在本仓库里，也不需要你下载它的源码。** 下面这条 `docker compose up -d` 会自动从 Docker Hub 拉取 New API 官方镜像 `calciumion/new-api:latest` 并启动（首次需要联网，镜像约几百 MB）。

```bash
docker compose up -d
```

**如果本机没有装 Docker**（两种替代方式）：

- 直接跳过 New API：用网关自己的 `http://127.0.0.1:8787/v1` + `CODEBUDDY2API_KEY`（见本节末尾），功能不受影响，只是少了多令牌/多用户/用量统计
- 或者手动下载官方二进制：打开 <https://github.com/QuantumNous/new-api/releases>，按 Release 页说明下载你系统对应的文件（如 `new-api-macos-v1.0.0`、`new-api-arm64-v1.0.0`、Windows 的 `.exe`），`chmod +x` 后直接运行，它默认监听 3000 端口。这种「本机直跑」方式下，下面添加渠道时 Base URL 要填 `http://127.0.0.1:8787` 而不是 `host.docker.internal`

1. 打开 <http://127.0.0.1:3000>，按首次向导创建管理员账号（数据库用默认 SQLite 即可）
2. 「**渠道**」→「**添加渠道**」：

   | 字段 | 填写 |
   |---|---|
   | 类型 | 高级自定义（Advanced Custom） |
   | 名称 | WorkBuddy 账号池（随意） |
   | Base URL | `http://host.docker.internal:8787` |
   | 密钥 | `gateway2/.env` 里的 `CODEBUDDY2API_KEY`（`wb-` 开头） |
   | 模型 | 从网关的模型列表里选，如 `deepseek-v4.1-flash`、`mimo-v2.6-pro`、`glm-5.4`、`kimi-k3.2-flash` 等（启动网关后访问 `http://127.0.0.1:8787/v1/models` 或控制台「模型」页查看完整列表） |
   | 高级路由 | `/v1/chat/completions`、`/v1/responses`、`/v1/messages`、`/v1/models` 均原样转发（converter 选 `none`） |

   > 如果使用的 New API 版本没有「高级自定义」类型，可改用「OpenAI 兼容」类型，Base URL 填 `http://host.docker.internal:8787`（若请求 404 再试 `http://host.docker.internal:8787/v1`）。
   >
   > 高级自定义的等价 JSON 配置（仅供参考，在页面里按向导勾选即可）：
   > ```json
   > {"advanced_custom":{"advanced_routes":[
   >   {"incoming_path":"/v1/responses","upstream_path":"/v1/responses","converter":"none"},
   >   {"incoming_path":"/v1/chat/completions","upstream_path":"/v1/chat/completions","converter":"none"},
   >   {"incoming_path":"/v1/messages","upstream_path":"/v1/messages","converter":"none"},
   >   {"incoming_path":"/v1/models","upstream_path":"/v1/models","converter":"none"}
   > ]}}
   > ```
   >
   > New API 如果不是用 Docker 跑的（比如本机直跑二进制），Base URL 改成 `http://127.0.0.1:8787` 即可。

3. 「**令牌**」页新建令牌，配置可用模型与额度，拿到 `sk-...` 令牌
4. 客户端（Cherry Studio / ChatBox / 脚本等）配置：
   - Base URL：`http://127.0.0.1:3000/v1`
   - API Key：上一步的 `sk-...`
   - 模型：你刚才在渠道里勾选的模型名

验证一下：

```bash
curl http://127.0.0.1:3000/v1/chat/completions \
  -H "Authorization: Bearer sk-你的令牌" \
  -H "Content-Type: application/json" \
  -d '{"model":"deepseek-v4.1-flash","messages":[{"role":"user","content":"你好"}],"stream":false}'
```

也可以直接跳过 New API，用 `http://127.0.0.1:8787/v1` + `CODEBUDDY2API_KEY` 访问网关。

## 配置说明（gateway2/.env）

`install.sh` 会自动生成以下内容，通常不需要手动改：

| 变量 | 说明 |
|---|---|
| `CODEBUDDY2API_BIND` / `CODEBUDDY2API_PORT` | 网关监听地址与端口，默认 `127.0.0.1` / `8787` |
| `CODEBUDDY2API_AUTH_PATH` | 账号凭证与数据库目录，默认 `./auth` |
| `CODEBUDDY2API_KEY` | 推理 API Key（客户端 / New API 渠道用），同时是控制台 `admin` 的初始登录密码；`install.sh` 随机生成 |
| `CODEBUDDY2API_ADMIN_CSRF` | 管理接口 CSRF 校验，默认开启 |

其他可选配置见 `gateway2/.env.example`。

## 开机自启

- **New API**：`docker compose up -d` 已带 `restart: unless-stopped`，Docker 启动后自动拉起
- **账号池网关（macOS）**：在「终端.app」里执行 `bash scripts/install-launchd.sh`，会注册 launchd 任务 `com.workbuddy-pool.gateway`（登录自启、崩溃拉起、日志在 `logs/gateway.*.log`）
  卸载：`launchctl bootout "gui/$(id -u)/com.workbuddy-pool.gateway"`
- **账号池网关（Linux）**：自行写一个 systemd service，ExecStart 为 `gateway2/.venv/bin/python gateway2/converter.py --host 127.0.0.1 --port 8787`，WorkingDirectory 指向 `gateway2`

## 常见问题

- **启动后 8787 没反应**：看 `logs/gateway.err.log`；确认 `gateway2/.env` 存在且 `gateway2/.venv` 已建好
- **控制台登录不了**：初始密码就是 `gateway2/.env` 里的 `CODEBUDDY2API_KEY`（登录后在「设置/账户」里改）；登录页不会显示密码
- **添加账号时提示要重新授权**：二维码过期或该账号已在桌面端登录，先在桌面端退出再扫
- **添加多个账号后不稳定**：不要同一账号两处登录；每个账号用独立的 WorkBuddy 客户端授权
- **开了 Clash / 系统代理后本机请求异常**：本地回环地址应走直连，`scripts/start.sh` 已设置 `NO_PROXY=127.0.0.1,localhost`；如果 New API 在 Docker 里，`host.docker.internal` 也是走本机，无需代理
- **New API 容器里访问不到网关**：确认 `docker-compose.yml` 保留了 `extra_hosts: host.docker.internal:host-gateway`，且网关在宿主机 `127.0.0.1:8787` 运行
- **改了 `.env` 不生效**：重启网关（`Ctrl+C` 后重新 `bash scripts/start.sh`，或 `launchctl kickstart -k gui/$(id -u)/com.workbuddy-pool.gateway`）
- **想完全清空数据**：停止服务后删除 `gateway2/auth/`（账号与凭证全没，需重新授权）

## 目录结构

```
workbuddy-pool/
├── gateway2/                 # 账号池网关（基于 codebuddy2api，MIT）
│   ├── converter.py          # 服务入口
│   ├── app/                  # 后端（凭证池、管理 API、自动签到等）
│   ├── web/                  # 网页控制台源码 + 预构建 dist
│   ├── .env.example          # 配置示例
│   └── auth/                 # 运行后生成：账号凭证与数据库（不入库）
├── scripts/
│   ├── install.sh            # 建环境、装依赖、生成 .env
│   ├── start.sh              # 前台启动网关
│   └── install-launchd.sh    # macOS 开机自启
├── docker-compose.yml        # New API 官方镜像部署
├── LICENSE                   # MIT
├── README.md                 # 项目介绍与对接说明
└── USAGE.md                  # 分步使用指南（推荐先读）
```

## 安全与免责声明

- 管理面板和网关默认只监听 `127.0.0.1`；**不要**把 8787 / 3000 直接暴露到公网，必须加反向代理、HTTPS 和强密码
- `gateway2/.env`、`gateway2/auth/` 含密码、API Key 和账号凭证，不要公开、不要提交到 git
- 本项目只负责把**你本人合法持有的 WorkBuddy 账号**凭证聚合调用，账号必须来自官方客户端的授权登录
- 多账号轮换、自动签到等行为可能违反服务方用户协议或触发风控（限流、封号等），风险由使用者自行承担；请遵守相关服务条款与法律法规
- 本项目仅供学习与个人研究使用，不提供任何账号或额度

## 致谢 / License

- [codebuddy2api](https://github.com/maiphucgiang/codebuddy2api)（MIT，© 2026 墨菊）：账号池网关的基础
- [New API](https://github.com/QuantumNous/new-api)（AGPLv3）：模型分发网关（独立项目，通过 Docker 镜像使用）
- 本项目代码以 MIT 协议开源，见 [LICENSE](LICENSE)
