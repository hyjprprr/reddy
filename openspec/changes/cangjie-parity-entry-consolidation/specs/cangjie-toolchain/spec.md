## MODIFIED Requirements

### Requirement: 混编一键构建

含仓颉模块的工程 SHALL 通过根工程的既有一键构建入口（DevEco IDE 与命令行两种方式）产出完整 HAP，无需先进入 `cjapp` 或 `hostkit` 子工程，也无需在构建过程中手工执行仓颉侧的额外命令。

#### Scenario: 命令行构建

- **WHEN** 在工程根目录执行既有构建命令
- **THEN** 仓颉 UI、宿主层、资源与引擎依赖被统一编译，产出可安装的单一 HAP

#### Scenario: 子工程入口已移除

- **WHEN** 查找构建入口
- **THEN** 只存在根工程的构建入口，不再存在 `cjapp` 独立构建脚本作为发布路径
