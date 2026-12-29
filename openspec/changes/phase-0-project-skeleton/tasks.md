说明：
- 任务按依赖顺序排列，每个任务都附带验证命令；验证命令退出码为 0 才算完成。
- 标注「需确认」的任务会写入依赖锁文件或从外部拉取镜像，执行前须取得确认。
- 范围限定在阶段 0：不得添加阶段 1 及以后的功能代码、占位包或 `TODO` 桩。

## 1. 工作区与工具链基线

- [ ] 1.1 按 design D1 创建目录骨架：`apps/{api,worker,tools,web}`、`libs/python/platform-core`、`libs/ts/{tsconfig,eslint-config,api-types}`、`infra/{compose,docker,observability}`、`config/environments`、`.github/workflows`。验证：`for d in apps/api apps/worker apps/tools apps/web libs/python/platform-core libs/ts/tsconfig libs/ts/eslint-config libs/ts/api-types infra/compose infra/docker infra/observability config/environments .github/workflows; do test -d "$d" || exit 1; done && echo OK`
- [ ] 1.2 新增根 `pyproject.toml`：声明 uv workspace（成员为 `apps/api`、`apps/worker`、`apps/tools`、`libs/python/platform-core`），配置 `[tool.ruff]`（规则集 `I`、`B`、`UP`，覆盖 `apps` 与 `libs/python`）、`[tool.mypy]`（`strict = true`）、`[tool.pytest.ini_options]`（`pytest-asyncio` auto 模式、`--strict-markers`）；新增根 `.python-version`（`3.12`）。验证：`grep -q '\[tool.ruff' pyproject.toml && grep -q 'strict = true' pyproject.toml && grep -q '\[tool.pytest.ini_options\]' pyproject.toml && grep -q '^3.12$' .python-version && echo OK`
- [ ] 1.3 新增四个 Python 包的 `pyproject.toml`：`platform-core`（基础库）、`platform-api`、`platform-worker`、`platform-tools`（三个服务均通过 workspace 引用 `platform-core`），各自声明构建后端与入口包目录；随后执行 `uv lock` 生成根 `uv.lock`（需确认：写入锁文件）。验证：`test -f uv.lock && uv sync --frozen --all-packages && echo OK`
- [ ] 1.4 新增根 `package.json`（仅含 `packageManager: pnpm@<固定版本>` 与聚合脚本 `lint` / `format` / `format:check` / `typecheck` / `test`，均通过 `pnpm -r` 执行）、根 `pnpm-workspace.yaml`（`apps/web`、`libs/ts/*`）、根 `.nvmrc`（`22`）、根 `.gitignore`（忽略 `.venv`、`node_modules`、`.env`、`.env.local`、`__pycache__`、`.pytest_cache`、`.mypy_cache`、`.ruff_cache`、`.next`、`coverage`）。验证：`test "$(cat .nvmrc)" = 22 && grep -q packageManager package.json && grep -qE '^\.env$' .gitignore && grep -q 'node_modules' .gitignore && echo OK`
- [ ] 1.5 新增 `libs/ts/tsconfig` 包（`@platform/tsconfig`，导出 `strict` 基础配置与 Next.js 用的配置）、`libs/ts/eslint-config` 包（`@platform/eslint-config`，flat config，集成 `typescript-eslint`、`eslint-config-next`、`eslint-config-prettier`）、根 `.prettierrc` 与 `.prettierignore`。验证：`ls libs/ts/tsconfig/package.json libs/ts/eslint-config/package.json .prettierrc .prettierignore >/dev/null && echo OK`
- [ ] 1.6 在 `libs/ts/*` 的 `package.json` 中加入脚本 `lint`、`format`、`format:check`、`typecheck`、`test` 并引用共享配置；执行 `pnpm install` 生成根 `pnpm-lock.yaml`（需确认：写入锁文件）。验证：`test -f pnpm-lock.yaml && pnpm install --frozen-lockfile && echo OK`
- [ ] 1.7 新增根 `Makefile`，目标为 `setup`、`infra-up`、`infra-down`、`infra-reset`、`infra-logs`、`compose-config`、`dev`、`dev-api`、`dev-worker`、`dev-tools`、`dev-web`、`lint`、`format`、`typecheck`、`test`、`check`、`migrate-up`、`migrate-down`，每个目标的执行内容与 design D10 一致，命令一律通过 `uv run` / `pnpm` 在仓库根目录执行，Compose 命令统一带 `--env-file .env` 与 `--project-directory .`。验证：`make -n setup dev dev-api check migrate-up infra-up >/dev/null && echo OK`

