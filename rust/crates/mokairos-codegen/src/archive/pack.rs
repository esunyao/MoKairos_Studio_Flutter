//! .mkui ZIP + MessagePack 原子打包器
//! 约定：常规保存时自动保留归档中已有的 history/、assets/ 与未覆盖的 codegen/ 条目。

use std::collections::BTreeMap;
use std::fs::{self, File};
use std::io::{Cursor, ErrorKind, Read, Seek, Write};
use std::path::{Path, PathBuf};

use chrono::Utc;
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipWriter};

use crate::archive::unpack::{
    check_entry_size, checked_archive, read_entry_bytes, validate_archive_entry_name,
};
use crate::archive::{
    CODEGEN_CODE_PREFIX, CODEGEN_LIB_PREFIX, CODEGEN_PREFIX, CODEGEN_PROFILE_ENTRY, DESIGN_ENTRY,
    HISTORY_INDEX_ENTRY, MANIFEST_ENTRY,
};
use crate::error::AppResult;
use crate::model::{
    CanvasSpec, CodegenBundle, ManifestStats, MkuiDocument, MkuiManifest, SavedMkuiReceipt,
    VersionIndex,
};

/// 统一规范化为 LF 换行
pub fn normalize_lf(input: &str) -> String {
    input.replace("\r\n", "\n").replace('\r', "\n")
}

/// 统计文档中的帧、图元与字符数量
pub fn compute_document_stats(doc: &MkuiDocument) -> ManifestStats {
    let mut graphic_count = 0usize;
    let mut text_count = 0usize;
    for frame in &doc.frames {
        graphic_count += frame.graphics.len();
        text_count += frame.graphics.iter().filter(|g| g.is_text()).count();
    }
    ManifestStats {
        frame_count: doc.frames.len(),
        graphic_count,
        text_count,
    }
}

/// 生成与文档同步的 manifest.json 元信息
pub fn build_manifest(
    doc: &MkuiDocument,
    head_commit_id: Option<String>,
    commit_count: usize,
) -> MkuiManifest {
    let now = Utc::now().to_rfc3339();
    MkuiManifest {
        format: "mkui".to_string(),
        schema_version: 1,
        app_version: env!("CARGO_PKG_VERSION").to_string(),
        project_id: doc.project_id.clone(),
        name: doc.name.clone(),
        description: doc.description.clone(),
        robot_role: doc.robot_role.clone(),
        canvas: CanvasSpec {
            width: 1920,
            height: 1080,
            origin: "bottom-left".to_string(),
        },
        active_frame_id: doc.active_frame_id.clone(),
        head_commit_id,
        commit_count,
        stats: compute_document_stats(doc),
        created_at: if doc.created_at.is_empty() {
            now.clone()
        } else {
            doc.created_at.clone()
        },
        updated_at: now,
    }
}

/// 读取已有 .mkui 包中除核心主文件外的附属条目（如 history/、assets/ 与 codegen/）
pub fn read_preserved_entries(path: &Path) -> AppResult<BTreeMap<String, Vec<u8>>> {
    match File::open(path) {
        Ok(file) => preserved_entries(file),
        Err(err) if err.kind() == ErrorKind::NotFound => Ok(BTreeMap::new()),
        Err(err) => Err(err.into()),
    }
}

/// 从旧工程字节流保留附属条目；首次保存时传 None。
pub fn read_preserved_entries_from_bytes(
    existing_mkui_bytes: Option<&[u8]>,
) -> AppResult<BTreeMap<String, Vec<u8>>> {
    match existing_mkui_bytes {
        Some(bytes) => preserved_entries(Cursor::new(bytes)),
        None => Ok(BTreeMap::new()),
    }
}

