# Rust 桥接入口

仓库规范见[根指南](../../../AGENTS.md)。接口行为和生成步骤见[模块说明](doc/README.md)。修改 [api.rs](src/api.rs) 的公开类型或签名后，使用仓库锁定的 FRB 工具重新生成两端绑定。
