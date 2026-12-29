## ADDED Requirements

### Requirement: 请求 ID 的生成与透传
每个入站 HTTP 请求 SHALL 具有请求 ID：请求头 `X-Request-ID` 的值为 8–128 个字符且仅包含字母、数字、下划线、连字符时沿用该值；请求头缺失或取值不满足上述格式时重新生成（UUID v4 格式）。请求 ID MUST 被限制为上述字符集后，才可用于日志与响应。

#### Scenario: 沿用合法的入站请求 ID
- **WHEN** 请求头携带 `X-Request-ID: req-abc_123`
- **THEN** 响应头 `X-Request-ID` 为 `req-abc_123`

#### Scenario: 入站请求 ID 不合法时重新生成
- **WHEN** 请求头携带 `X-Request-ID: <script>alert(1)</script>` 或长度超过 128 个字符
- **THEN** 响应头 `X-Request-ID` 为服务端新生成的 UUID，而非入站值

#### Scenario: 入站请求未携带请求 ID
- **WHEN** 请求头不含 `X-Request-ID`
- **THEN** 响应头 `X-Request-ID` 为服务端生成的 UUID 格式字符串

### Requirement: 结构化日志格式
应用日志 SHALL 输出到标准输出，每条日志为一行 JSON，至少包含字段：`ts`（ISO 8601 UTC 时间）、`level`、`logger`、`service`（服务名）、`env`（运行环境）、`message`；处于请求上下文中时额外包含 `request_id`。日志中 SHALL NOT 出现密钥类配置的取值。

#### Scenario: 日志每行均为可解析的 JSON
- **WHEN** 以 `PLATFORM_ENV=test` 启动 `api` 服务并发起一次请求，收集其标准输出
- **THEN** 每一行都能被解析为 JSON 对象，且均包含 `ts`、`level`、`logger`、`service`、`env`、`message` 字段

### Requirement: 请求处理日志
每个请求处理完成后 SHALL 输出一条请求日志，包含 `request_id`、`method`、`path`、`status_code`、`duration_ms`。请求日志及任何应用日志 SHALL NOT 记录请求头中的 `Authorization`、Cookie，以及请求体与响应体内容。

#### Scenario: 请求日志字段完整
- **WHEN** 调用方请求 `/healthz`
- **THEN** 标准输出中出现一条请求日志，包含上述五个字段，且 `request_id` 与响应头 `X-Request-ID` 一致

#### Scenario: 敏感请求内容不进入日志
- **WHEN** 调用方携带 `Authorization` 请求头与含敏感字段的请求体发起请求
- **THEN** 标准输出中的任何一行均不包含该请求头的取值或请求体内容

### Requirement: 第三方库日志统一格式
HTTP 服务器（uvicorn）及被应用使用的第三方库产生的日志 SHALL 走与应用相同的格式化器输出到标准输出，不产生游离于统一格式之外的文本行。

#### Scenario: 启动与访问日志同样是 JSON
- **WHEN** 以 `PLATFORM_ENV=test` 启动 `api` 服务并发起一次请求
- **THEN** 标准输出中不包含 uvicorn 默认的 `INFO:     Started server process` 之类的非 JSON 文本行

### Requirement: 开发环境可使用可读格式
`log.format=plain` 时 SHALL 输出便于本地阅读的单行文本（仍包含与 JSON 格式相同的字段）；该格式 SHALL 仅在 `dev` 环境允许，`test` 与 `prod` 环境 MUST 为 `json`。

#### Scenario: 开发环境默认可读格式
- **WHEN** 以 `PLATFORM_ENV=dev` 且未设置 `PLATFORM_LOG__FORMAT` 启动服务
- **THEN** 日志为单行文本并包含时间、级别、服务名与 `message`

### Requirement: 日志级别可控
日志级别 SHALL 由 `log.level` 配置控制，低于该级别的日志不被输出；级别取值限定为 `debug`、`info`、`warning`、`error`。

#### Scenario: 低于配置级别的日志不输出
- **WHEN** `PLATFORM_LOG__LEVEL=warning` 启动服务
- **THEN** 标准输出中不出现 `level` 为 `debug` 或 `info` 的日志行