## 2. Python 基础库 platform-core

- [ ] 2.1 实现 `platform_core.config`：基于 `pydantic-settings` 定义 `Settings`（`env`、`log`、`http`、`database`、`redis`、`object_storage`、`temporal`），按 design D5 实现分层加载（代码默认值 → `config/environments/<env>.yaml` → `PLATFORM_*` 环境变量，`__` 表示嵌套 → 密钥字段的 `_FILE` 文件读取）；`PLATFORM_ENV` 缺失或不在 `dev` / `test` / `prod` 内时报错。验证：`uv run pytest libs/python/platform-core -k "config and layering" -q`
- [ ] 2.2 实现配置校验：启动时一次性收集全部字段错误并给出字段路径与原因；约束包括端口范围 1–65535、日志级别枚举等。验证：`PLATFORM_ENV=dev PLATFORM_HTTP__PORT=70000 PLATFORM_LOG__LEVEL=verbose uv run platform-core check-config > /tmp/check-config.out 2>&1; test $? -eq 1 && grep -q 'http.port' /tmp/check-config.out && grep -q 'log.level' /tmp/check-config.out && echo OK`
- [ ] 2.3 新增 `config/environments/dev.yaml`、`test.yaml`、`prod.yaml`，取值符合 `configuration-management` 能力的三环境分层表；在模型上强制 `test` / `prod` 的 `log.format` 为 `json`；`.env` 仅在 `dev` 环境加载。验证：`uv run pytest libs/python/platform-core -k "environments or force_json" -q`
- [ ] 2.4 实现 `platform_core.errors`：`ErrorCode` 枚举（`VALIDATION_ERROR`、`NOT_FOUND`、`METHOD_NOT_ALLOWED`、`HTTP_ERROR`、`INTERNAL_ERROR`）与 `PlatformError` 异常；实现 FastAPI 异常处理器，把 `RequestValidationError`、`StarletteHTTPException`、未捕获 `Exception` 转为 `error-response-format` 能力定义的统一结构（未捕获异常返回通用 `message`，细节只写日志）。验证：`uv run pytest libs/python/platform-core -k errors -q`
- [ ] 2.5 实现 `platform_core.request_context`：中间件按 `request-context-logging` 能力的规则读取或生成请求 ID，写入 `contextvars` 与响应头 `X-Request-ID`；日志过滤器为日志记录附加 `request_id`；输出一条含 `method`、`path`、`status_code`、`duration_ms`、`request_id` 的请求日志，不记录 `Authorization`、Cookie、请求体与响应体。验证：`uv run pytest libs/python/platform-core -k "request_context or request_log" -q`
- [ ] 2.6 实现 `platform_core.logging`：基于标准库 `logging` 的 JSON 与 plain 格式化器及 `setup_logging(settings)`（`dictConfig`，同时接管应用与 uvicorn 的 logger，输出到标准输出，级别由 `log.level` 控制）。验证：`uv run pytest libs/python/platform-core -k logging -q`
- [ ] 2.7 实现 `platform_core.health`：`/healthz` 与 `/readyz` 路由、检查项注册与独立超时（默认 2 秒），响应结构符合 `health-checks` 能力；内置检查项 `postgres`（`SELECT 1`）、`redis`（PING）、`object_storage`（列出存储桶）、`temporal`（Temporal 健康检查），相关客户端依赖以 extras（`postgres`、`redis`、`s3`、`temporal`）声明。验证：`uv run pytest libs/python/platform-core -k health -q`
- [ ] 2.8 实现 `platform_core.service.create_app(settings, service_name, readiness_checks)` 工厂，依次装配日志、请求上下文、错误处理器与健康检查路由。验证：`uv run pytest libs/python/platform-core -k create_app -q`
- [ ] 2.9 实现 `platform-core` 命令行入口 `check-config`：输出掩码后的 JSON 配置（密钥显示为 `***`），合法时退出码 0，不合法时退出码 1 并输出字段路径。验证：`PLATFORM_ENV=dev uv run platform-core check-config | python3 -c "import sys,json; json.load(sys.stdin)" && echo OK`
- [ ] 2.10 在根 `[tool.ruff]` 中配置 banned-api 规则，禁止在 `platform_core.config` 之外直接访问 `os.environ` 与 `os.getenv`。验证：`uv run ruff check apps libs`
- [ ] 2.11 为基础库补齐单元测试：分层覆盖顺序、`_FILE` 读取、`test` / `prod` 强制 JSON、请求 ID 合法性、错误结构与错误码映射、日志字段与密钥不出现、`check-config` 退出码、就绪检查单项失败与超时。验证：`uv run pytest libs/python/platform-core -q`

