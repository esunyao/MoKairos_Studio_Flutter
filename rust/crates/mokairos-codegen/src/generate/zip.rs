//! Web 与桌面共用的纯内存生成源码 ZIP 导出。
use std::collections::BTreeMap;

use super::render::{GenerateOptions, render_custom_scaffold, render_project};
use super::write::normalized_source;
use crate::archive::pack::{validate_codegen_bundle, write_zip_entries_to_vec};
use crate::error::{AppError, AppResult, Diagnostic};
use crate::model::{CodegenBundle, MkuiDocument};

/// 将渲染结果与可选自定义骨架直接导出为 ZIP。清单中的相对路径与 ZIP 完全一致。
pub fn pack_generated_sources_zip(
    doc: &MkuiDocument,
    codegen: &CodegenBundle,
    include_custom_scaffold: bool,
    mkui_name: Option<&str>,
) -> AppResult<(Vec<u8>, Vec<String>, Vec<Diagnostic>)> {
    validate_codegen_bundle(codegen)?;
    let options = GenerateOptions {
        mkui_name: mkui_name
            .map(str::to_owned)
            .unwrap_or_else(|| format!("{}.mkui", doc.name)),
        ..Default::default()
    };
    let generated = render_project(doc, codegen, &options)?;
    let errors: Vec<_> = generated
        .diagnostics
        .iter()
        .filter(|d| d.is_error())
        .map(|d| d.message.as_str())
        .collect();
    if !errors.is_empty() {
        return Err(AppError::Codegen(errors.join("；")));
    }
    let mut entries = BTreeMap::new();
    for (name, content) in generated.files {
        let path = format!("generated/{name}");
        entries.insert(path, normalized_source(&content).into_bytes());
    }
    if include_custom_scaffold {
        let (name, content) = render_custom_scaffold(codegen, None, None)?;
        entries.insert(
            format!("custom/{name}"),
            normalized_source(&content).into_bytes(),
        );
    }
    let bytes = write_zip_entries_to_vec(&entries)?;
    Ok((bytes, entries.into_keys().collect(), generated.diagnostics))
}
