## ADDED Requirements

### Requirement: 顶层目录布局
仓库 SHALL 采用 `apps/`（可独立部署的服务）、`libs/`（被多个服务共享的基础库）、`infra/`（本地环境与部署相关配置）三个顶层目录，各部分按下表落位且目录名固定。

| 路径 | 内容 | 阶段 0 交付物 |
|---|---|---|
| `apps/api` | API 控制面（Python / FastAPI） | 可启动的骨架 + 健康检查端点 |
| `apps/worker` | Agent Worker（Python） | 可启动的骨架 + 健康检查端点 |
| `apps/tools` | 工具服务（Python） | 可启动的骨架 + 健康检查端点 |
| `apps/web` | Web 控制台（Next.js / TypeScript） | 可启动的骨架 + 服务健康状态页 |
| `libs/python/platform-core` | Python 基础库：配置、日志、错误、请求 ID、健康检查 | 可被三个 Python 服务导入的包 |
| `libs/ts/*` | TypeScript 基础库：共享 tsconfig、共享 ESLint 配置、API 类型 | 可被 Web 控制台引用的 workspace 包 |
| `infra/compose` | Docker Compose 开发环境文件 | 开发环境定义 |
| `infra/docker` | Dockerfile | api / worker / tools / web 四个镜像的构建文件 |
| `infra/observability` | 观测组件配置 | 开发环境用的观测组件配置 |
| `config/environments` | 各环境非密钥配置 | dev / test / prod 三份配置 |

#### Scenario: 目录齐备
- **WHEN** 在仓库根目录检查上表列出的全部路径
- **THEN** 每个路径均存在，且 `apps/` 下恰好包含 `api`、`worker`、`tools`、`web` 四个子目录

### Requirement: 后续阶段功能按约定落位，阶段 0 不写占位实现
阶段 1 及以后的功能 SHALL 落位到既定的服务 / 基础库目录中增量开发（例如用户与项目相关接口落在 `apps/api`，Temporal workflow 与 activity 落在 `apps/worker`，内部工具落在 `apps/tools`，控制台页面落在 `apps/web`，横切能力落在 `libs/`）。阶段 0 SHALL NOT 为尚未实现的功能创建包、空实现函数或 `TODO` 桩代码。

#### Scenario: 骨架中没有后续阶段的实现或桩
- **WHEN** 检查 `apps/` 与 `libs/` 下的源码
- **THEN** 不存在用户 / 组织 / 项目、模型调用、Agent loop、Temporal workflow / activity 的实现代码，也不存在标注待办的 `TODO` / `FIXME` 注释

### Requirement: 每个服务和基础库都是独立的包
每个 Python 服务与 Python 基础库 SHALL 各自是一个可独立声明依赖的 Python 包（有独立的 `pyproject.toml`），并属于同一个 uv workspace；每个 TypeScript 包 SHALL 有独立的 `package.json`，并属于同一个 pnpm workspace。服务之间 SHALL NOT 直接 import 彼此的内部模块，共享代码只能放在 `libs/`。

#### Scenario: 服务之间无交叉引用
- **WHEN** 在 `apps/api`、`apps/worker`、`apps/tools` 的源码中检索对另外两个服务包名的 import
- **THEN** 检索结果为空；对 `platform_core` 的 import 仅出现在需要横切能力的位置