fn preserved_entries<R: Read + Seek>(reader: R) -> AppResult<BTreeMap<String, Vec<u8>>> {
    let mut archive = checked_archive(reader)?;
    let mut preserved = BTreeMap::new();
    for i in 0..archive.len() {
        let entry = archive.by_index_raw(i)?;
        if entry.is_dir() || matches!(entry.name(), MANIFEST_ENTRY | DESIGN_ENTRY) {
            continue;
        }
        let name = entry.name().to_owned();
        drop(entry);
        let data = read_entry_bytes(&mut archive, &name)?;
        preserved.insert(name, data);
    }
    Ok(preserved)
}

/// 原子写入 ZIP 字节流到目标文件（Windows 下安全处理已存在目标的替换）
pub fn atomic_write_bytes(target_path: &Path, bytes: &[u8]) -> AppResult<()> {
    if let Some(parent) = target_path.parent() {
        if !parent.as_os_str().is_empty() {
            fs::create_dir_all(parent)?;
        }
    }

    let file_name = target_path
        .file_name()
        .and_then(|n| n.to_str())
        .unwrap_or("archive.mkui");
    let tmp_path: PathBuf = target_path.with_file_name(format!(
        ".{file_name}.{}.tmp",
        uuid::Uuid::new_v4().simple()
    ));

    let mut file = File::create_new(&tmp_path)?;
    let result = (|| -> std::io::Result<()> {
        file.write_all(bytes)?;
        file.sync_all()?;
        drop(file);
        fs::rename(&tmp_path, target_path)
    })();
    if result.is_err() {
        let _ = fs::remove_file(&tmp_path);
    }
    Ok(result?)
}

/// 将条目表打包为 Deflate ZIP 字节流
pub fn write_zip_entries_to_vec(entries: &BTreeMap<String, Vec<u8>>) -> AppResult<Vec<u8>> {
    let cursor = std::io::Cursor::new(Vec::new());
    let mut writer = ZipWriter::new(cursor);
    let options = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);

    for (name, content) in entries {
        validate_archive_entry_name(name)?;
        check_entry_size(name, content.len() as u64)?;
        writer.start_file(name, options)?;
        writer.write_all(content)?;
    }

    let cursor = writer.finish()?;
    Ok(cursor.into_inner())
}

/// 保存和直接导出共用的 codegen 输入约束，长度按 LF 规范化后的 UTF-8 字节计算。
pub(crate) fn validate_codegen_bundle(bundle: &CodegenBundle) -> AppResult<()> {
    fn check_text(name: &str, text: &str) -> AppResult<()> {
        let crlf = text.matches("\r\n").count();
        check_entry_size(name, (text.len() - crlf) as u64)?;
        Ok(())
    }
    check_text(CODEGEN_PROFILE_ENTRY, &bundle.profile_toml)?;
    for (prefix, files) in [
        (CODEGEN_CODE_PREFIX, &bundle.code_files),
        (CODEGEN_LIB_PREFIX, &bundle.lib_overrides),
    ] {
        for (name, text) in files {
            validate_archive_entry_name(name)?;
            check_text(&format!("{prefix}{name}"), text)?;
        }
    }
    Ok(())
}

/// 保存工作区文档到 .mkui（不修改既有 codegen/* 条目）
pub fn save_mkui_archive(
    path: &Path,
    doc: &MkuiDocument,
    pending_commits: Option<(VersionIndex, BTreeMap<String, MkuiDocument>)>,
) -> AppResult<SavedMkuiReceipt> {
    save_mkui_archive_with_codegen(path, doc, pending_commits, None)
}

/// 保存工作区文档到 .mkui，同时可选写入 codegen/* 配置与代码文件
pub fn save_mkui_archive_with_codegen(
    path: &Path,
    doc: &MkuiDocument,
    pending_commits: Option<(VersionIndex, BTreeMap<String, MkuiDocument>)>,
    codegen: Option<&CodegenBundle>,
) -> AppResult<SavedMkuiReceipt> {
    let (bytes, receipt) = build_archive(
        read_preserved_entries(path)?,
        &path.to_string_lossy(),
        doc,
        pending_commits,
        codegen,
    )?;
    atomic_write_bytes(path, &bytes)?;
    Ok(receipt)
}

