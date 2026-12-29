## ADDED Requirements

### Requirement: 统一的错误响应结构
全部由 Python 服务返回的错误响应 SHALL 使用 HTTP 状态码表示错误类别，响应体为 `application/json`，结构固定为：

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "请求参数不合法",
    "details": [],
    "request_id": "b4d0b1c2-8f3e-4a7c-9d1a-2c3e4f5a6b7c"
  }
}
```

其中 `code` 为大写加下划线的错误码，`message` 为可直接展示给调用方的说明，`details` 为可选的补充信息（无则为空数组或省略），`request_id` 与响应头 `X-Request-ID` 一致。

#### Scenario: 请求参数校验失败
- **WHEN** 调用方发送不满足请求模型参数的请求
- **THEN** 响应状态码为 422，响应体符合上述结构，`code` 为 `VALIDATION_ERROR`，`details` 中包含每个不合法字段的位置与原因

#### Scenario: 请求不存在的路径
- **WHEN** 调用方请求未定义的路径
- **THEN** 响应状态码为 404，响应体符合上述结构，`code` 为 `NOT_FOUND`

### Requirement: 统一错误码
阶段 0 SHALL 提供以下内置错误码映射：参数校验失败 → `VALIDATION_ERROR`（422）；资源或路径不存在 → `NOT_FOUND`（404）；HTTP 方法不支持 → `METHOD_NOT_ALLOWED`（405）；其他显式抛出的 HTTP 错误 → `HTTP_ERROR`；未捕获异常 → `INTERNAL_ERROR`（500）。新增错误码 SHALL 通过 Python 基础库中的枚举集中定义，业务代码不得在响应中临时拼装错误码字符串。

#### Scenario: 未捕获异常返回通用错误
- **WHEN** 处理请求过程中发生未捕获异常
- **THEN** 响应状态码为 500，`code` 为 `INTERNAL_ERROR`，`message` 为通用说明且不包含异常堆栈、内部路径或环境变量

### Requirement: 成功响应不包裹
成功响应 SHALL 直接返回业务数据，不添加统一的包裹层；错误包裹结构只用于错误响应。

#### Scenario: 成功响应为裸数据
- **WHEN** 调用返回成功的接口
- **THEN** 响应体顶层不包含 `error` 字段，也不包含 `data`、`success` 等包裹字段

### Requirement: 请求 ID 随错误返回
每个错误响应 SHALL 携带产生该错误的请求 ID，便于调用方反馈问题时定位日志。

#### Scenario: 错误体与响应头中的请求 ID 一致
- **WHEN** 请求头携带合法的 `X-Request-ID: req-123`，且请求触发任意错误
- **THEN** 响应头 `X-Request-ID` 与响应体 `error.request_id` 均为 `req-123`

### Requirement: 三个 Python 服务行为一致
`api`、`worker`、`tools` 三个 Python 服务 SHALL 通过同一份基础库实现错误处理，对同类错误返回完全一致的结构与错误码。

#### Scenario: 三个服务对 404 的响应结构一致
- **WHEN** 分别向运行中的 `api`（8000 端口）、`worker`（8001 端口）、`tools`（8002 端口）请求 `/does-not-exist`
- **THEN** 三个响应的状态码均为 404，响应体的字段集合与 `code` 取值完全相同

### Requirement: TypeScript 侧的契约镜像
TypeScript 基础库 SHALL 导出与上述结构一致的 `ApiError` 类型及解析函数，用于把非 2xx 响应解析为带 `code`、`message`、`requestId` 的错误对象。

#### Scenario: 解析错误响应
- **WHEN** 使用解析函数处理一个符合统一结构的 422 响应体
- **THEN** 得到的错误对象的 `code` 为 `VALIDATION_ERROR`，`message` 与 `requestId` 与响应体一致
