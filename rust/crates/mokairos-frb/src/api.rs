//! Rust ↔ Dart 的数据边界。业务结构沿用引擎的 serde JSON，归档直接传字节。
#[cfg(not(target_arch = "wasm32"))]
use mokairos_core::commands::version_cmd;
use mokairos_core::{
    commands::{codegen_cmd as codegen, project_cmd as project, protocol_cmd},
    versioning::snapshot,
};
use serde::{de::DeserializeOwned, Serialize};

/// 引擎和归档格式的版本以及实际执行目标。
pub struct BridgeHealthInfo {
    pub engine_version: String,
    pub schema_version: u32,
    pub target_os: String,
    pub is_wasm: bool,
}

/// 二进制产物和对应的 JSON 元信息。
pub struct BridgeBytesAndJson {
    pub bytes: Vec<u8>,
    pub json: String,
}

/// 可直接保存的 CMake 模块以及项目接入片段。
pub struct BridgeCmakeText {
    pub cmake_content: String,
    pub snippet: String,
}

fn error_text(error: impl std::fmt::Display) -> String {
    error.to_string()
}
fn decode<T: DeserializeOwned>(json: &str, field: &str) -> Result<T, String> {
    serde_json::from_str(json).map_err(|error| format!("{field}: {error}"))
}
fn encode(value: impl Serialize) -> Result<String, String> {
    serde_json::to_string(&value).map_err(error_text)
}

#[cfg(target_arch = "wasm32")]
const WEB_PATH_ERROR: &str = "Web 平台不支持本地文件路径读写，请改用字节流接口";

/// 读取引擎版本、归档格式版本和运行目标。
pub fn bridge_health_check() -> BridgeHealthInfo {
    BridgeHealthInfo {
        engine_version: env!("CARGO_PKG_VERSION").into(),
        schema_version: 1,
        // wasm32-unknown-unknown 的标准库没有宿主 OS 名称。
        target_os: if cfg!(all(target_arch = "wasm32", target_os = "unknown")) {
            "web"
        } else {
            std::env::consts::OS
        }
        .into(),
        is_wasm: cfg!(target_arch = "wasm32"),
    }
}

/// 保存桌面工程，返回保存回执 JSON。
pub fn project_save_mkui(
    file_path: String,
    document_json: String,
    pending_history_json: Option<String>,
    codegen_json: Option<String>,
) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path, document_json, pending_history_json, codegen_json);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        let document = decode(&document_json, "documentJson")?;
        let history = pending_history_json
            .as_deref()
            .map(|s| decode(s, "pendingHistoryJson"))
            .transpose()?;
        let bundle = codegen_json
            .as_deref()
            .map(|s| decode(s, "codegenJson"))
            .transpose()?;
        encode(
            project::project_save_mkui(file_path, document, history, bundle).map_err(error_text)?,
        )
    }
}

/// 在内存保存工程；bytes 为完整归档，json 为保存回执。
pub fn project_save_mkui_bytes(
    existing_mkui_bytes: Option<Vec<u8>>,
    virtual_name: String,
    document_json: String,
    pending_history_json: Option<String>,
    codegen_json: Option<String>,
) -> Result<BridgeBytesAndJson, String> {
    let document = decode(&document_json, "documentJson")?;
    let history = pending_history_json
        .as_deref()
        .map(|s| decode(s, "pendingHistoryJson"))
        .transpose()?;
    let bundle = codegen_json
        .as_deref()
        .map(|s| decode(s, "codegenJson"))
        .transpose()?;
    let (bytes, receipt) = project::project_save_mkui_bytes(
        existing_mkui_bytes.as_deref(),
        &virtual_name,
        &document,
        history,
        bundle.as_ref(),
    )
    .map_err(error_text)?;
    Ok(BridgeBytesAndJson {
        bytes,
        json: encode(receipt)?,
    })
}

/// 打开桌面归档并返回工程 JSON。
pub fn project_open_mkui(file_path: String) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path,);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        encode(project::project_open_mkui(file_path).map_err(error_text)?)
    }
}

/// 从字节流读取工程 JSON。
pub fn project_open_mkui_bytes(
    mkui_bytes: Vec<u8>,
    virtual_name: String,
) -> Result<String, String> {
    encode(project::project_open_mkui_bytes(&mkui_bytes, &virtual_name).map_err(error_text)?)
}

