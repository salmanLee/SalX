# Design: 阶段 0 — 项目骨架与开发环境

## Context

工程当前只有 `docs/`（任务排期、技术选型清单、架构流程图）与 `.trae/`（技能），没有可运行的代码。后续 12 个阶段都要在同一套骨架上增量开发，阶段 0 的目标是把"每个阶段都要用、越晚补越贵"的横切部分一次搭好：

- 目录与服务边界（API 控制面、Agent Worker、工具服务、Web 控制台、基础库、基础设施配置）；
- 统一的代码质量工具链与单一命令入口；
- 可一键启动的本地依赖环境（PostgreSQL、Redis、Temporal、对象存储、观测组件）；
- CI（检查、单测、迁移检查、镜像构建）；
- 配置管理（分层、密钥注入、校验、三环境分层）；
- 统一错误格式、请求 ID、结构化日志、健康检查端点。

约束（来自选型清单与架构图）：

| 关注点 | 选型 |
|---|---|
| Web 控制台 | Next.js、TypeScript、React、TanStack Query、Tailwind |
| API 控制面 | Python、FastAPI、Pydantic、SQLAlchemy、Alembic |
| 持久化执行 | Temporal |
| 数据库 / 缓存 / 对象存储 | PostgreSQL / Redis / S3 兼容存储（本地 MinIO） |
| 追踪与观测 | OpenTelemetry + Phoenix；Prometheus、Grafana、Loki、Tempo |
| 部署与交付 | Docker Compose 本地开发；GitHub Actions |

架构图中的调用方向（`Next.js 控制台 → FastAPI 控制面 → PostgreSQL / Temporal → Orchestrator Worker → 工具服务 / 模型网关 / Sandbox`）决定了目录划分：每个节点对应一个独立服务，节点间只通过接口通信。

## Goals / Non-Goals

**Goals:**

- 建立 monorepo 目录结构，每个服务与基础库都是独立包、有独立依赖声明。
- Python 与 TypeScript 各自只有一套格式 / lint / 类型检查 / 依赖管理配置，通过 `make` 目标统一使用。
- 一条命令启动全部本地依赖服务并等待健康；数据可保留、可重置。
- CI 覆盖代码检查、单元测试、数据库迁移检查、四个镜像的构建。
- 配置按环境分层加载、密钥只经环境变量或文件注入、启动即校验。
- 三个 Python 服务共用同一份基础库，获得一致的错误格式、请求 ID、日志格式与健康检查端点。
- 新开发者按 README 能从零启动完整本地环境。

**Non-Goals（明确不做，属阶段 1 及以后）：**

- 用户登录、OIDC、组织 / 项目 / 成员 / 角色模型（阶段 1）。
- 模型网关、token 与预算（阶段 2）。
- Agent 定义、agent loop（阶段 3）；工具注册表与 MCP（阶段 4）。
- Temporal workflow / activity 的定义与 Worker 执行逻辑（阶段 5）。
- 应用侧 OpenTelemetry 埋点、Phoenix（阶段 7）；本阶段只部署观测组件本身。
- 数据表与业务迁移脚本：本阶段只搭 Alembic 框架，`versions/` 为空。
- 镜像推送、部署、Kubernetes / Helm（阶段 12）。
- 代码自动生成 OpenAPI 的 TypeScript 客户端：本阶段 API 类型先手工维护，阶段 11 做 SDK 时再评估。

## Decisions

### D1. 目录布局：`apps/` + `libs/` + `infra/`

