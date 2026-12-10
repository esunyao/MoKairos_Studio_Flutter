//! .mkui 与兼容文本工程读写命令

use std::collections::BTreeMap;
#[cfg(not(target_arch = "wasm32"))]
use std::fs;
#[cfg(not(target_arch = "wasm32"))]
use std::path::PathBuf;

use serde::Deserialize;

use crate::archive::pack::save_mkui_bytes;
#[cfg(not(target_arch = "wasm32"))]
use crate::archive::pack::{atomic_write_bytes, normalize_lf, save_mkui_archive_with_codegen};
#[cfg(not(target_arch = "wasm32"))]
use crate::archive::unpack::{open_mkui_archive, read_mkui_manifest};
use crate::error::AppResult;
use crate::model::{CodegenBundle, MkuiDocument, SavedMkuiReceipt, VersionIndex};

#[cfg(not(target_arch = "wasm32"))]
use crate::model::{MkuiManifest, OpenedMkuiProject};

pub use crate::archive::unpack::{
    open_mkui_bytes as project_open_mkui_bytes,
    read_mkui_manifest_bytes as project_read_manifest_bytes,
};

#[derive(Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PendingHistoryPayload {
    pub index: VersionIndex,
    pub snapshots: BTreeMap<String, MkuiDocument>,
}

/// 保存设计文档到 .mkui（ZIP + MessagePack），保留原有历史快照并可选写入 codegen/*
#[cfg(not(target_arch = "wasm32"))]
pub fn project_save_mkui(
    file_path: String,
    document: MkuiDocument,
    pending_history: Option<PendingHistoryPayload>,
    codegen: Option<CodegenBundle>,
) -> AppResult<SavedMkuiReceipt> {
    let path = PathBuf::from(file_path);
    let pending = pending_history.map(|p| (p.index, p.snapshots));
    save_mkui_archive_with_codegen(&path, &document, pending, codegen.as_ref())
}

/// 打开并校验 .mkui 工程
#[cfg(not(target_arch = "wasm32"))]
pub fn project_open_mkui(file_path: String) -> AppResult<OpenedMkuiProject> {
    let path = PathBuf::from(file_path);
    open_mkui_archive(&path)
}

/// 仅快速读取 .mkui 内明文 manifest.json
#[cfg(not(target_arch = "wasm32"))]
pub fn project_read_manifest(file_path: String) -> AppResult<MkuiManifest> {
    let path = PathBuf::from(file_path);
    read_mkui_manifest(&path)
}

/// 读取 UTF-8 文本文件（用于导入 .rmui / .json）
#[cfg(not(target_arch = "wasm32"))]
pub fn project_read_text_file(file_path: String) -> AppResult<String> {
    let content = fs::read_to_string(file_path)?;
    Ok(content)
}

/// 写入 UTF-8 文本文件（用于兼容导出 .rmui / .json，强制 LF 换行）
#[cfg(not(target_arch = "wasm32"))]
pub fn project_write_text_file(file_path: String, content: String) -> AppResult<()> {
    let path = PathBuf::from(file_path);
    atomic_write_bytes(&path, normalize_lf(&content).as_bytes())
}

/// 将工程和可选草稿历史保存到完整的内存归档。
pub fn project_save_mkui_bytes(
    existing: Option<&[u8]>,
    virtual_name: &str,
    document: &MkuiDocument,
    pending_history: Option<PendingHistoryPayload>,
    codegen: Option<&CodegenBundle>,
) -> AppResult<(Vec<u8>, SavedMkuiReceipt)> {
    save_mkui_bytes(
        existing,
        virtual_name,
        document,
        pending_history.map(|p| (p.index, p.snapshots)),
        codegen,
    )
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests {
    use super::*;

    #[test]
    fn text_replacement_preserves_utf8_whitespace_and_empty_content() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("sub").join("工程.json");
        let name = path.to_str().unwrap();
        for (input, expected) in [
            ("旧内容\n", "旧内容\n"),
            ("  中文\r\n\r\n末尾  ", "  中文\n\n末尾  "),
            ("", ""),
        ] {
            project_write_text_file(name.into(), input.into()).unwrap();
            assert_eq!(fs::read(&path).unwrap(), expected.as_bytes());
            assert_eq!(project_read_text_file(name.into()).unwrap(), expected);
        }
        assert_eq!(fs::read_dir(path.parent().unwrap()).unwrap().count(), 1);
    }
}
