## ADDED Requirements

### Requirement: 触发条件
CI SHALL 在向主分支提交以及更新 Pull Request 时触发完整流水线。

#### Scenario: Pull Request 触发
- **WHEN** 向主分支开启或更新一个 Pull Request
- **THEN** CI 流水线被触发并执行本能力定义的全部作业

### Requirement: Python 检查作业
CI SHALL 包含 Python 检查作业，依次执行 Ruff 格式检查、Ruff lint、mypy 类型检查与 pytest 单元测试；依赖安装 MUST 使用 `uv sync --frozen`。任一步骤失败时该作业失败。

#### Scenario: Python 检查作业失败阻断流水线
- **WHEN** Pull Request 中存在 lint 违规、类型错误或失败的单元测试
- **THEN** Python 检查作业失败，流水线整体结果为失败

### Requirement: TypeScript 检查作业
CI SHALL 包含 TypeScript 检查作业，依次执行 ESLint、Prettier 检查、`tsc --noEmit` 类型检查与 Vitest 单元测试；依赖安装 MUST 使用 `pnpm install --frozen-lockfile`。任一步骤失败时该作业失败。

#### Scenario: TypeScript 检查作业失败阻断流水线
- **WHEN** Pull Request 中存在前端 lint 违规、类型错误或失败的单元测试
- **THEN** TypeScript 检查作业失败，流水线整体结果为失败

### Requirement: 数据库迁移检查作业
CI SHALL 包含数据库迁移检查作业：启动临时 PostgreSQL 服务后，对 `apps/api` 的 Alembic 迁移依次执行 `alembic upgrade head`、检查迁移头唯一（`alembic heads` 输出不超过一个版本）、`alembic check`（确认没有未生成迁移的模型变更）、`alembic downgrade base`。任一步骤失败时该作业失败。

#### Scenario: 迁移可正向与反向执行
- **WHEN** 数据库迁移检查作业执行
- **THEN** `alembic upgrade head` 与 `alembic downgrade base` 均退出码为 0，且 `alembic heads` 输出不超过一个版本（阶段 0 尚无迁移脚本时为无输出）

#### Scenario: 迁移脚本有误时作业失败
- **WHEN** 某个迁移脚本存在语法错误或依赖冲突
- **THEN** 数据库迁移检查作业失败

### Requirement: 配置检查作业
CI SHALL 包含配置检查作业，对 `dev`、`test`、`prod` 三个环境分别执行 `platform-core check-config`，全部通过时作业成功；其中 `test` 与 `prod` 环境的密钥由 CI 环境变量提供占位值。

#### Scenario: 三环境配置全部通过校验
- **WHEN** 配置检查作业执行
- **THEN** 三个环境的 `platform-core check-config` 退出码均为 0

### Requirement: 镜像构建作业
CI SHALL 包含镜像构建作业，分别构建 `api`、`worker`、`tools`、`web` 四个镜像（Dockerfile 位于 `infra/docker/`），并执行 `docker compose config -q` 校验 Compose 文件语法。阶段 0 的 CI SHALL NOT 推送镜像或执行部署。

#### Scenario: 四个镜像均可构建
- **WHEN** 镜像构建作业执行
- **THEN** 四个 `docker build` 均成功，作业退出码为 0，且流水线中没有镜像推送步骤

### Requirement: 作业相互独立且结论明确
各作业 SHALL 独立并行执行，互不依赖前序作业的产物；任一作业失败 SHALL 使流水线整体结果为失败。同一分支有新提交时，正在运行的旧流水线 SHALL 被取消。

#### Scenario: 单个作业失败使流水线失败
- **WHEN** 五个作业中任意一个失败
- **THEN** 流水线整体状态为失败