```text
.
├── apps/
│   ├── api/                  # API 控制面（FastAPI），含 Alembic 迁移目录
│   ├── worker/               # Agent Worker
│   ├── tools/                # 工具服务
│   └── web/                  # Web 控制台（Next.js）
├── libs/
│   ├── python/
│   │   └── platform-core/    # 配置、日志、错误、请求 ID、健康检查
│   └── ts/
│       ├── tsconfig/          # 共享 tsconfig（@platform/tsconfig）
│       ├── eslint-config/    # 共享 ESLint flat config（@platform/eslint-config）
│       └── api-types/         # API 类型与错误解析（@platform/api-types）
├── infra/
│   ├── compose/               # docker-compose.dev.yml
│   ├── docker/                # api / worker / tools / web 的 Dockerfile
│   └── observability/         # otel-collector、prometheus、grafana、loki、tempo 配置
├── config/environments/       # dev.yaml / test.yaml / prod.yaml（非密钥）
├── .github/workflows/ci.yml
├── Makefile
├── pyproject.toml             # uv workspace 根 + ruff / mypy / pytest 配置
├── pnpm-workspace.yaml
└── package.json               # 仅用于声明 packageManager 与根脚本
```

后续阶段功能的预留落位（只约定位置，本阶段不创建占位代码）：

| 后续内容 | 落位 |
|---|---|
| 用户、组织、项目、API key 接口 | `apps/api/platform_api/` 下按领域分包 |
| 数据库模型与迁移 | 模型放 `apps/api`；迁移放 `apps/api/migrations`（阶段 1 首次建表时确定是否迁到 `libs/python`） |
| Agent loop、模型调用、Temporal workflow / activity | `apps/worker/platform_worker/` |
| 内部工具、MCP Server / Client | `apps/tools/platform_tools/` |
| 模型网关 | 阶段 2 时决定是 `apps/` 下新服务还是 `libs/python` 基础库（纯接口调用则进基础库） |
| 控制台页面 | `apps/web/src/app/` |
| 新的横切能力（审计、鉴权中间件、追踪埋点） | `libs/python/platform-core` |

- **备选 1：Python 单包多入口（一个 `pyproject.toml`，多个 console script）。** 否决：镜像无法按服务裁剪依赖，服务间容易形成隐式耦合。
- **备选 2：每个服务一个仓库。** 否决：横切约定的修改需要跨仓协调，阶段 0 正是要消除这种成本。
- GitHub Actions 要求工作流文件位于 `.github/workflows/`，因此 CI 文件不放进 `infra/`。

### D2. Python 工具链：3.12 + uv workspace + Ruff + mypy + pytest

- **依赖管理：uv workspace。** 根 `pyproject.toml` 声明 `[tool.uv.workspace] members = ["apps/*", "libs/python/*"]`，全仓只有根目录一份 `uv.lock`。服务间通过 workspace 依赖互相引用（`platform-api` 依赖 `platform-core`）。
- **格式与 lint：Ruff。** 同时承担 `ruff format` 与 `ruff check`，一套配置避免 formatter 与 linter 规则冲突。规则集在默认规则上开启 `I`（import 排序）、`B`（bugbear）、`UP`（pyupgrade）。
- **类型检查：mypy，`strict = true`。** 对第三方库缺失的类型桩按需加 `<pkg>-stubs` 或逐包 `ignore_missing_imports`。
- **测试：pytest + pytest-cov**，异步测试通过 `pytest-asyncio` 的 auto 模式。
- **备选：Poetry / pip-tools / PDM + Black + isort + Flake8 + pyright。** 否决：多个工具意味着多份配置；uv 单工具覆盖解析、锁定、虚拟环境与安装，且锁定速度快，适合 CI。

包命名（分发名 / 导入名）：`platform-core` / `platform_core`、`platform-api` / `platform_api`、`platform-worker` / `platform_worker`、`platform-tools` / `platform_tools`。

### D3. TypeScript 工具链：Node 22 LTS + pnpm workspace + Prettier + ESLint + tsc + Vitest

- **依赖管理：pnpm workspace。** `pnpm-workspace.yaml` 包含 `apps/web` 与 `libs/ts/*`，全仓一份 `pnpm-lock.yaml`。根 `package.json` 只声明 `packageManager` 与聚合脚本（`pnpm -r lint` 等），不引入业务依赖。
- **共享配置放进 `libs/ts` 的 workspace 包**（`@platform/tsconfig`、`@platform/eslint-config`），各包通过 `extends` 引用，规则只有一份。
- **不用 Turborepo / Nx。** 当前只有 4 个 TS 包，`pnpm -r` 足够；待包数量或构建时间成为问题时再引入。
- **备选：Biome（格式 + lint 一体）。** 否决：与 Next.js / React 插件生态的兼容度不如 ESLint 成熟；后续引入会同时改动全部配置。
- **备选：npm / yarn / bun。** 否决：pnpm 的严格 node_modules 结构能阻止包之间的越权引用，与"服务间不交叉引用"的约束一致。

