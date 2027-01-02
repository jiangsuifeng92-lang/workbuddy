# 使用说明（从零到调用）

这份说明书面向第一次使用的人，按顺序做完就能用：**装网关 → 加 WorkBuddy 账号 → 拿 API → 接自己的客户端或 New API**。

整体链路只有两段：

```
你的客户端 / 程序  ──►  New API :3000（可选）  ──►  账号池网关 :8787  ──►  WorkBuddy 上游
                      令牌/渠道/模型/用量统计        多账号轮换 + 自动签到
```

只想要一个本地 API 的话，**可以跳过 New API**，直接用网关的 `http://127.0.0.1:8787/v1` + `CODEBUDDY2API_KEY`。

## ⚠️ 开始前必读：账号不能重复登录

**加入账号池的 WorkBuddy 账号，必须和你在桌面端 / 网页里登录的账号区分开。**

- 同一个 WorkBuddy 账号**同一时间只能有一处在线**；如果这个号正在你的 WorkBuddy 桌面端或 Agent 里登录，又扫码加进了池子，两边会**互相挤下线**，池子里的请求会失败或频繁掉线
- 做法一（推荐）：准备**另外的** WorkBuddy 账号专门挂池子，日常桌面端继续用主号
- 做法二：只有一个号时，先在桌面端退出登录，再扫码加入池子；池子会保存凭证自动刷新，之后不需要开桌面端（要再用桌面端时把池子里的这个号停用）
- 每个账号只需扫码授权一次，授权后在「凭证」页能看到启用状态、签到状态与额度

---

## 一、准备工作

| 项目 | 要求 |
|---|---|
| 操作系统 | macOS 12+ / Linux；Windows 建议 WSL2 |
| Python | 3.12 或更高（`python3 --version` 检查） |
| Docker + Compose | 可选，只有要跑 New API 时才需要 |
| WorkBuddy 账号 | 一个或多个，必须能正常在官方客户端登录 |
| 网络 | 能访问 WorkBuddy / CodeBuddy 官网和 PyPI；本机如有代理，请让回环地址走直连 |

> 账号数量：1 个就能跑；多个账号会自动轮换。**同一个账号同一时间只能在一处在线**（桌面端登录和池里同时用会互相踢下线）。

---

## 二、安装并启动账号池网关

```bash
git clone https://github.com/jiangsuifeng92-lang/workbuddy.git
cd workbuddy
bash scripts/install.sh
bash scripts/start.sh
```

- `install.sh` 做三件事：建 `gateway2/.venv` 虚拟环境、安装 Python 依赖、生成 `gateway2/.env`（里面有一个随机 `CODEBUDDY2API_KEY`）。
- 安装完成后屏幕会打印 **管理密码** 和 **推理 API Key** —— 它们**是同一个值**，都是 `gateway2/.env` 里的 `CODEBUDDY2API_KEY`（`wb-` 开头）。记下来，或者随时查看：

  ```bash
  grep CODEBUDDY2API_KEY gateway2/.env
  ```

- `start.sh` 是前台运行，看到监听 `127.0.0.1:8787` 就好了；按 `Ctrl+C` 停止。
- 让网关在后台长期运行（macOS）：

  ```bash
  bash scripts/install-launchd.sh
  ```

  它会在「终端.app」里注册 `com.workbuddy-pool.gateway`，登录自启、崩溃拉起，日志写到 `logs/gateway.*.log`。
  查看状态 / 重启 / 卸载：

  ```bash
  lsof -nP -iTCP:8787 -sTCP:LISTEN
  launchctl kickstart -k "gui/$(id -u)/com.workbuddy-pool.gateway"
  launchctl bootout "gui/$(id -u)/com.workbuddy-pool.gateway"
  ```

  Linux 可用 systemd，`ExecStart` 填 `gateway2/.venv/bin/python converter.py --host 127.0.0.1 --port 8787`，工作目录指向 `gateway2`。

---

## 三、登录控制台，添加 WorkBuddy 账号

### 1. 打开控制台

浏览器访问 <http://127.0.0.1:8787/dashboard>：

- 用户名：`admin`
- 密码：`gateway2/.env` 里的 `CODEBUDDY2API_KEY`

> 登录后可在「设置」里修改管理密码。「密钥」页还能额外创建多个 API Key，方便区分不同调用方。

### 2. 添加账号（加几个就重复几次）

1. 进入左侧「**凭证**」页，点「**添加 WorkBuddy 账号**」
2. 选站点（国内站 / 国际站），页面会给出官方授权页链接 / 二维码
3. 用**另一个** WorkBuddy 账号扫码或打开链接授权
4. 授权完成后回到控制台，就能看到该账号：启用状态、签到状态、额度、过期时间等

要点：

