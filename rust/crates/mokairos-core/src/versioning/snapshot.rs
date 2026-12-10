//! .mkui 内置快照版本控制引擎

use std::collections::BTreeMap;
#[cfg(not(target_arch = "wasm32"))]
use std::fs::File;
use std::io::{Cursor, Read, Seek};
#[cfg(not(target_arch = "wasm32"))]
use std::path::Path;

use chrono::Utc;
use sha2::{Digest, Sha256};

#[cfg(not(target_arch = "wasm32"))]
use crate::archive::pack::{atomic_write_bytes, read_preserved_entries};
use crate::archive::pack::{
    build_manifest, compute_document_stats, read_preserved_entries_from_bytes,
    write_zip_entries_to_vec,
};
use crate::archive::unpack::{
    checked_archive, read_optional_entry_bytes, validate_archive_entry_name,
};
use crate::archive::{
    CODEGEN_PREFIX, DESIGN_ENTRY, HISTORY_COMMITS_PREFIX, HISTORY_INDEX_ENTRY, MANIFEST_ENTRY,
};
use crate::error::{AppError, AppResult};
use crate::model::{MkuiDocument, VersionCommitEntry, VersionIndex};

/// 提交当前设计文档为 .mkui 包内不可变历史快照（同时更新工作区 design.msgpack）
#[cfg(not(target_arch = "wasm32"))]
pub fn commit_version_to_archive(
    path: &Path,
    doc: &MkuiDocument,
    message: &str,
    version_tag: Option<String>,
    author: &str,
) -> AppResult<VersionIndex> {
    let (zip, index) = commit_entries(
        read_preserved_entries(path)?,
        doc,
        message,
        version_tag,
        author,
    )?;
    atomic_write_bytes(path, &zip)?;
    Ok(index)
}

/// 在内存中提交快照，返回更新后的完整 ZIP 与索引。
pub fn commit_version_to_bytes(
    existing_mkui_bytes: &[u8],
    doc: &MkuiDocument,
    message: &str,
    version_tag: Option<String>,
    author: &str,
) -> AppResult<(Vec<u8>, VersionIndex)> {
    commit_entries(
        read_preserved_entries_from_bytes(Some(existing_mkui_bytes))?,
        doc,
        message,
        version_tag,
        author,
    )
}

fn commit_entries(
    mut entries: BTreeMap<String, Vec<u8>>,
    doc: &MkuiDocument,
    message: &str,
    version_tag: Option<String>,
    author: &str,
) -> AppResult<(Vec<u8>, VersionIndex)> {
    let mut index: VersionIndex = if let Some(idx_bytes) = entries.get(HISTORY_INDEX_ENTRY) {
        rmp_serde::from_slice(idx_bytes)?
    } else {
        VersionIndex::default()
    };

    let doc_bytes = rmp_serde::to_vec_named(doc)?;
    let sha256 = hex::encode(Sha256::digest(&doc_bytes));

    // 保留历史 ID 格式，同秒随机后缀碰撞时不能覆盖已有快照。
    let commit_id = loop {
        let id = format!(
            "c_{}_{}",
            Utc::now().format("%Y%m%d%H%M%S"),
            &uuid::Uuid::new_v4().simple().to_string()[..6]
        );
        if !entries.contains_key(&format!("{HISTORY_COMMITS_PREFIX}{id}.msgpack"))
            && !index.commits.iter().any(|commit| commit.commit_id == id)
        {
            break id;
        }
    };
    let stats = compute_document_stats(doc);
    let clean_tag = version_tag.and_then(|t| {
        let trimmed = t.trim().to_string();
        if trimmed.is_empty() {
            None
        } else {
            Some(trimmed)
        }
    });

    let entry = VersionCommitEntry {
        commit_id: commit_id.clone(),
        parent_id: index.head_commit_id.clone(),
        version_tag: clean_tag,
        message: if message.trim().is_empty() {
            "保存版本快照".to_string()
        } else {
            message.trim().to_string()
        },
        author: if author.trim().is_empty() {
            "Designer".to_string()
        } else {
            author.trim().to_string()
        },
        created_at: Utc::now().to_rfc3339(),
        sha256,
        frame_count: stats.frame_count,
        graphic_count: stats.graphic_count,
        text_count: stats.text_count,
    };

    // 写入历史快照与最新工作区
    entries.insert(
        format!("{HISTORY_COMMITS_PREFIX}{commit_id}.msgpack"),
        doc_bytes.clone(),
    );
    entries.insert(DESIGN_ENTRY.to_string(), doc_bytes);

    index.head_commit_id = Some(commit_id);
    index.commits.push(entry);

    let index_bytes = rmp_serde::to_vec_named(&index)?;
    entries.insert(HISTORY_INDEX_ENTRY.to_string(), index_bytes);

    let manifest = build_manifest(doc, index.head_commit_id.clone(), index.commits.len());
    let manifest_bytes = serde_json::to_vec_pretty(&manifest)?;
    entries.insert(MANIFEST_ENTRY.to_string(), manifest_bytes);

    let zip_bytes = write_zip_entries_to_vec(&entries)?;
    Ok((zip_bytes, index))
}

