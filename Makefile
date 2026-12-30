SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

COMPOSE := docker compose --project-name salx --project-directory . --env-file .env -f infra/compose/docker-compose.dev.yml

.DEFAULT_GOAL := help
.PHONY: help setup infra-up infra-down infra-reset infra-logs compose-config \
         dev dev-api dev-worker dev-tools dev-web \
         lint format typecheck test check migrate-up migrate-down

help: ## 显示可用目标
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-16s %s\n", $$1, $$2}'

require-env: ## 检查 .env 是否存在
	@test -f .env || { echo "缺少 .env：请先执行  cp .env.example .env"; exit 1; }

setup: ## 安装全部依赖
	uv sync --frozen --all-packages
	pnpm install --frozen-lockfile
	@test -f .env || echo "提示：请执行  cp .env.example .env"

infra-up: require-env ## 启动依赖服务并等待全部健康
	$(COMPOSE) up -d --wait

infra-down: require-env ## 停止依赖服务（保留数据卷）
	$(COMPOSE) down

infra-reset: require-env ## 停止依赖服务并清空数据卷
	$(COMPOSE) down -v

infra-logs: require-env ## 查看依赖服务日志
	$(COMPOSE) logs -f

compose-config: require-env ## 透传 docker compose 子命令，如 make compose-config ps
	$(COMPOSE) $(filter-out $@, $(MAKECMDGOALS))

dev: ## 同时启动四个应用服务
	uv run --package salx-api uvicorn salx_api.main:create_app --factory --host 0.0.0.0 --port 8000 --reload &
	uv run --package salx-worker salx-worker &
	uv run --package salx-tools salx-tools &
	pnpm --filter web dev &
	@trap 'kill 0' INT TERM; wait

dev-api: ## 只启动 api
	uv run --package salx-api uvicorn salx_api.main:create_app --factory --host 0.0.0.0 --port 8000 --reload

dev-worker: ## 只启动 worker
	uv run --package salx-worker salx-worker

dev-tools: ## 只启动 tools
	uv run --package salx-tools salx-tools

dev-web: ## 只启动 web
	pnpm --filter web dev

lint: ## Python + TypeScript lint
	uv run ruff check .
	pnpm -r lint

format: ## Python + TypeScript 格式化
	uv run ruff format .
	pnpm -r format

typecheck: ## Python + TypeScript 类型检查
	uv run mypy apps libs
	pnpm -r typecheck

test: ## Python + TypeScript 单元测试
	uv run pytest
	pnpm -r test

check: format-check lint typecheck test ## 依次执行格式检查、lint、类型检查、单元测试

format-check: ## 只检查格式，不修改文件
	uv run ruff format --check .
	pnpm -r format:check

.PHONY: format-check

migrate-up: ## 执行数据库迁移到最新
	cd apps/api && uv run --project ../.. alembic upgrade head

migrate-down: ## 回滚全部数据库迁移
	cd apps/api && uv run --project ../.. alembic downgrade base