- **先用哪个号挂池子，就先在那个 WorkBuddy 桌面端/网页退出登录**，避免同号两处在线互踢
- 添加后在卡片里可以单独「启用 / 停用 / 删除」某个账号；停用的账号不参与轮换
- 账号凭证保存在 `gateway2/auth/`，整个目录就是你的账号数据，**不要公开、不要提交到 git**

### 3. 签到与额度

- 每个个人账号默认开启**每小时自动检查并签到**，首次启动约 30 秒后跑一次
- 凭证页顶部有「**一键签到（今日已签 x/y）**」按钮，点一下立刻给所有账号签一遍
- 每个账号卡片和列表里都有签到状态：今日已签 / 今日未签 / 上次已签·日期 / 上次失败·日期 / 尚未签到
- 额度剩余情况直接在同一页看；模型是否可用、速率如何可以在「模型」页查看

### 4. 确认账号可用

「凭证」页的账号都启用后，用 API Key 查一下模型列表：

```bash
KEY=$(grep '^CODEBUDDY2API_KEY=' gateway2/.env | cut -d= -f2-)
curl -s http://127.0.0.1:8787/v1/models \
  -H "Authorization: Bearer $KEY"
```

返回里有 `data[].id` 列表，挑一个模型名（例如 `deepseek-v4.1-flash`、`mimo-v2.6-pro`、`glm-5.4`、`kimi-k3.2-flash` 等，具体取决于你的账号）用于下面的调用。

---

## 四、直接使用网关（不接 New API）

网关同时兼容 **Chat Completions**、**Responses** 和 **Anthropic Messages**，支持流式输出和工具调用。

### Chat Completions

```bash
KEY=$(grep '^CODEBUDDY2API_KEY=' gateway2/.env | cut -d= -f2-)
curl http://127.0.0.1:8787/v1/chat/completions \
  -H "Authorization: Bearer $KEY" \
  -H "Content-Type: application/json" \
  -d '{"model":"deepseek-v4.1-flash","messages":[{"role":"user","content":"你好"}],"stream":false}'
```

### Python（openai SDK）

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://127.0.0.1:8787/v1",
    api_key="wb-你的key",   # gateway2/.env 里的 CODEBUDDY2API_KEY
)
resp = client.chat.completions.create(
    model="deepseek-v4.1-flash",  # 换成 /v1/models 里实际有的
    messages=[{"role": "user", "content": "你好"}],
)
print(resp.choices[0].message.content)
```

### Anthropic 协议（/v1/messages）

```bash
curl http://127.0.0.1:8787/v1/messages \
  -H "x-api-key: $KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "Content-Type: application/json" \
  -d '{"model":"deepseek-v4.1-flash","max_tokens":1024,"messages":[{"role":"user","content":"你好"}]}'
```

### 常见客户端怎么填

| 客户端 | Base URL | API Key | 模型 |
|---|---|---|---|
| Cherry Studio / ChatBox | `http://127.0.0.1:8787/v1` | `CODEBUDDY2API_KEY` | 从 `/v1/models` 里选 |
| Claude Code 类（Anthropic 协议） | `http://127.0.0.1:8787` | `CODEBUDDY2API_KEY` | 同上 |
| Codex 类（Responses 协议） | `http://127.0.0.1:8787/v1` | `CODEBUDDY2API_KEY` | 同上 |

---

## 五、接入 New API（对外发令牌、多用户、统计用量）

