# cangjie-toolchain Specification

## Purpose

定义仓颉工具链与混编构建体系的行为契约：含仓颉模块的工程可由现有 hvigor 流水线一键构建，工具链缺失时给出可操作的指引，CI 环境可复现构建，HAP 打包内容可控。

## Requirements

### Requirement: 混编一键构建

含仓颉模块的工程 SHALL 通过根工程的既有一键构建入口（DevEco IDE 与命令行两种方式）产出完整 HAP，无需先进入 `cjapp` 或 `hostkit` 子工程，也无需在构建过程中手工执行仓颉侧的额外命令。

#### Scenario: 命令行构建

- **WHEN** 在工程根目录执行既有构建命令
- **THEN** 仓颉 UI、宿主层、资源与引擎依赖被统一编译，产出可安装的单一 HAP

#### Scenario: 子工程入口已移除

- **WHEN** 查找构建入口
- **THEN** 只存在根工程的构建入口，不再存在 `cjapp` 独立构建脚本作为发布路径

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

### Requirement: 按 ABI 独立构建产物

构建 SHALL 支持以 CPU 架构为维度分别产出单架构 HAP：每个产物只包含该架构的仓颉与原生库，MUST NOT 在同一个产物内混入其他架构。

#### Scenario: arm64 单架构产物
- **WHEN** 以 arm64-v8a 为唯一目标架构执行构建
- **THEN** 产出的 HAP 内不存在 x86_64 的仓颉与原生库，且该 HAP 可安装到 arm64 设备并正常运行

#### Scenario: x86_64 单架构产物
- **WHEN** 以 x86_64 为唯一目标架构执行构建
- **THEN** 产出的 HAP 内不存在 arm64-v8a 的仓颉与原生库，产物可用于架构校验与开发用途

### Requirement: 产物可区分且互不覆盖

两个架构的构建 SHALL 输出到可区分的路径或文件名，连续构建两次 MUST NOT 互相覆盖，使用户可同时保留两份产物。

#### Scenario: 连续构建
- **WHEN** 先构建 arm64 再构建 x86_64
- **THEN** 两份产物同时存在，文件名或目录能明确区分架构，不出现后者覆盖前者

### Requirement: 构建入口可指定架构

构建入口 SHALL 允许显式指定目标架构；未指定时 MUST 给出明确默认（发布用 arm64-v8a）而不是静默产出双架构包。

#### Scenario: 指定架构构建
- **WHEN** 用户在构建命令中指定目标架构为 x86_64
- **THEN** 只构建 x86_64 产物，不额外汇编 arm64 产物

#### Scenario: 未指定架构
- **WHEN** 用户未指定目标架构执行构建
- **THEN** 构建使用发布默认架构并输出提示，产物为单架构而非双架构

### Requirement: 分发口径明确

发布分发 SHALL 使用 arm64-v8a 产物；x86_64 产物 MUST 标注为开发用途，不作为对外发布件。

#### Scenario: 发布件选择
- **WHEN** 准备对外发布版本
- **THEN** 使用 arm64-v8a 产物，分发说明中不含 x86_64 产物