/// 在内存构建完整 .mkui，返回 Deflate ZIP 与对应的保存回执。
pub fn save_mkui_bytes(
    existing_mkui_bytes: Option<&[u8]>,
    virtual_name: &str,
    doc: &MkuiDocument,
    pending_commits: Option<(VersionIndex, BTreeMap<String, MkuiDocument>)>,
    codegen: Option<&CodegenBundle>,
) -> AppResult<(Vec<u8>, SavedMkuiReceipt)> {
    build_archive(
        read_preserved_entries_from_bytes(existing_mkui_bytes)?,
        virtual_name,
        doc,
        pending_commits,
        codegen,
    )
}

fn build_archive(
    mut entries: BTreeMap<String, Vec<u8>>,
    name: &str,
    doc: &MkuiDocument,
    pending_commits: Option<(VersionIndex, BTreeMap<String, MkuiDocument>)>,
    codegen: Option<&CodegenBundle>,
) -> AppResult<(Vec<u8>, SavedMkuiReceipt)> {
    // 解析现有版本索引或使用传入的待落盘历史（用于新建草稿首次保存）
    let existing_index: VersionIndex = if let Some(raw_index) = entries.get(HISTORY_INDEX_ENTRY) {
        rmp_serde::from_slice(raw_index)?
    } else {
        VersionIndex::default()
    };

    let mut active_index = existing_index;
    if active_index.commits.is_empty()
        && let Some((index, snapshots)) = pending_commits
        && !index.commits.is_empty()
    {
        for (commit_id, snapshot) in snapshots {
            let entry = format!("history/commits/{commit_id}.msgpack");
            validate_archive_entry_name(&entry)?;
            entries.insert(entry, rmp_serde::to_vec_named(&snapshot)?);
        }
        active_index = index;
        entries.insert(
            HISTORY_INDEX_ENTRY.to_string(),
            rmp_serde::to_vec_named(&active_index)?,
        );
    } else if !entries.contains_key(HISTORY_INDEX_ENTRY) {
        entries.insert(
            HISTORY_INDEX_ENTRY.to_string(),
            rmp_serde::to_vec_named(&active_index)?,
        );
    }

    if let Some(bundle) = codegen {
        validate_codegen_bundle(bundle)?;
        entries.retain(|k, _| !k.starts_with(CODEGEN_PREFIX));
        if !bundle.profile_toml.trim().is_empty() {
            entries.insert(
                CODEGEN_PROFILE_ENTRY.to_string(),
                normalize_lf(&bundle.profile_toml).into_bytes(),
            );
        }
        for (prefix, files) in [
            (CODEGEN_CODE_PREFIX, &bundle.code_files),
            (CODEGEN_LIB_PREFIX, &bundle.lib_overrides),
        ] {
            for (path, content) in files {
                entries.insert(
                    format!("{prefix}{path}"),
                    normalize_lf(content).into_bytes(),
                );
            }
        }
    }

    let msgpack_bytes = rmp_serde::to_vec_named(doc)?;
    let msgpack_len = msgpack_bytes.len();
    entries.insert(DESIGN_ENTRY.to_string(), msgpack_bytes);

    let manifest = build_manifest(
        doc,
        active_index.head_commit_id.clone(),
        active_index.commits.len(),
    );
    let manifest_bytes = serde_json::to_vec_pretty(&manifest)?;
    entries.insert(MANIFEST_ENTRY.to_string(), manifest_bytes);

    let zip_bytes = write_zip_entries_to_vec(&entries)?;
    let archive_size_bytes = zip_bytes.len() as u64;

    Ok((
        zip_bytes,
        SavedMkuiReceipt {
            file_path: name.replace('\\', "/"),
            manifest,
            archive_size_bytes,
            msgpack_bytes: msgpack_len,
        },
    ))
}