New API 是可选的一层：由它统一发 `sk-` 令牌、管理渠道和可用模型，再转发给账号池网关。它本身是独立开源项目（[QuantumNous/new-api](https://github.com/QuantumNous/new-api)），**不包含在本仓库里，也不需要下载源码**：下面的 `docker compose up -d` 会自动拉取官方镜像 `calciumion/new-api:latest`（首次需联网，镜像约几百 MB）。

```bash
docker compose up -d
docker compose logs -f new-api   # 看到启动完成后按 Ctrl+C
```

> **没有 Docker 的电脑怎么办？**
> - 直接跳过本章，用网关自己的 `http://127.0.0.1:8787/v1` + `CODEBUDDY2API_KEY`（见第四节），同样能调模型
> - 或者到 <https://github.com/QuantumNous/new-api/releases> 按说明下载对应系统的官方二进制 / 安装包，解压后 `chmod +x` 运行，默认监听 3000 端口；这种方式下本章的 Base URL 填 `http://127.0.0.1:8787`

1. 打开 <http://127.0.0.1:3000>，首次进入按向导创建管理员账号（数据库用默认 SQLite 即可）
2. 「**渠道**」→「**添加渠道**」，按下表填写：

   | 字段 | 填写 |
   |---|---|
   | 类型 | 高级自定义（Advanced Custom） |
   | 名称 | WorkBuddy 账号池（任意） |
   | Base URL | `http://host.docker.internal:8787` |
   | 密钥 | `gateway2/.env` 里的 `CODEBUDDY2API_KEY` |
   | 模型 | 填网关 `/v1/models` 返回的模型名，逗号分隔 |

   高级路由按页面向导添加这四条，全部原样转发（converter 选 `none`）：

   | 入站路径 | 上游路径 | converter |
   |---|---|---|
   | `/v1/chat/completions` | `/v1/chat/completions` | `none` |
   | `/v1/responses` | `/v1/responses` | `none` |
   | `/v1/messages` | `/v1/messages` | `none` |
   | `/v1/models` | `/v1/models` | `none` |

   > 新版 New API 没有「高级自定义」时，改用「OpenAI 兼容」类型，Base URL 先试 `http://host.docker.internal:8787`，若 404 再试 `http://host.docker.internal:8787/v1`。
   > New API 不是用 Docker 跑（例如本机直跑二进制）时，Base URL 换成 `http://127.0.0.1:8787`。

3. 「**令牌**」页新建令牌：勾选允许的模型、设置额度或有效期，拿到 `sk-...`
4. 客户端配置：
   - Base URL：`http://127.0.0.1:3000/v1`
   - API Key：刚创建的 `sk-...`
   - 模型：令牌里勾选的模型名

验证：

```bash
curl http://127.0.0.1:3000/v1/chat/completions \
  -H "Authorization: Bearer sk-你的令牌" \
  -H "Content-Type: application/json" \
  -d '{"model":"deepseek-v4.1-flash","messages":[{"role":"user","content":"你好"}],"stream":false}'
```

---

## 六、日常运维

| 想做什么 | 怎么做 |
|---|---|
| 看网关日志 | `tail -f logs/gateway.err.log`，或控制台「日志」页 |
| 重启网关 | 前台运行就 `Ctrl+C` 再 `bash scripts/start.sh`；launchd 用 `launchctl kickstart -k ...` |
| 重启 New API | `docker compose restart` |
| 备份账号数据 | 停止网关后复制整个 `gateway2/auth/` 目录（含凭证与数据库，注意保密） |
| 清空账号重来 | 停止网关，删除 `gateway2/auth/`，再启动重新扫码授权 |
| 升级代码 | `git pull`，再 `bash scripts/install.sh`（已存在的 `.env` 不会被覆盖），最后重启网关 |
| 批量签到 | 控制台「凭证」页「一键签到（今日已签 x/y）」按钮 |
| 换管理密码 | 控制台「设置」页修改；或改 `gateway2/.env` 里的 `CODEBUDDY2API_KEY` 后重启 |
| 只保留某个账号干活 | 「凭证」页把其他账号停用即可，停用不删凭证 |

---

## 七、常见问题排查

| 现象 | 原因 / 处理 |
|---|---|
| 8787 连不上 | 看 `logs/gateway.err.log`；确认 `gateway2/.venv` 和 `gateway2/.env` 存在；`lsof -nP -iTCP:8787 -sTCP:LISTEN` 确认有监听 |
| 控制台登录不了 | 初始密码 = `gateway2/.env` 里的 `CODEBUDDY2API_KEY`（登录页不会提示密码是什么） |
| 扫码后要求重新授权 | 授权链接过期，或该账号已在桌面端在线；先在桌面端退出再扫 |
| 请求返回 401/403 | Key 不对或账号全部停用/凭证过期；先用 `/v1/models` 验证 Key，再去「凭证」页看账号状态 |
| 请求返回无可用账号 / 模型不存在 | 账号没启用，或模型名不在 `/v1/models` 里 |
| New API 容器访问不到网关 | 确认 `docker-compose.yml` 里有 `host.docker.internal:host-gateway`；确认网关监听在宿主机的 `127.0.0.1:8787` |
| 开了 Clash / 系统代理后本机请求异常 | 本地回环地址应直连：`scripts/start.sh` 已设置 `NO_PROXY=127.0.0.1,localhost`；curl 测试时可临时加 `--noproxy '*'` |
| 改了 `.env` 不生效 | 重启网关 |
| 同一账号老掉线 | 该账号同时还在 WorkBuddy 桌面端/网页登录，退出其中一处 |

---

## 八、安全提醒

- 网关（8787）和 New API（3000）默认只监听 `127.0.0.1`。**不要直接暴露公网**；需要远程访问请加反向代理、HTTPS 和强密码。
- `gateway2/.env`、`gateway2/auth/` 里有 API Key、管理密码和账号凭证，不要截图、不要上传、不要提交到 git。
- 只有**你本人合法持有**的账号才可以放进池里，必须通过官方客户端授权登录。
- 多账号轮换、自动签到可能导致触发服务方风控（限流、封号等），风险自负；请遵守服务条款和当地法律法规。详见 README 的「安全与免责声明」。
