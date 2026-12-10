//! 工程、快照、协议与代码生成业务入口

pub mod codegen_cmd;
pub mod project_cmd;
pub mod protocol_cmd;
#[cfg(not(target_arch = "wasm32"))]
pub mod storage_cmd;
#[cfg(not(target_arch = "wasm32"))]
pub mod version_cmd;