### D4. 横切能力集中在 `platform-core`，服务只负责组装

三个 Python 服务的应用入口统一由基础库的工厂函数创建，避免各服务各写一套中间件：

```python
# platform_core/service.py
def create_app(*, settings: Settings, service_name: str, readiness_checks: dict[str, ReadinessCheck]) -> FastAPI
```

`create_app` 完成以下装配，服务入口只需声明自己的就绪检查项：

| 能力 | 实现 |
|---|---|
| 配置 | `platform_core.config`：加载、校验、`check-config` 命令 |
| 日志 | `platform_core.logging`：基于标准库 `logging` 的 JSON / plain 格式化器，通过 `dictConfig` 同时接管应用与 uvicorn 的 logger |
| 请求 ID | `platform_core.request_context`：中间件 + `contextvars`，日志过滤器自动附加 `request_id` |
| 请求日志 | 中间件记录 `method`、`path`、`status_code`、`duration_ms`、`request_id` |
| 错误处理 | `platform_core.errors`：`PlatformError` 异常、`ErrorCode` 枚举、FastAPI 异常处理器 |
| 健康检查 | `platform_core.health`：`/healthz`、`/readyz` 路由与检查项注册 |

`worker` 与 `tools` 的 `main` 在阶段 0 只启动健康检查 HTTP 服务并等待 `SIGTERM` 后优雅退出，不包含业务循环。

- **备选：每个服务自己实现中间件，或使用现成的 `asgi-correlation-id` / `structlog`。** 否决前者：三份实现必然漂移。对后者：标准库 `logging` 加一个 JSON 格式化器即可满足需求，少一个依赖与一套概念；日志字段结构由本仓统一掌握。

### D5. 配置分层：代码默认值 → 环境文件 → 环境变量 → secret 文件

```yaml
# config/environments/prod.yaml（非密钥）
log:
  level: info
  format: json
http:
  port: 8000
```

| 层 | 来源 | 说明 |
|---|---|---|
| 1 | 代码默认值 | 只允许非敏感的安全默认值 |
| 2 | `config/environments/<env>.yaml` | 由 `PLATFORM_ENV` 选择，提交到版本库 |
| 3 | 环境变量 `PLATFORM_*` | 嵌套用 `__`，如 `PLATFORM_LOG__LEVEL` |
| 4 | `<变量名>_FILE` | 只用于密钥字段，读取文件内容并去除首尾空白 |

- 实现基于 `pydantic-settings`，密钥字段使用 `SecretStr`。
- 校验失败时一次性收集全部字段错误再抛出，错误信息给出字段路径。
- `check-config` 是 `platform-core` 提供的命令行入口（`uv run platform-core check-config`），输出掩码后的 JSON。
- `.env` 只在 `dev` 环境由应用加载，用于本地开发便利；`test` / `prod` 不读取任何 env 文件。
- `log.format=plain` 仅 `dev` 生效，由 `model_validator` 强制。
- **备选 1：全部配置走环境变量。** 否决：非密钥配置会散落在部署平台，难以在版本库中追溯。
- **备选 2：引入 Dynaconf / OmegaConf。** 否决：分层规则简单明确，`pydantic-settings` 已足够，无需再引入一层抽象。

### D6. 错误格式、请求 ID、日志与健康检查

