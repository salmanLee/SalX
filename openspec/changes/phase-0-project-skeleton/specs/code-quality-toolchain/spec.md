## ADDED Requirements

### Requirement: Python 依赖管理使用单一锁文件
全部 Python 包 SHALL 由根目录的 uv workspace 管理，依赖版本锁定在仓库根目录的 `uv.lock` 中并提交到版本库；安装依赖 SHALL 使用 `uv sync --frozen`，锁文件与 `pyproject.toml` 不一致时安装必须失败而不是自动改写锁文件。

#### Scenario: 冻结安装成功
- **WHEN** 在干净的 checkout 中执行 `uv sync --frozen --all-packages`
- **THEN** 命令退出码为 0，`uv.lock` 内容未发生变化

### Requirement: Python 格式化与 lint 统一使用 Ruff
Python 代码 SHALL 使用 Ruff 同时作为格式化工具和 linter，配置只写在根目录 `pyproject.toml` 的 `[tool.ruff]` 下，并覆盖 `apps/` 与 `libs/python/` 下的全部 Python 代码。检查命令为 `uv run ruff format --check .` 与 `uv run ruff check .`，两者均以退出码 0 表示通过。

#### Scenario: 格式或 lint 违规使检查失败
- **WHEN** 向任一 Python 文件写入未格式化或违反 lint 规则的代码后执行上述两条命令
- **THEN** 至少一条命令退出码非 0，并在输出中指出违规的文件与行号

### Requirement: Python 类型检查统一使用 mypy
Python 代码 SHALL 通过 mypy 做类型检查，配置只写在根目录 `pyproject.toml` 的 `[tool.mypy]` 下，启用 `strict` 模式。检查命令为 `uv run mypy apps libs`，以退出码 0 表示通过。

#### Scenario: 类型错误使检查失败
- **WHEN** 向任一 Python 文件写入类型不匹配的代码后执行 `uv run mypy apps libs`
- **THEN** 命令退出码非 0，并在输出中指出错误位置

### Requirement: TypeScript 依赖管理使用 pnpm 与单一锁文件
全部 TypeScript 包 SHALL 由根目录的 pnpm workspace 管理，依赖版本锁定在 `pnpm-lock.yaml` 中并提交到版本库；安装依赖 SHALL 使用 `pnpm install --frozen-lockfile`，锁文件不一致时安装必须失败。

#### Scenario: 冻结安装成功
- **WHEN** 在干净的 checkout 中执行 `pnpm install --frozen-lockfile`
- **THEN** 命令退出码为 0，`pnpm-lock.yaml` 内容未发生变化

### Requirement: TypeScript 格式化与 lint 统一
TypeScript 代码 SHALL 使用 Prettier 格式化、ESLint（flat config）做 lint；共享的 ESLint 配置 SHALL 放在 `libs/ts` 下的独立 workspace 包中，各包只做引用而不各自复制规则。检查命令为 `pnpm -r lint` 与 `pnpm -r format:check`，以退出码 0 表示通过。

#### Scenario: 格式或 lint 违规使检查失败
- **WHEN** 向任一 TypeScript 文件写入未格式化或违反 lint 规则的代码后执行上述两条命令
- **THEN** 至少一条命令退出码非 0，并在输出中指出违规的文件与行号

### Requirement: TypeScript 类型检查统一
TypeScript 包 SHALL 启用 `strict` 模式，共享的 tsconfig SHALL 放在 `libs/ts` 下的独立 workspace 包中。检查命令为 `pnpm -r typecheck`（`tsc --noEmit`），以退出码 0 表示通过。

#### Scenario: 类型错误使检查失败
- **WHEN** 向任一 TypeScript 文件写入类型不匹配的代码后执行 `pnpm -r typecheck`
- **THEN** 命令退出码非 0，并在输出中指出错误位置

### Requirement: 单元测试框架就位
Python 代码 SHALL 使用 pytest、TypeScript 代码 SHALL 使用 Vitest 作为单元测试框架；阶段 0 结束时两侧均至少有一个真实执行的测试用例。执行命令为 `uv run pytest` 与 `pnpm -r test`，测试失败时命令退出码必须非 0。

#### Scenario: 测试失败被正确反映
- **WHEN** 加入一个必然失败的测试后分别执行 `uv run pytest` 与 `pnpm -r test`
- **THEN** 两条命令的退出码均为非 0

### Requirement: 工具链通过统一命令入口使用
仓库根目录 SHALL 提供 `Makefile` 作为工具链的统一入口，至少包含 `setup`（安装全部依赖）、`lint`、`format`、`typecheck`、`test`、`check`（依次执行 format 检查、lint、typecheck、test）目标，且全部命令可在仓库根目录直接执行。

#### Scenario: 一条命令执行全部检查
- **WHEN** 在仓库根目录执行 `make check`
- **THEN** 依次执行 Python 与 TypeScript 的格式检查、lint、类型检查和单元测试，任一环节失败时 `make check` 退出码非 0

### Requirement: 工具链版本固定
仓库 SHALL 固定运行时与包管理器版本：Python 版本写入根目录 `.python-version`，Node.js 版本写入根目录 `.nvmrc`，pnpm 版本写入根目录 `package.json` 的 `packageManager` 字段。

#### Scenario: 版本文件存在且一致
- **WHEN** 检查根目录的 `.python-version`、`.nvmrc`、`package.json`
- **THEN** 三个版本声明均存在，且 CI 与 Dockerfile 使用相同的版本