## 3. Python 服务骨架

- [ ] 3.1 实现 `apps/api`：`platform_api/main.py` 使用 `create_app` 组装应用，就绪检查项为 `postgres`、`redis`、`object_storage`；提供 uvicorn 启动入口，监听 `http.port`（默认 8000），开启 `--proxy-headers`，开发模式支持热重载。验证：`(make dev-api > /tmp/dev-api.log 2>&1 &); sleep 4; curl -sf localhost:8000/healthz; rc=$?; lsof -ti tcp:8000 | xargs kill 2>/dev/null; exit $rc`
- [ ] 3.2 实现 `apps/worker`：使用 `create_app` 组装健康检查 HTTP 服务，就绪检查项为 `postgres`、`redis`、`temporal`，监听默认 8001 端口；`main` 启动健康检查服务后阻塞等待 `SIGTERM` / `SIGINT` 并优雅退出，不包含业务循环。验证：`(make dev-worker > /tmp/dev-worker.log 2>&1 &); sleep 4; curl -sf localhost:8001/healthz; rc=$?; lsof -ti tcp:8001 | xargs kill 2>/dev/null; exit $rc`
- [ ] 3.3 实现 `apps/tools`：使用 `create_app` 组装健康检查 HTTP 服务，就绪检查项为空，监听默认 8002 端口；`main` 行为与 3.2 一致。验证：`(make dev-tools > /tmp/dev-tools.log 2>&1 &); sleep 4; curl -sf localhost:8002/healthz; rc=$?; lsof -ti tcp:8002 | xargs kill 2>/dev/null; exit $rc`
- [ ] 3.4 为三个服务增加单元测试：`/healthz` 恒为 200、`/readyz` 在依赖失败时为 503 且 `checks` 结构正确、`/does-not-exist` 返回统一 404 结构、参数校验失败返回 422、错误体与响应头的请求 ID 一致、成功响应不含包裹字段。验证：`uv run pytest apps -q`
- [ ] 3.5 在 `apps/api` 中搭建 Alembic 框架：`alembic.ini`、`migrations/env.py`（数据库地址取自 `platform_core` 配置）、`migrations/script.py.mako` 与空的 `migrations/versions/`。验证：`cd apps/api && uv run alembic heads | wc -l | grep -q '^0$' && echo OK`
- [ ] 3.6 让 Python 代码通过全部检查，对确需豁免的位置使用精确到行的 `type: ignore` 并写明原因。验证：`uv run ruff format --check . && uv run ruff check . && uv run mypy apps libs && uv run pytest -q`

## 4. TypeScript 基础库

- [ ] 4.1 实现 `libs/ts/api-types`（`@platform/api-types`）：导出 `HealthResponse`、`ApiErrorBody` 类型，以及把非 2xx 响应解析为 `{ code, message, details, requestId }` 的函数，字段与 `error-response-format` 能力一致。验证：`pnpm --filter @platform/api-types test`
- [ ] 4.2 为 `libs/ts/*` 配置 `tsc --noEmit`、ESLint、Prettier 与 Vitest（至少各有一个真实执行的测试，其中 tsconfig 与 eslint-config 包以「能被引用且产出预期配置」为测试内容）。验证：`pnpm -r typecheck && pnpm -r lint && pnpm -r format:check && pnpm -r test`

## 5. Web 控制台骨架