- **错误响应：** `{"error": {"code", "message", "details?", "request_id"}}`，成功响应不包裹。状态码表达类别，`code` 表达具体错误，`request_id` 用于关联日志。未捕获异常返回通用 `message`，细节只进日志。
- **请求 ID：** 入站 `X-Request-ID` 合法（8–128 字符，字母 / 数字 / 下划线 / 连字符）则沿用，否则生成 UUID v4；回写响应头并注入日志上下文。限制字符集是为了避免日志注入。
- **日志：** 一行一个 JSON，固定字段 `ts`、`level`、`logger`、`service`、`env`、`message`，请求上下文中追加 `request_id`。请求体、响应体、`Authorization`、Cookie 不记录。
- **健康检查：** `/healthz` 只看进程，不触碰依赖；`/readyz` 逐项检查依赖，任一项失败返回 503。两项分开是为了后续部署时把存活与就绪用于不同用途。失败响应不使用错误包裹结构，也不打 ERROR 日志，避免依赖抖动时产生告警噪音。

### D7. Compose 开发环境：只跑依赖，应用在宿主机运行

| 服务 | 镜像 | 宿主机端口 | 数据卷 |
|---|---|---|---|
| `postgres` | `postgres:16`（alpine） | 5432 | `postgres-data` |
| `redis` | `redis:7`（alpine） | 6379 | — |
| `temporal` | `temporalio/auto-setup`（固定版本） | 7233 | `temporal-data` |
| `temporal-ui` | `temporalio/ui`（与 temporal 版本匹配） | 8080 | — |
| `minio` | `minio/minio`（固定版本） | 9000 / 9001 | `minio-data` |
| `otel-collector` | `otel/opentelemetry-collector-contrib`（固定版本） | 4317 / 4318 | — |
| `prometheus` | `prom/prometheus`（固定版本） | 9090 | `prometheus-data` |
| `grafana` | `grafana/grafana`（固定版本） | 3100 | `grafana-data` |
| `loki` | `grafana/loki`（固定版本） | 3200 | `loki-data` |
| `tempo` | `grafana/tempo`（固定版本） | 3300 | `tempo-data` |

- 镜像一律写明确的版本号，不使用 `latest`，避免"昨天还能起、今天起不来"。
- 每个服务定义 healthcheck，`up --wait` 等全部健康后才返回。
- 所有服务在同一个用户自定义网络上；只有需要从宿主机访问的服务映射端口。
- Grafana 通过预置 provisioning 文件配置三个数据源，首次启动即为可用状态。
- 应用服务不进 Compose：开发时代码修改无需重建镜像，调试器与热重载直接可用。
- **备选：应用也作为 Compose 服务运行。** 否决：Python 热重载与 Node 文件监听在 bind mount 下的表现因平台而异，排障成本高；镜像的正确性已由 CI 的镜像构建作业保证。
- Temporal 在开发环境使用内置存储（SQLite），不额外引入 Elasticsearch；持久化与备份在阶段 12 处理。

### D8. CI：GitHub Actions，五个独立作业

| 作业 | 内容 |
|---|---|
| `python-check` | `uv sync --frozen` → `ruff format --check` → `ruff check` → `mypy` → `pytest` |
| `web-check` | `pnpm install --frozen-lockfile` → `lint` → `format:check` → `typecheck` → `test` |
| `config-check` | 对 dev / test / prod 执行 `platform-core check-config` |
| `migration-check` | 启动 PostgreSQL 服务容器 → `alembic upgrade head` → `alembic heads`（恰一个）→ `alembic check` → `alembic downgrade base` |
| `image-build` | 构建四个镜像 + `docker compose config -q` |

- 作业之间无 `needs` 依赖，并行执行，任一失败即流水线失败。
- `concurrency` 分组取消同分支的旧流水线。
- 阶段 0 不做按路径过滤：五个作业总时长可接受，全量执行能避免过滤规则写错导致漏检。
- **备选：GitLab CI / Jenkins。** 选型清单指定 GitHub Actions；其他平台的适配在需要时以同一套 `make` 目标改写。

### D9. Alembic 放在 `apps/api`，阶段 0 只搭框架

`apps/api/migrations/` 包含 `env.py`、`script.py.mako` 与空的 `versions/`。迁移检查作业在空 `versions/` 下的断言是"`alembic heads` 无输出、upgrade / downgrade 均成功"，阶段 1 写入首个迁移后自动变为"恰有一个头"。迁移运行环境 `env.py` 的 `url` 取自 `platform_core` 的配置，保证 CI 与服务使用同一份配置来源。

