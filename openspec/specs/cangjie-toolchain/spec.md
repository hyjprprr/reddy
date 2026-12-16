# cangjie-toolchain Specification

## Purpose

定义仓颉工具链与混编构建体系的行为契约：含仓颉模块的工程可由现有 hvigor 流水线一键构建，工具链缺失时给出可操作的指引，CI 环境可复现构建，HAP 打包内容可控。

## Requirements

### Requirement: 混编一键构建

含仓颉模块的工程 SHALL 可通过现有 hvigor 构建（DevEco IDE 与命令行两种方式）产出完整 HAP，无需在构建过程中手工执行仓颉侧的额外命令。

#### Scenario: 命令行构建
- **WHEN** 在工程根目录执行既有构建命令
- **THEN** ArkTS 与仓颉部分被统一编译，产出可安装的 HAP

### Requirement: 工具链版本对齐

工程 SHALL 声明所需的仓颉 SDK 与编译器版本。本机工具链版本不满足要求时，构建 SHALL 在早期给出明确的版本错误提示，而非产生难以定位的编译失败。

#### Scenario: 编译器版本不匹配
- **WHEN** 本机仓颉编译器版本低于工程声明版本
- **THEN** 构建报错并提示所需版本与本机版本

### Requirement: 按需包缺失指引

工程依赖的按需二进制包（如 stdx）缺失时，构建 SHALL 报出明确的缺失包名称与获取指引。

#### Scenario: stdx 未安装
- **WHEN** 工程引用 stdx 而本机未安装该按需包
- **THEN** 构建失败信息中包含缺失包名与安装指引

### Requirement: CI 可复现构建

CI 环境 SHALL 能以脚本化方式安装两套工具链（ArkTS/hvigor 与仓颉 SDK）并复现与本地一致的构建产物；仓颉侧 git 依赖在 CI 中 SHALL 有可用的获取通道。

#### Scenario: CI 全新环境构建
- **WHEN** CI 在无缓存的新环境执行安装与构建脚本
- **THEN** 构建成功产出与本地一致的 HAP

### Requirement: 打包内容可控

HAP 打包 SHALL 可通过配置控制仓颉部分的 CPU 架构范围与运行时库收集行为，避免打包冗余架构的产物。

#### Scenario: 限定单架构打包
- **WHEN** 配置仅打包 arm64-v8a
- **THEN** HAP 中不包含其他架构的仓颉产物
