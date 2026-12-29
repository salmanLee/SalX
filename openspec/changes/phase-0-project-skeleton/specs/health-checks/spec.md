## ADDED Requirements

### Requirement: 存活检查端点
每个 Python 服务 SHALL 提供 `GET /healthz`，用于判断进程是否存活。该端点 SHALL 不访问任何依赖服务，进程可处理请求时返回 HTTP 200 与 `{"status": "ok", "service": "<服务名>", "version": "<版本>", "checks": {}}`。

#### Scenario: 进程存活时返回 200
- **WHEN** 服务进程正常运行且依赖服务全部不可达时请求 `GET /healthz`
- **THEN** 响应状态码为 200，`status` 为 `ok`

### Requirement: 就绪检查端点
每个 Python 服务 SHALL 提供 `GET /readyz`，逐项检查该服务配置声明的依赖服务。全部通过时返回 HTTP 200 与 `status: "ok"`；任一项失败时返回 HTTP 503 与 `status: "degraded"`。响应中的 `checks` SHALL 以依赖名为键，给出每项的 `status`（`ok` / `fail`）与失败原因。

#### Scenario: 依赖全部可用时返回 200
- **WHEN** 服务依赖的全部服务可用时请求 `GET /readyz`
- **THEN** 响应状态码为 200，`status` 为 `ok`，`checks` 中每一项的 `status` 均为 `ok`

#### Scenario: 任一依赖不可用时返回 503
- **WHEN** 停止 Redis 容器后请求 `api` 服务的 `GET /readyz`
- **THEN** 响应状态码为 503，`status` 为 `degraded`，`checks.redis.status` 为 `fail`，其余检查项的 `status` 仍为 `ok`

### Requirement: 各服务的就绪检查项
各服务的就绪检查项 SHALL 与下表一致；后续阶段只可在各自服务中追加检查项，不得减少：

| 服务 | 就绪检查项 |
|---|---|
| `api` | `postgres`（执行 `SELECT 1`）、`redis`（执行 PING）、`object_storage`（列出存储桶） |
| `worker` | `postgres`、`redis`、`temporal`（Temporal 健康检查） |
| `tools` | 无（`checks` 为空对象） |

每个检查项 SHALL 有独立的超时（默认 2 秒），单项超时按该项失败处理，不阻塞其他检查项。

#### Scenario: tools 服务始终就绪
- **WHEN** 请求 `tools` 服务的 `GET /readyz`
- **THEN** 响应状态码为 200，`checks` 为空对象

#### Scenario: 单个检查项超时不影响其他检查项
- **WHEN** PostgreSQL 响应时间超过 2 秒时请求 `api` 服务的 `GET /readyz`
- **THEN** 响应状态码为 503，`checks.postgres.status` 为 `fail`，`checks.redis.status` 为 `ok`

### Requirement: 健康检查端点不产生错误包裹
健康检查端点的正常响应与就绪失败的响应 SHALL 直接返回健康状态结构，不使用错误响应包裹结构，也不输出 ERROR 级别日志。

#### Scenario: 就绪失败时响应体为健康状态结构
- **WHEN** 依赖不可用导致 `/readyz` 返回 503
- **THEN** 响应体顶层包含 `status`、`service`、`version`、`checks` 四个字段，不包含 `error` 字段，且标准输出中没有 `level` 为 `error` 的日志

### Requirement: Web 控制台展示 API 健康状态
Web 控制台首页 SHALL 通过 `api` 服务的 `GET /healthz` 展示其健康状态，并在请求失败时展示不可用状态与请求 ID，不得展示空白页或未处理的错误。

#### Scenario: API 可用时显示健康
- **WHEN** `api` 服务运行中且打开 Web 控制台首页
- **THEN** 页面显示 `api` 服务状态为正常及返回的版本号

#### Scenario: API 不可用时显示不可用
- **WHEN** `api` 服务未运行且打开 Web 控制台首页
- **THEN** 页面显示服务不可用的提示，而不是报错页面