### D10. `Makefile` 作为统一入口

| 目标 | 作用 |
|---|---|
| `make setup` | `uv sync --frozen --all-packages`、`pnpm install --frozen-lockfile`、`.env` 不存在时从模板复制 |
| `make infra-up` / `infra-down` / `infra-reset` / `infra-logs` / `compose-config` | Compose 启停、重置、查看日志；`compose-config` 把参数传给 `docker compose`，统一带上 `--project-directory . --env-file .env` |
| `make dev` / `dev-api` / `dev-worker` / `dev-tools` / `dev-web` | 在宿主机同时启动四个应用服务，或单独启动其中一个；`Ctrl-C` 一并退出 |
| `make lint` / `format` / `typecheck` / `test` / `check` | 同时覆盖 Python 与 TypeScript |
| `make migrate-up` / `migrate-down` | Alembic 迁移 |

- **备选：`just` / `task`。** 否决：需要额外安装；`make` 在 macOS 与 Linux 上默认可用。

## Risks / Trade-offs

- **[Compose 服务数量多，对内存与首次拉取时间不友好]** → 镜像选用 alpine / 精简版本；README 列出最低资源建议（8 GB 内存）并说明首次启动耗时；观测组件的配置集中在 `infra/observability`，便于整体替换。
- **[观测组件已部署但应用阶段 0 不产生遥测数据]** → 这是刻意的取舍：提前把组件跑起来可以在阶段 7 之前验证版本兼容与配置正确性；README 中注明阶段 0 的面板无数据属正常现象。
- **[Temporal、MinIO、Collector 等镜像版本随时间变化]** → 全部固定版本号；升级作为一个独立的小 change 处理并通过 CI 验证。
- **[三份实现漂移（错误格式、日志、健康检查）]** → 全部收敛到 `platform-core`，spec 中以"三个服务响应一致"的场景做回归。
- **[配置分层规则被绕过（直接读 `os.environ`）]** → lint 规则禁止在 `platform_core.config` 之外直接访问 `os.environ` / `os.getenv`。
- **[mypy strict 在早期拖慢开发]** → 对确实无法满足 strict 的第三方交互点使用精确到行的 `type: ignore`，并在 PR 中说明，不整体关闭 strict。
- **[CI 与本地环境不一致]** → CI 的每一步都调用与 `make` 目标相同的命令，Dockerfile 与 CI 使用相同的 Python / Node 版本文件。
- **[手工维护 TypeScript API 类型会与后端漂移]** → 阶段 0 的契约只有健康检查与错误结构两种，用单元测试锁定字段集合；阶段 11 做类型化客户端时改为从 OpenAPI 生成。

## Migration Plan

全新工程，无存量数据与流量需要迁移：

1. 合入后，开发者执行 `make setup && make infra-up && make dev` 完成本地环境初始化。
2. 回滚方式为直接回退该 change 的提交；Compose 数据卷若不再需要，执行 `make infra-reset`。
3. 阶段 0 不涉及任何生产环境的部署动作。

## Open Questions

以下为实施时需要确认的事项，不阻塞 change 的评审；确认结果写入对应实现，不改变 spec：

1. **镜像版本号：** 上表中标注"固定版本"的镜像（Temporal、Temporal UI、MinIO、Collector、Prometheus、Grafana、Loki、Tempo）在实施时核对可拉取的最新稳定版本并写死，其中 Temporal UI 必须与 Temporal Server 版本匹配。
2. **包命名：** `platform-*` 为暂定名。若平台有正式英文名，在实施前统一替换，避免后续重命名波及镜像名与数据库 schema。
3. **CI 平台：** 按选型清单假定为 GitHub Actions。若代码实际托管在其他平台，作业定义需要改写，但执行命令与 `make` 目标保持不变。
4. **应用宿主机端口：** 8000 / 8001 / 8002 / 3000 为默认值，均可通过配置覆盖；若与开发者本机已有服务冲突，只改 `.env`。
