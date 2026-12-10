# 纯 Dart 协议包导航

本包是编辑器和遥测画布共用的领域层。先读[公开 API、四个模板与验证入口](doc/README.md)。仓库规范见[根指南](../../AGENTS.md)。

| 要处理的任务 | 从这里进入 |
| --- | --- |
| 修改文档模型、坐标换算、命名、预算或协议预检 | [协议源码](lib/src/protocol/) · [协议与画布约束](../../.agents/skills/protocol-canvas-rules/SKILL.md) |
| 修改工程交换、版本差异或通用模板 | [RMUI 适配](lib/src/adapters/) · [文档差异](lib/src/versioning/) · [模板目录](lib/src/templates/) |
| 修改代码生成配置、节点端口或 TOML 输出 | [代码生成领域模块](lib/src/codegen/) · [Rust 参考实现](../../rust/crates/mokairos-codegen/) |
| 核对公开范围、依赖方向和跨引擎结果 | [公共入口](lib/mokairos_protocol.dart) · [分层守卫](test/protocol_layering_test.dart) · [桥接对齐测试](../mokairos_bridge/test/protocol_rust_parity_test.dart) · [分层与交付约束](../../.agents/skills/flutter-rust-delivery/SKILL.md) |

包内代码按所在模块相对导入，跨包消费者使用公共入口。公共导出由维护者统一维护。
