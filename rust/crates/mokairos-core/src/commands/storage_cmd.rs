//! 最近工程索引。桌面宿主负责提供应用数据目录。
use std::fs;
use std::io::ErrorKind;
use std::path::Path;

use crate::archive::pack::atomic_write_bytes;
use crate::error::AppResult;
use crate::model::RecentProjectEntry;

/// 首次启动时返回空列表，兼容旧宿主对损坏 JSON 的回退行为。
pub fn recent_projects_load(app_data_dir: &Path) -> AppResult<Vec<RecentProjectEntry>> {
    match fs::read_to_string(app_data_dir.join("recent_projects.json")) {
        Ok(text) => Ok(serde_json::from_str(&text).unwrap_or_default()),
        Err(err) if err.kind() == ErrorKind::NotFound => Ok(Vec::new()),
        Err(err) => Err(err.into()),
    }
}

/// 先序列化完整列表，再原子替换已有索引。
pub fn recent_projects_save(app_data_dir: &Path, entries: &[RecentProjectEntry]) -> AppResult<()> {
    atomic_write_bytes(
        &app_data_dir.join("recent_projects.json"),
        &serde_json::to_vec_pretty(entries)?,
    )
}
