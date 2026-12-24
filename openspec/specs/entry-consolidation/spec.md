# entry-consolidation Specification

## Purpose

定义应用仓库收敛为单一应用模块后的结构与边界契约：哪些源码必须并入 `entry`、哪些模块保留为外部依赖、哪些目录与代码必须清理，以及合并后仍须可构建、可运行、可测试。

## Requirements

### Requirement: 单一应用模块

仓库 SHALL 只保留一个应用模块 `entry`，由它承载仓颉 UI、宿主会话层与 UI 核心；根工程 MUST 只产出一个 HAP，MUST NOT 再存在第二个可独立安装的应用模块。

#### Scenario: 安装产物唯一

- **WHEN** 在根工程执行一次构建
- **THEN** 只产出一个可安装 HAP，安装后表现为同一个应用条目

#### Scenario: 启动能力唯一

- **WHEN** 检查模块清单
- **THEN** 只有 `entry` 声明 Ability 与入口页面，不存在并行应用模块

### Requirement: 外部模块边界

合并后 SHALL 仅保留 `engine` 作为独立的仓颉外部模块；`third_party/**` MUST 保持原样不被修改。UI 核心与宿主层 MUST 位于 `entry` 之内；为在开发机运行纯逻辑单测，允许在 `entry/` 下保留一个仅含纯逻辑与测试的子模块，但该子模块 MUST NOT 作为顶层应用模块、MUST NOT 产出独立 HAP。

#### Scenario: 依赖清单

- **WHEN** 检查 `entry` 的仓颉依赖
- **THEN** 只引用 `engine`、`entry` 内的纯逻辑子模块与 `third_party` 中的依赖，不再引用 `cjapp`、`reddy_ui_core` 或 `reddy_host` 顶层模块

#### Scenario: 纯逻辑子模块仅用于测试

- **WHEN** 检查 `entry` 下的纯逻辑子模块
- **THEN** 它只包含 host core/UI core 与测试，不包含 UI 页面或平台代码，且不产出独立 HAP

#### Scenario: 第三方保持原样

- **WHEN** 对比变更前后的 `third_party/**`
- **THEN** 文件内容与目录结构无改动

### Requirement: 源码归属与命名唯一

原 `cjapp` 的 UI 页面、原 `cjapp/core` 的 UI 核心与 `hostkit` 的宿主层源码 SHALL 迁入 `entry`，并按单一包命名组织：平台代码为 `ohos_app_cangjie_entry.*`，纯逻辑为 `reddy_logic.*`；同一职责 MUST NOT 同时存在两份实现。

#### Scenario: 包名唯一

- **WHEN** 在 `entry` 内搜索入口视图、面板与宿主层类型
- **THEN** 每个职责只命中一份定义，不存在来自旧模块的并行副本

#### Scenario: 迁移后行为不变

- **WHEN** 源码迁入 `entry` 后启动应用
- **THEN** 原有连接、键浏览、值读写、终端、订阅与设置功能全部可用

### Requirement: 清理旧工程与冗余页面

原 `cjapp/` 与 `hostkit/` 工程目录 SHALL 在源码迁入并验证通过后移除；`entry/src/main/ets` 中不再参与运行时的 ArkTS 页面、视图、服务与跨语言桥接 SHALL 删除，删除前 MUST 把作为布局真源的 ArkTS 源码与截图基线归档保留。

#### Scenario: 旧目录移除

- **WHEN** 合并完成并构建通过
- **THEN** 仓库中不再存在 `cjapp/` 与 `hostkit/` 目录，也不存在指向它们的构建入口

#### Scenario: 归档先于删除

- **WHEN** 准备删除 ArkTS 页面源码
- **THEN** 参考源码与成对截图已归档到文档目录，可随时查阅对照

#### Scenario: 运行时无 ArkTS 页面

- **WHEN** 启动合并后的应用并查看日志
- **THEN** 没有 ArkTS 页面加载或跨语言 UI 调用记录

### Requirement: 合并后可构建可测试

合并后的工程 SHALL 能通过根工程既有构建入口一键构建，并保留原有引擎与宿主逻辑的测试能力；构建失败信息 MUST 能定位到具体源码或依赖。

#### Scenario: 根工程一键构建

- **WHEN** 开发者执行根工程的构建命令
- **THEN** 仓颉与资源被统一编译，产出可安装 HAP，无需先进入子工程

#### Scenario: 逻辑测试保留

- **WHEN** 运行引擎与宿主相关测试
- **THEN** 原有断言仍可执行并通过，不因模块合并丢失测试入口

### Requirement: 合并可回滚

模块合并 SHALL 以可回滚的方式进行：源码迁移、目录删除与 ets 清理分别成步，任一步失败 MUST 能回退到上一步可构建状态。

#### Scenario: 步骤失败回退

- **WHEN** 某一步合并后构建失败且无法快速修复
- **THEN** 回退该步改动，恢复到上一可构建状态，其余已完成步骤不受影响
