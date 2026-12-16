# cangjie-tls-transport Specification

## Purpose

定义仓颉侧 TLS 加密传输的行为契约：为 Redis 连接提供基于 TLS 的加密通道，覆盖证书校验、SNI、客户端证书与协议版本范围，并保证加密通道对上层命令执行透明。

## Requirements

### Requirement: TLS 连接建立

系统 SHALL 支持以 TLS 方式建立到 Redis 服务器的连接。启用 TLS 的会话上，握手在命令收发之前完成，握手失败 SHALL 以携带原因的错误返回，不产生半开连接。

#### Scenario: TLS 握手失败
- **WHEN** 目标端口未启用 TLS 或协议不兼容导致握手失败
- **THEN** 连接建立返回携带原因的错误，底层连接被关闭

#### Scenario: TLS 连接上的命令执行
- **WHEN** 会话经 TLS 通道连接成功后执行命令
- **THEN** 命令经加密通道收发，结果与明文连接一致

### Requirement: 服务器证书校验

系统 SHALL 对服务器证书执行校验（信任链、有效期、主机名匹配）。证书校验失败 SHALL 拒绝连接并返回明确的校验失败原因。

#### Scenario: 自签名证书被拒绝
- **WHEN** 服务器出示不在信任链内的自签名证书
- **THEN** 连接被拒绝，错误信息指明证书校验失败

#### Scenario: 过期证书被拒绝
- **WHEN** 服务器证书已超过有效期
- **THEN** 连接被拒绝，错误信息指明证书过期

### Requirement: SNI 支持

建立 TLS 连接时，当目标地址为域名，系统 SHALL 在握手 ClientHello 中携带 SNI（服务器名称指示）。

#### Scenario: 域名连接携带 SNI
- **WHEN** 以域名形式的目标地址建立 TLS 连接
- **THEN** 握手请求中包含该域名的 SNI 标识

### Requirement: 客户端证书

系统 SHALL 支持配置客户端证书与私钥（mTLS 场景）。服务器要求双向认证时，配置了客户端证书的连接 SHALL 通过认证；未配置时 SHALL 以认证失败错误返回。

#### Scenario: 服务器要求双向认证
- **WHEN** 服务器配置了 requirepass 客户端证书校验且连接已配置有效客户端证书
- **THEN** 握手完成，连接建立成功

### Requirement: 协议版本范围

TLS 连接 SHALL 支持 TLS 1.2 与 TLS 1.3，默认协商不低于 TLS 1.2。

#### Scenario: 协商 TLS 1.3
- **WHEN** 服务器支持 TLS 1.3
- **THEN** 握手协商出 TLS 1.3 并建立连接