/// 从桌面归档读取 manifest JSON。
pub fn project_read_manifest(file_path: String) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path,);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        encode(project::project_read_manifest(file_path).map_err(error_text)?)
    }
}

/// 从字节流读取 manifest JSON。
pub fn project_read_manifest_bytes(mkui_bytes: Vec<u8>) -> Result<String, String> {
    encode(project::project_read_manifest_bytes(&mkui_bytes).map_err(error_text)?)
}

/// 读取桌面 UTF-8 文件。
pub fn project_read_text_file(file_path: String) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path,);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        project::project_read_text_file(file_path).map_err(error_text)
    }
}

/// 写入桌面 UTF-8 文本。
pub fn project_write_text_file(file_path: String, content: String) -> Result<(), String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path, content);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        project::project_write_text_file(file_path, content).map_err(error_text)
    }
}

/// 向桌面工程提交快照并返回版本索引 JSON。
pub fn version_commit(
    file_path: String,
    document_json: String,
    message: String,
    version_tag: Option<String>,
    author: Option<String>,
) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path, document_json, message, version_tag, author);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        let document = decode(&document_json, "documentJson")?;
        encode(
            version_cmd::version_commit(file_path, document, message, version_tag, author)
                .map_err(error_text)?,
        )
    }
}

/// 在内存中提交快照；bytes 为更新后归档，json 为版本索引。
pub fn version_commit_bytes(
    existing_mkui_bytes: Vec<u8>,
    document_json: String,
    message: String,
    version_tag: Option<String>,
    author: Option<String>,
) -> Result<BridgeBytesAndJson, String> {
    let document = decode(&document_json, "documentJson")?;
    let (bytes, index) = snapshot::commit_version_to_bytes(
        &existing_mkui_bytes,
        &document,
        &message,
        version_tag,
        author.as_deref().unwrap_or("Designer"),
    )
    .map_err(error_text)?;
    Ok(BridgeBytesAndJson {
        bytes,
        json: encode(index)?,
    })
}

/// 读取桌面工程的版本索引 JSON。
pub fn version_list(file_path: String) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path,);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        encode(version_cmd::version_list(file_path).map_err(error_text)?)
    }
}

/// 读取内存归档的版本索引 JSON。
pub fn version_list_bytes(mkui_bytes: Vec<u8>) -> Result<String, String> {
    encode(snapshot::list_versions_in_bytes(&mkui_bytes).map_err(error_text)?)
}

/// 读取桌面工程的指定快照 JSON。
pub fn version_load_snapshot(file_path: String, commit_id: String) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (file_path, commit_id);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        encode(version_cmd::version_load_snapshot(file_path, commit_id).map_err(error_text)?)
    }
}

/// 读取内存归档的指定快照 JSON。
pub fn version_load_snapshot_bytes(
    mkui_bytes: Vec<u8>,
    commit_id: String,
) -> Result<String, String> {
    encode(snapshot::load_commit_snapshot_bytes(&mkui_bytes, &commit_id).map_err(error_text)?)
}

/// 将桌面工程的指定快照导出为独立工程。
pub fn version_export_commit(
    source_path: String,
    target_path: String,
    commit_id: String,
) -> Result<(), String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (source_path, target_path, commit_id);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        version_cmd::version_export_commit(source_path, target_path, commit_id).map_err(error_text)
    }
}

/// 将指定快照导出为独立工程字节流。
pub fn version_export_commit_bytes(
    source_mkui_bytes: Vec<u8>,
    commit_id: String,
) -> Result<Vec<u8>, String> {
    snapshot::export_commit_to_bytes(&source_mkui_bytes, &commit_id).map_err(error_text)
}

/// 对文档运行协议预检并返回报告 JSON。
pub fn protocol_preflight(document_json: String) -> Result<String, String> {
    let document = decode(&document_json, "documentJson")?;
    encode(protocol_cmd::protocol_preflight(document))
}

/// 读取内置生成预设清单 JSON。
pub fn codegen_load_presets() -> Result<String, String> {
    encode(codegen::codegen_load_presets())
}

/// 读取内置基底模板 JSON。
pub fn codegen_load_builtin_base_lib() -> Result<String, String> {
    encode(codegen::codegen_load_builtin_base_lib())
}