- [ ] 5.1 初始化 `apps/web`：Next.js（App Router、TypeScript、Tailwind、`src` 目录、`output: 'standalone'`），接入 `@platform/tsconfig` 与 `@platform/eslint-config`，依赖 TanStack Query 与 zod。验证：`pnpm --filter web exec next build --help >/dev/null; test -f apps/web/src/app/layout.tsx && echo OK`
- [ ] 5.2 新增 `apps/web` 的环境变量校验：`.env.example`（`NEXT_PUBLIC_API_BASE_URL=http://localhost:8000`）与服务端启动时的 zod 校验，缺失或格式不合法时启动失败并给出字段名。验证：`pnpm --filter web test -- env`
- [ ] 5.3 在 `apps/api` 增加开发环境 CORS 配置（`http.cors.origins`，`dev` 默认含 `http://localhost:3000`，`test` / `prod` 无默认值需显式配置），中间件在 `create_app` 中按配置启用。验证：`uv run pytest apps/api -k cors -q`
- [ ] 5.4 实现 Web 首页：用 TanStack Query 调用 `api` 的 `GET /healthz`，展示服务状态与版本号；请求失败时展示不可用提示与请求 ID（取自响应头或错误体），不出现空白页或未处理错误。验证：`pnpm --filter web test && pnpm --filter web exec tsc --noEmit`
- [ ] 5.5 手动联调：`make dev` 启动后访问 `http://localhost:3000`，页面显示 `api` 状态正常；停止 `api` 后刷新页面，显示不可用提示。验证：记录两次结果的截图或文字说明，附在任务完成记录中
- [ ] 5.6 让 TypeScript 代码通过全部检查。验证：`pnpm -r typecheck && pnpm -r lint && pnpm -r format:check && pnpm --filter web build`

## 6. 统一命令入口

- [ ] 6.1 `make setup` 完成 `uv sync --frozen --all-packages`、`pnpm install --frozen-lockfile`，并在 `.env` 不存在时提示执行 `cp .env.example .env`；`make infra-up` 在 `.env` 缺失时以非 0 退出并输出同一提示。验证：`mv .env .env.bak 2>/dev/null; make infra-up; test $? -ne 0; mv .env.bak .env 2>/dev/null; echo OK`
- [ ] 6.2 验证 `make check` 串联 Python 与 TypeScript 的 format 检查、lint、类型检查与单元测试，并在仓库根目录一次执行通过。验证：`make check`
- [ ] 6.3 验证 `make dev` 同时启动四个应用服务，`Ctrl-C` 后四个进程全部退出（`Ctrl-C` 后 `lsof -nP -iTCP:3000 -iTCP:8000 -iTCP:8001 -iTCP:8002 -sTCP:LISTEN` 无输出）。验证：执行 `make dev` 后按 `Ctrl-C`，确认无残留进程

## 7. Docker Compose 开发环境

- [ ] 7.1 新增根 `.env.example`：包含 Compose 服务变量（数据库、MinIO、Grafana 管理员凭据等）与应用开发变量（`PLATFORM_ENV=dev`、各依赖服务地址与密钥的本地占位值）；`.env` 保持被版本库忽略。验证：`cp .env.example .env.tmp && docker compose --project-directory . --env-file .env.tmp -f infra/compose/docker-compose.dev.yml config -q; rc=$?; rm -f .env.tmp; test $rc -eq 0 && echo OK`
- [ ] 7.2 在 `infra/compose/docker-compose.dev.yml` 中定义 `postgres`、`redis`、`minio`：镜像固定版本、healthcheck、具名数据卷（`postgres-data`、`minio-data`）、端口 5432 / 6379 / 9000 / 9001，全部服务接入同一用户自定义网络。验证：`make compose-config --services | grep -Eq '^(postgres|redis|minio)$' && echo OK`
- [ ] 7.3 在同一文件中定义 `temporal`（`temporalio/auto-setup`，开发环境使用内置存储）与 `temporal-ui`（版本与 temporal 匹配），healthcheck 齐全，端口 7233 / 8080，`temporal` 使用具名卷 `temporal-data`。验证：`make compose-config --services | grep -Eq '^(temporal|temporal-ui)$' && echo OK`
- [ ] 7.4 在同一文件中定义观测组件 `otel-collector`、`prometheus`、`grafana`、`loki`、`tempo`：镜像固定版本、healthcheck、端口 4317 / 4318 / 9090 / 3100 / 3200 / 3300，各自使用具名卷。验证：`make compose-config --services | grep -Eq '^(otel-collector|prometheus|grafana|loki|tempo)$' && echo OK`
- [ ] 7.5 新增 `infra/observability` 配置：otel-collector（接收 OTLP gRPC + HTTP，分别输出指标到 Prometheus 抓取端点、日志到 Loki、链路到 Tempo）、prometheus（抓取自身与 collector）、grafana provisioning（Prometheus / Loki / Tempo 三个数据源，管理员密码取自环境变量）、loki、tempo。验证：`make compose-config -q && echo OK`
- [ ] 7.6 实现 `make infra-up`（`up -d --wait`）、`make infra-down`（`down`，保留数据卷）、`make infra-reset`（`down -v`）、`make infra-logs`（`logs -f`）与 `make compose-config`（`config`，供验证命令使用）；需确认：首次执行会拉取镜像。验证：`make infra-up && make compose-config --services >/dev/null && docker compose --project-directory . --env-file .env -f infra/compose/docker-compose.dev.yml ps --format json | python3 -c "import sys,json; rows=[json.loads(l) for l in sys.stdin if l.strip()]; assert rows and all(r['Health']=='healthy' for r in rows); print('OK')"`
- [ ] 7.7 验证固定端口可访问：`curl -sf localhost:9000/minio/health/live && curl -sf localhost:9090/-/ready && curl -sf localhost:3100/api/health && curl -sf localhost:7233/health`
- [ ] 7.8 验证 Grafana 数据源：以 `.env` 中的管理员凭据请求 `http://localhost:3100/api/datasources`，返回包含名称为 Prometheus、Loki、Tempo 的数据源。验证：`set -a; . ./.env; set +a; curl -sf -u "$GRAFANA_ADMIN_USER:$GRAFANA_ADMIN_PASSWORD" localhost:3100/api/datasources | python3 -c "import sys,json; names={d['name'] for d in json.load(sys.stdin)}; assert {'Prometheus','Loki','Tempo'} <= names; print('OK')"`
- [ ] 7.9 验证数据持久化与重置：在 PostgreSQL 写入测试数据，依次执行 `make infra-down`、`make infra-up` 后数据仍在；执行 `make infra-reset` 后再次 `make infra-up`，数据不存在。验证：按上述步骤执行并记录两次查询结果
- [ ] 7.10 验证就绪检查与真实依赖联动：`make infra-up` 后三个服务的 `/readyz` 均为 200；执行 `make compose-config stop redis` 后，`api` 与 `worker` 的 `/readyz` 返回 503 且 `checks.redis.status` 为 `fail`，其余检查项为 `ok`。验证：`make compose-config stop redis && curl -s -o /dev/null -w '%{http_code}' localhost:8000/readyz | grep -q 503 && curl -s -o /dev/null -w '%{http_code}' localhost:8001/readyz | grep -q 503 && make compose-config start redis && echo OK`

