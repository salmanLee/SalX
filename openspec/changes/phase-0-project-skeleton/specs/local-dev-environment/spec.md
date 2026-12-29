## ADDED Requirements

### Requirement: 开发环境的服务组成
本地开发环境 SHALL 由 Docker Compose 定义（`infra/compose/docker-compose.dev.yml`），并包含以下服务：`postgres`（PostgreSQL）、`redis`（Redis）、`temporal`（Temporal Server）、`temporal-ui`（Temporal Web UI）、`minio`（对象存储）、`otel-collector`（OpenTelemetry Collector）、`prometheus`、`grafana`、`loki`、`tempo`。镜像版本 SHALL 固定为明确的版本号，不使用 `latest`。

#### Scenario: 服务清单完整
- **WHEN** 在仓库根目录执行 `docker compose -f infra/compose/docker-compose.dev.yml config --services`
- **THEN** 输出恰好包含上述十个服务名

### Requirement: 应用服务不在 Compose 内运行
`api`、`worker`、`tools`、`web` 四个应用服务 SHALL NOT 作为 Compose 服务启动；开发时它们在宿主机上运行并访问 Compose 中的依赖服务。Compose 只负责依赖服务与观测组件。

#### Scenario: 应用服务不在服务清单中
- **WHEN** 执行 `docker compose -f infra/compose/docker-compose.dev.yml config --services`
- **THEN** 输出不包含 `api`、`worker`、`tools`、`web`

### Requirement: 一条命令启动并等待全部健康
执行 `make infra-up` SHALL 启动全部服务，并等待每个服务自身的 healthcheck 通过后才返回；任一服务在超时时间内未通过健康检查时，命令 SHALL 以非 0 退出码失败。

#### Scenario: 启动后全部服务健康
- **WHEN** Docker 运行中且执行 `make infra-up`
- **THEN** 命令退出码为 0，且 `docker compose -f infra/compose/docker-compose.dev.yml ps` 显示全部服务状态为 `healthy`

#### Scenario: 镜像拉取或启动失败时命令失败
- **WHEN** 某个服务的镜像无法拉取或容器启动即退出
- **THEN** `make infra-up` 以非 0 退出码结束，并输出失败的服务名

### Requirement: 数据持久化与重置
有状态服务（`postgres`、`temporal`、`minio`、`grafana`、`loki`、`tempo`）的数据 SHALL 保存在具名卷中。`make infra-down` SHALL 停止并移除容器但保留数据卷；`make infra-reset` SHALL 在停止的同时移除数据卷以恢复到全新状态。

#### Scenario: 停止后重启数据保留
- **WHEN** 依次执行 `make infra-up`、`make infra-down`、`make infra-up`
- **THEN** 第二次启动后第一次写入 PostgreSQL 的测试数据仍然存在

#### Scenario: 重置后数据清空
- **WHEN** 执行 `make infra-reset` 后再次执行 `make infra-up`
- **THEN** PostgreSQL 中不存在此前写入的测试数据

### Requirement: 固定的本地访问端口
Compose 服务 SHALL 将端口映射到宿主机的固定端口，便于应用配置与开发者直接访问：PostgreSQL `5432`、Redis `6379`、Temporal `7233`、Temporal UI `8080`、MinIO API `9000`、MinIO Console `9001`、OpenTelemetry Collector `4317`（gRPC）与 `4318`（HTTP）、Prometheus `9090`、Grafana `3100`、Loki `3200`、Tempo `3300`。应用服务使用的宿主机端口为：web `3000`、api `8000`、worker `8001`、tools `8002`，以上端口互不冲突。

#### Scenario: 端口全部可访问
- **WHEN** `make infra-up` 成功后在宿主机访问 `http://localhost:9000/minio/health/live`、`http://localhost:9090/-/ready`、`http://localhost:3100/api/health`
- **THEN** 三个请求均返回 HTTP 200

### Requirement: 环境变量来自可提交的模板
Compose 与本地应用使用的环境变量 SHALL 定义在仓库根目录的 `.env` 文件中，该文件 MUST 被版本库忽略；仓库 SHALL 提供 `.env.example` 作为模板，包含全部必需变量及本地开发用的非密钥默认值。`.env` 缺失时 `make infra-up` SHALL 以明确的提示失败，而不是使用隐式默认值继续启动。

#### Scenario: 缺少 .env 时给出提示
- **WHEN** 根目录不存在 `.env` 时执行 `make infra-up`
- **THEN** 命令以非 0 退出码结束，并提示执行 `cp .env.example .env`

### Requirement: 观测组件预配置可用
`grafana` SHALL 预配置 Prometheus、Loki、Tempo 三个数据源并开箱可用；`otel-collector` SHALL 接收 OTLP（gRPC + HTTP）并分别输出到 Prometheus（暴露指标抓取端点）、Loki（日志）与 Tempo（链路）。Grafana 的管理员初始密码在开发环境 SHALL 取自 `.env` 中的变量。

#### Scenario: Grafana 数据源就绪
- **WHEN** `make infra-up` 成功后以 `.env` 中的管理员凭据请求 `http://localhost:3100/api/datasources`
- **THEN** 响应包含名称为 Prometheus、Loki、Tempo 的三个数据源