/// 解析 TOML 配置并返回配置 JSON。
pub fn codegen_parse_profile(profile_toml: String) -> Result<String, String> {
    encode(codegen::codegen_parse_profile(profile_toml).map_err(error_text)?)
}

/// 校验配置、文档和代码文件，返回诊断清单 JSON。
pub fn codegen_validate_profile(
    profile_toml: String,
    document_json: String,
    code_files_json: String,
) -> Result<String, String> {
    let document = decode(&document_json, "documentJson")?;
    encode(codegen::codegen_validate_profile(
        profile_toml,
        document,
        decode(&code_files_json, "codeFilesJson")?,
    ))
}

/// 在内存渲染代码预览并返回文件和诊断 JSON。
pub fn codegen_preview(
    document_json: String,
    codegen_json: String,
    mkui_name: Option<String>,
) -> Result<String, String> {
    let document = decode(&document_json, "documentJson")?;
    let bundle = decode(&codegen_json, "codegenJson")?;
    encode(codegen::codegen_preview(document, bundle, mkui_name).map_err(error_text)?)
}

/// 解析给定源码文本的函数目录；path 为逻辑文件名。
pub fn codegen_parse_codefile(
    path: String,
    content: String,
    prefix: String,
) -> Result<String, String> {
    encode(codegen::codegen_parse_codefile(path, content, prefix))
}

/// 从给定源码文本更新函数块，返回编辑结果 JSON。
pub fn codegen_upsert_code_node(
    path: String,
    content: String,
    prefix: String,
    spec_json: String,
) -> Result<String, String> {
    encode(codegen::codegen_upsert_code_node(
        path,
        content,
        prefix,
        decode(&spec_json, "specJson")?,
    ))
}

/// 将 CMake 模块写入桌面目录并返回接入信息 JSON。
pub fn codegen_export_cmake(
    target_dir: String,
    mkui_file_name: String,
    prefix: String,
    version: Option<String>,
    base_url: Option<String>,
) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (target_dir, mkui_file_name, prefix, version, base_url);
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        encode(
            codegen::codegen_export_cmake(target_dir, mkui_file_name, prefix, version, base_url)
                .map_err(error_text)?,
        )
    }
}

/// 在内存生成 CMake 模块和接入片段。
pub fn codegen_render_cmake_bundle(
    mkui_file_name: String,
    prefix: String,
    version: Option<String>,
    base_url: Option<String>,
) -> Result<BridgeCmakeText, String> {
    let (cmake_content, snippet) =
        codegen::codegen_render_cmake_bundle(&mkui_file_name, &prefix, version, base_url)
            .map_err(error_text)?;
    Ok(BridgeCmakeText {
        cmake_content,
        snippet,
    })
}

/// 向桌面目录导出源码并返回文件清单和诊断 JSON。
pub fn codegen_export_sources(
    document_json: String,
    codegen_json: String,
    target_dir: String,
    include_custom_scaffold: bool,
    mkui_name: Option<String>,
) -> Result<String, String> {
    #[cfg(target_arch = "wasm32")]
    {
        let _ = (
            document_json,
            codegen_json,
            target_dir,
            include_custom_scaffold,
            mkui_name,
        );
        Err(WEB_PATH_ERROR.into())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        let document = decode(&document_json, "documentJson")?;
        let bundle = decode(&codegen_json, "codegenJson")?;
        encode(
            codegen::codegen_export_sources(
                document,
                bundle,
                target_dir,
                include_custom_scaffold,
                mkui_name,
            )
            .map_err(error_text)?,
        )
    }
}

/// 打包生成源码；json 含 writtenFiles 条目路径和 diagnostics。
pub fn codegen_export_sources_zip_bytes(
    document_json: String,
    codegen_json: String,
    include_custom_scaffold: bool,
    mkui_name: Option<String>,
) -> Result<BridgeBytesAndJson, String> {
    let document = decode(&document_json, "documentJson")?;
    let bundle = decode(&codegen_json, "codegenJson")?;
    let (bytes, written_files, diagnostics) =
        mokairos_codegen::generate::pack_generated_sources_zip(
            &document,
            &bundle,
            include_custom_scaffold,
            mkui_name.as_deref(),
        )
        .map_err(error_text)?;
    Ok(BridgeBytesAndJson {
        bytes,
        json: encode(
            serde_json::json!({ "writtenFiles": written_files, "diagnostics": diagnostics }),
        )?,
    })
}
