# Proposal: 阶段 0 — 项目骨架与开发环境

## Why

AI Agent 平台目前只有前期资料，没有可运行的工程。阶段 1 起的每个阶段（身份与项目、模型网关、Agent 内核、Worker 调度等）都依赖同一套骨架：多服务 monorepo、统一的代码质量工具链、可一键启动的本地依赖环境、CI，以及配置 / 错误 / 日志 / 健康检查这些横切约定。这些内容越晚补，返工面越大，所以作为阶段 0 一次搭好。

范围依据：`docs/研发前期资料/任务排期.md`「阶段 0：项目骨架与开发环境」（7 项任务及验收标准）。技术选型依据：`docs/研发前期资料/继续选型清单.png`、`docs/研发前期资料/架构流程图.png`。

## What Changes

- 建立 monorepo：`apps/`（API 控制面、Agent Worker、工具服务、Web 控制台）、`libs/`（Python / TypeScript 基础库）、`infra/`（Docker Compose、Dockerfile、观测组件配置）。
- 统一 Python 与 TypeScript 的代码格式、lint、类型检查和依赖管理工具链，并提供单一命令入口。
- 新增 Docker Compose 开发环境：PostgreSQL、Redis、Temporal、MinIO（对象存储），以及观测组件（OpenTelemetry Collector、Prometheus、Grafana、Loki、Tempo）。
- 新增 CI 流水线：代码检查、单元测试、数据库迁移检查、各服务镜像构建。
- 新增配置管理：分层配置加载、环境变量覆盖、密钥注入（仅环境变量 / 文件）、启动时配置校验。
- 新增统一约定（由 Python 基础库提供，三个 Python 服务共用）：JSON 错误响应格式、请求 ID 透传与回写、结构化日志格式、`/healthz` 与 `/readyz` 健康检查端点。
- 新增开发 / 测试 / 生产三套环境的配置分层。
- 新增开发者文档：前置条件、一键启动步骤、常用命令。

**本 change 不包含：** 任何阶段 1 及以后的功能（用户登录、组织 / 项目模型、模型网关、Agent loop、Temporal workflow 定义、OpenTelemetry 应用埋点等）。相关目录只预留位置，不写占位实现。

## Capabilities

### New Capabilities

- `monorepo-structure`: 顶层目录布局，各服务 / 基础库 / 基础设施配置的落位，以及为后续阶段预留的位置。
- `code-quality-toolchain`: Python 与 TypeScript 的格式化、lint、类型检查、依赖管理和单元测试框架的统一命令。
- `local-dev-environment`: Docker Compose 本地依赖环境的服务组成、健康检查、数据持久化和启停方式。
- `continuous-integration`: CI 的检查项组成（代码检查、单元测试、迁移检查、镜像构建）及失败语义。
- `configuration-management`: 配置分层加载、环境选择、密钥注入、配置校验与三环境分层。
- `error-response-format`: HTTP 错误响应的统一 JSON 结构和错误码。
- `request-context-logging`: 请求 ID 的生成 / 透传规则和结构化日志字段。
- `health-checks`: 存活与就绪健康检查端点的路径、响应结构和状态码语义。

### Modified Capabilities

（无。工程为全新初始化，`openspec/specs/` 下尚无既有能力。）

## Impact

- **新增代码 / 目录：** `apps/`、`libs/`、`infra/`、`config/`、`.github/workflows/`、根目录 `Makefile` / `pyproject.toml` / `pnpm-workspace.yaml` / `README.md`。
- **新增依赖（技术选型来自选型清单）：** Python 3.12 + uv + FastAPI + Pydantic + Alembic + pytest + Ruff + mypy；Node.js 22 + pnpm + Next.js + TypeScript + Tailwind + TanStack Query + ESLint + Prettier + Vitest。
- **新增外部系统（仅本地开发环境）：** Docker Compose 启动的 PostgreSQL、Redis、Temporal、MinIO 与观测组件。
- **需确认的动作：** 生成 `uv.lock` 与 `pnpm-lock.yaml`、拉取 Docker 镜像属于写入依赖锁文件 / 外部系统的动作，实施时需单独确认。
- **对后续阶段的影响：** 阶段 1 起的所有 change 默认在既定目录和工具链内增量开发；本 change 定义的横切约定（错误格式、请求 ID、日志、健康检查、配置）是后续阶段的既定基线。