## 8. 镜像构建

- [ ] 8.1 新增 `infra/docker/python.Dockerfile`（api / worker / tools 共用，通过构建参数选择包名）：多阶段构建、基于 `.python-version` 对应的 `python:<版本>-slim`、使用 uv 以 `--frozen --no-dev` 安装指定包、以非 root 用户运行、监听 `http.port`、`STOPSIGNAL SIGTERM`。验证：`docker build -f infra/docker/python.Dockerfile --build-arg PACKAGE=platform-api --build-arg PORT=8000 -t platform-api:dev .`
- [ ] 8.2 新增 `infra/docker/web.Dockerfile`：多阶段构建、基于 `.nvmrc` 对应的 `node:<版本>-alpine`、使用 pnpm 以 `--frozen-lockfile` 安装、利用 `standalone` 输出运行、以非 root 用户运行。验证：`docker build -f infra/docker/web.Dockerfile -t platform-web:dev .`
- [ ] 8.3 构建全部四个镜像并验证镜像可运行：`api` 镜像以 `PLATFORM_ENV=dev` 及本地依赖地址启动后 `/healthz` 返回 200；`web` 镜像启动后首页可访问。验证：`docker run -d --rm --name api-smoke -p 18000:8000 platform-api:dev && sleep 3 && curl -sf localhost:18000/healthz && docker stop api-smoke`
- [ ] 8.4 新增 `.dockerignore`，排除 `.venv`、`node_modules`、`.git`、`.next`、`.env`、各缓存目录与 `docs/`。验证：`grep -qE '^\.venv/?$' .dockerignore && grep -qE '^node_modules$' .dockerignore && grep -qE '^\.env$' .dockerignore && grep -qE '^docs/?$' .dockerignore && echo OK`

## 9. CI

