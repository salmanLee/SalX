## ADDED Requirements

### Requirement: 通过环境变量选择运行环境
系统 SHALL 通过环境变量 `PLATFORM_ENV` 选择运行环境，取值限定为 `dev`、`test`、`prod`。未设置或取值不在此集合内时，应用 SHALL 在启动时失败并给出明确错误，不得回退到默认环境。

#### Scenario: 合法环境值
- **WHEN** `PLATFORM_ENV` 取值为 `dev`、`test`、`prod` 之一
- **THEN** 应用按对应环境的配置正常加载并启动

#### Scenario: 环境值缺失或非法
- **WHEN** `PLATFORM_ENV` 未设置，或取值为 `staging`
- **THEN** 应用启动失败，错误信息指出 `PLATFORM_ENV` 的合法取值

### Requirement: 配置分层加载与覆盖顺序
配置 SHALL 按以下顺序加载，后者覆盖前者：
1. 代码内默认值（只允许非敏感的安全默认值）；
2. `config/environments/<env>.yaml` 中对应环境的非密钥配置；
3. 以 `PLATFORM_` 为前缀的环境变量（嵌套字段以 `__` 分隔，例如 `PLATFORM_DATABASE__HOST`）；
4. 密钥字段只允许来自环境变量，或读取由 `<变量名>_FILE` 指向的文件内容（用于容器 secret 注入）。

#### Scenario: 环境配置文件覆盖代码默认值
- **WHEN** `PLATFORM_ENV=prod` 且 `config/environments/prod.yaml` 将 `log.format` 设为 `json`，未设置对应环境变量
- **THEN** 生效的 `log.format` 为 `json`

#### Scenario: 环境变量覆盖环境配置文件
- **WHEN** `PLATFORM_ENV=prod` 且设置 `PLATFORM_LOG__LEVEL=debug`，而 `config/environments/prod.yaml` 中 `log.level` 为 `info`
- **THEN** 生效的 `log.level` 为 `debug`

#### Scenario: 密钥可经文件注入
- **WHEN** 设置 `PLATFORM_DATABASE__PASSWORD_FILE=/run/secrets/db_password`，且该文件内容为数据库密码
- **THEN** 应用读取到的数据库密码为文件内容（去除首尾空白）

### Requirement: 密钥不得进入配置文件或版本库
标记为密钥的配置字段 SHALL 只能通过环境变量或 `_FILE` 文件提供；`config/environments/*.yaml` 与代码默认值中 SHALL NOT 出现任何密钥值。在 `test` 与 `prod` 环境，必需密钥缺失时应用 SHALL 启动失败。

#### Scenario: 配置文件中没有密钥
- **WHEN** 检查 `config/environments/` 下的全部文件
- **THEN** 不包含任何密钥字段的取值

#### Scenario: 生产环境缺少密钥时启动失败
- **WHEN** `PLATFORM_ENV=prod` 且未提供数据库密码
- **THEN** 应用启动失败，错误信息指出缺失的密钥字段路径

### Requirement: 启动时校验配置
应用 SHALL 在启动时对完整配置做类型与约束校验（例如端口为 1–65535 的整数、日志级别属于允许集合）；任一字段不合法时 SHALL 启动失败，错误信息 SHALL 列出全部不合法字段的路径与原因，而不是只报告第一个。

#### Scenario: 多个字段同时不合法
- **WHEN** `PLATFORM_HTTP__PORT=70000` 且 `PLATFORM_LOG__LEVEL=verbose`
- **THEN** 应用启动失败，错误信息同时包含 `http.port` 与 `log.level` 两个字段路径

### Requirement: 配置自检命令
仓库 SHALL 提供命令 `uv run platform-core check-config`，用于在部署前检查配置：加载当前 `PLATFORM_ENV` 的配置并输出全部配置项，其中密钥字段 SHALL 被掩码（只显示已设置 / 未设置，不显示内容）；配置合法时退出码为 0，不合法时退出码为 1 并输出字段路径。

#### Scenario: 配置合法时输出掩码后的配置
- **WHEN** 在配置完整的环境执行 `uv run platform-core check-config`
- **THEN** 命令退出码为 0，输出为包含全部配置项的 JSON，密钥字段显示为 `***`

#### Scenario: 配置不合法时以非 0 退出
- **WHEN** 在缺少必需配置的环境执行 `uv run platform-core check-config`
- **THEN** 命令退出码为 1，并输出缺失或不合法字段的路径

### Requirement: 开发、测试、生产三套环境配置分层
仓库 SHALL 在 `config/environments/` 下提供 `dev.yaml`、`test.yaml`、`prod.yaml` 三份非密钥配置，并满足：

| 配置项 | dev | test | prod |
|---|---|---|---|
| `log.format` | `plain`（便于本地阅读） | `json` | `json` |
| `log.level` | `debug` | `info` | `info` |
| 依赖服务地址 | `localhost` | 由环境变量提供 | 由环境变量提供 |
| 必需密钥 | 允许使用仅限本地开发的占位值 | 必须显式提供 | 必须显式提供 |

`log.format=plain` SHALL 仅在 `dev` 环境生效；在 `test` 与 `prod` 环境即使显式设置也 SHALL 强制为 `json`。

#### Scenario: 三份配置文件存在且取值符合分层
- **WHEN** 检查 `config/environments/` 下的三个文件
- **THEN** 三份文件存在，且 `log.format` 与 `log.level` 取值与上表一致

#### Scenario: 测试与生产环境强制结构化日志
- **WHEN** `PLATFORM_ENV=test` 且设置 `PLATFORM_LOG__FORMAT=plain`
- **THEN** 生效的 `log.format` 为 `json`
