# mokairos-core

本 crate 将工程保存、版本历史、协议预检与代码生成编排提供给 Rust 调用方和 FRB。归档格式、模型、预检与渲染复用相邻的 [mokairos-codegen](../../mokairos-codegen/doc/README.md)。

| 操作 | 桌面路径入口 | 内存入口 |
| --- | --- | --- |
| 提交当前设计 | `commit_version_to_archive` | `commit_version_to_bytes` |
| 列出提交 | `list_versions_in_archive` | `list_versions_in_bytes` |
| 恢复指定快照 | `load_commit_snapshot` | `load_commit_snapshot_bytes` |
| 导出独立工程 | `export_commit_to_mkui` | `export_commit_to_bytes` |

上述函数可从 crate 根或 `versioning::snapshot` 引用。内存提交接收现有 ZIP 的 `&[u8]` 和设计文档，返回完整新归档与 `VersionIndex`。新建工程先用 `project_save_mkui_bytes` 创建初始归档。独立导出保留所选提交 ID，将其设为唯一历史，并保留当前工作区的代码生成配置。

[commands](../src/commands/mod.rs) 提供有类型的业务函数。桌面最近工程索引由调用方提供应用数据目录。字节流、协议预检、代码预览与 CMake 文本生成可以直接在 Web 使用。

桌面文本保存沿用 UTF-8 和 CRLF 转 LF 的约定，保留空行、首尾空格与文件末尾状态。文本、快照和代码导出均通过同目录临时文件替换目标。WASM 编译时排除本地文件命令，历史查询在两端均使用 codegen 的归档安全预检。

在仓库根运行 `cargo test -p mokairos-core` 验证桌面与内存归档互读、版本导出和非法路径拒绝。运行 `cargo check -p mokairos-core --target wasm32-unknown-unknown` 验证 Web 编译。