- [ ] 9.1 新增 `.github/workflows/ci.yml` 骨架：在向主分支提交与更新 Pull Request 时触发；设置 `concurrency` 取消同分支旧流水线；五个作业并行且互不依赖。验证：`python3 -c "import yaml,sys; d=yaml.safe_load(open('.github/workflows/ci.yml')); assert set(d['jobs'])=={'python-check','web-check','config-check','migration-check','image-build'}; assert 'concurrency' in d; print('OK')"`
- [ ] 9.2 实现 `python-check` 作业：`uv sync --frozen --all-packages` 后依次执行 `ruff format --check`、`ruff check`、`mypy apps libs`、`pytest`，Python 版本取自 `.python-version`。验证：`uv run --with pyyaml python -c "import yaml; d=yaml.safe_load(open('.github/workflows/ci.yml')); j=d['jobs']['python-check']['steps']; s=' '.join(x.get('run','') for x in j); assert all(k in s for k in ['ruff format --check','ruff check','mypy','pytest']); print('OK')"`
- [ ] 9.3 实现 `web-check` 作业：`pnpm install --frozen-lockfile` 后依次执行 `lint`、`format:check`、`typecheck`、`test`，Node 版本取自 `.nvmrc`。验证：`uv run --with pyyaml python -c "import yaml; j=yaml.safe_load(open('.github/workflows/ci.yml'))['jobs']['web-check']['steps']; s=' '.join(x.get('run','') for x in j); assert all(k in s for k in ['lint','format:check','typecheck','test']); print('OK')"`
- [ ] 9.4 实现 `config-check` 作业：对 `dev`、`test`、`prod` 分别执行 `platform-core check-config`，`test` / `prod` 的密钥由作业环境变量提供占位值。验证：`uv run --with pyyaml python -c "import yaml; s=str(yaml.safe_load(open('.github/workflows/ci.yml'))['jobs']['config-check']); assert all(e in s for e in ['dev','test','prod']) and 'check-config' in s; print('OK')"`
- [ ] 9.5 实现 `migration-check` 作业：启动 PostgreSQL 服务容器，依次执行 `alembic upgrade head`、`alembic heads`（输出不超过一行）、`alembic check`、`alembic downgrade base`，任一步失败则作业失败。验证：`uv run --with pyyaml python -c "import yaml; j=yaml.safe_load(open('.github/workflows/ci.yml'))['jobs']['migration-check']; s=str(j); assert all(k in s for k in ['alembic upgrade head','alembic heads','alembic check','alembic downgrade base']); print('OK')"`
- [ ] 9.6 实现 `image-build` 作业：构建 `api`、`worker`、`tools`、`web` 四个镜像并执行 `docker compose -f infra/compose/docker-compose.dev.yml config -q`；不包含镜像推送与部署步骤。验证：`uv run --with pyyaml python -c "import yaml; j=yaml.safe_load(open('.github/workflows/ci.yml'))['jobs']['image-build']; s=str(j); assert 'config -q' in s and 'push' not in s.lower(); print('OK')"`
- [ ] 9.7 开启一个包含本 change 的 Pull Request，确认五个作业全部通过，且流水线中没有推送或部署步骤（需确认：会向远程仓库推送分支）。验证：记录 Pull Request 链接与五个作业的通过截图或状态说明

## 10. 文档与验收

- [ ] 10.1 新增根 `README.md`：项目简介、前置条件（Docker、uv、pnpm、Node 22、最低 8 GB 内存）、从零启动步骤（`make setup` → `make infra-up` → `make dev`）、端口一览表（依赖服务与应用服务）、常用命令、常见问题（端口冲突、`make infra-reset` 重置、阶段 0 观测面板无数据属正常现象）。验证：`grep -q 'make setup' README.md && grep -q 'make infra-up' README.md && grep -q 'make dev' README.md && echo OK`
- [ ] 10.2 按 README 从零验证本地环境：在干净的 checkout 中严格按文档执行，确认 `docker compose -f infra/compose/docker-compose.dev.yml ps` 全部 `healthy`、三个 Python 服务 `/healthz` 与 `/readyz` 均为 200、`http://localhost:3000` 显示 `api` 正常。验证：`for p in 8000 8001 8002; do curl -sf localhost:$p/readyz >/dev/null || exit 1; done && curl -sf localhost:3000 >/dev/null && echo OK`
- [ ] 10.3 验收 CI：确认包含本 change 的 Pull Request 上五个作业全部通过（与 9.7 同一次运行）。验证：在 Pull Request 的检查页确认全部通过，并记录链接
- [ ] 10.4 范围复核：`apps/` 与 `libs/` 下不存在用户 / 组织 / 项目、模型调用、Agent loop、Temporal workflow / activity 的实现代码，也不存在 `TODO` / `FIXME` 注释；`apps/` 下恰好四个子目录。验证：`! grep -rEn 'TODO|FIXME' apps libs && ls apps | sort | tr '\n' ' ' | grep -q '^api tools web worker $' && echo OK`