/// 读取 .mkui 内的提交列表索引
#[cfg(not(target_arch = "wasm32"))]
pub fn list_versions_in_archive(path: &Path) -> AppResult<VersionIndex> {
    list_versions(File::open(path)?)
}

/// 读取内存归档的历史索引。
pub fn list_versions_in_bytes(bytes: &[u8]) -> AppResult<VersionIndex> {
    list_versions(Cursor::new(bytes))
}

fn list_versions(reader: impl Read + Seek) -> AppResult<VersionIndex> {
    let mut archive = checked_archive(reader)?;
    match read_optional_entry_bytes(&mut archive, HISTORY_INDEX_ENTRY)? {
        Some(bytes) => Ok(rmp_serde::from_slice(&bytes)?),
        None => Ok(VersionIndex::default()),
    }
}

/// 读取指定 commit_id 的完整设计文档快照
#[cfg(not(target_arch = "wasm32"))]
pub fn load_commit_snapshot(path: &Path, commit_id: &str) -> AppResult<MkuiDocument> {
    snapshot_from_reader(File::open(path)?, commit_id)
}

/// 读取指定提交的独立设计快照。
pub fn load_commit_snapshot_bytes(bytes: &[u8], commit_id: &str) -> AppResult<MkuiDocument> {
    snapshot_from_reader(Cursor::new(bytes), commit_id)
}

fn snapshot_name(commit_id: &str) -> AppResult<String> {
    validate_archive_entry_name(commit_id)?;
    if commit_id.contains('/') {
        return Err(AppError::SecurityViolation(
            "提交 ID 必须为单个路径段".into(),
        ));
    }
    Ok(format!("{HISTORY_COMMITS_PREFIX}{commit_id}.msgpack"))
}

fn snapshot_from_reader(reader: impl Read + Seek, commit_id: &str) -> AppResult<MkuiDocument> {
    let name = snapshot_name(commit_id)?;
    let bytes = read_optional_entry_bytes(&mut checked_archive(reader)?, &name)?
        .ok_or_else(|| AppError::NotFound(format!("未找到提交快照: {commit_id}")))?;
    let doc: MkuiDocument = rmp_serde::from_slice(&bytes)?;
    Ok(doc)
}

/// 将指定历史版本导出为独立的 .mkui 文件（以该版本为唯一历史并保留当前工作区 codegen/*）
#[cfg(not(target_arch = "wasm32"))]
pub fn export_commit_to_mkui(
    source_path: &Path,
    target_path: &Path,
    commit_id: &str,
) -> AppResult<()> {
    let bytes = export_entries(read_preserved_entries(source_path)?, commit_id)?;
    atomic_write_bytes(target_path, &bytes)
}

/// 从归档字节导出只含所选版本与当前代码配置的独立工程。
pub fn export_commit_to_bytes(source_bytes: &[u8], commit_id: &str) -> AppResult<Vec<u8>> {
    export_entries(
        read_preserved_entries_from_bytes(Some(source_bytes))?,
        commit_id,
    )
}

fn export_entries(mut entries: BTreeMap<String, Vec<u8>>, commit_id: &str) -> AppResult<Vec<u8>> {
    let doc_bytes = entries
        .remove(&snapshot_name(commit_id)?)
        .ok_or_else(|| AppError::NotFound(format!("未找到提交快照: {commit_id}")))?;
    let snapshot_doc: MkuiDocument = rmp_serde::from_slice(&doc_bytes)?;
    entries.retain(|name, _| name.starts_with(CODEGEN_PREFIX));

    let stats = compute_document_stats(&snapshot_doc);
    let sha256 = hex::encode(Sha256::digest(&doc_bytes));

    let exported_commit_id = commit_id.to_string();
    let index = VersionIndex {
        head_commit_id: Some(exported_commit_id.clone()),
        commits: vec![VersionCommitEntry {
            commit_id: exported_commit_id.clone(),
            parent_id: None,
            version_tag: Some("exported".to_string()),
            message: format!("从历史版本 {commit_id} 导出"),
            author: "MoKairos Studio".to_string(),
            created_at: Utc::now().to_rfc3339(),
            sha256,
            frame_count: stats.frame_count,
            graphic_count: stats.graphic_count,
            text_count: stats.text_count,
        }],
    };

    entries.insert(
        format!("{HISTORY_COMMITS_PREFIX}{exported_commit_id}.msgpack"),
        doc_bytes.clone(),
    );
    entries.insert(DESIGN_ENTRY.to_string(), doc_bytes);
    entries.insert(
        HISTORY_INDEX_ENTRY.to_string(),
        rmp_serde::to_vec_named(&index)?,
    );

    let manifest = build_manifest(&snapshot_doc, Some(exported_commit_id), 1);
    entries.insert(
        MANIFEST_ENTRY.to_string(),
        serde_json::to_vec_pretty(&manifest)?,
    );

    write_zip_entries_to_vec(&entries)
}

#[cfg(all(test, not(target_arch = "wasm32")))]
mod tests;
