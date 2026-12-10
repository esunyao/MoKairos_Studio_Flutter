use super::*;
use crate::archive::pack::save_mkui_archive;
use crate::archive::unpack::{open_mkui_archive, read_mkui_manifest};
use crate::model::{MkuiFrame, MkuiGraphic, MkuiGroup};

fn sample_doc(text: &str) -> MkuiDocument {
    MkuiDocument {
        schema_version: 1,
        project_id: "proj_test".to_string(),
        name: "测试步兵HUD".to_string(),
        description: "单元测试样例".to_string(),
        robot_role: "infantry_3".to_string(),
        active_frame_id: "frm_1".to_string(),
        frames: vec![MkuiFrame {
            id: "frm_1".to_string(),
            name: "Main_HUD".to_string(),
            groups: vec![MkuiGroup {
                id: "grp_1".to_string(),
                name: "Core".to_string(),
                visible: true,
                locked: false,
                collapsed: false,
            }],
            graphics: vec![
                MkuiGraphic::Arc {
                    id: "g_1".to_string(),
                    figure_name: "g01".to_string(),
                    display_name: "超电弧".to_string(),
                    var_key: Some("supercap.arc".to_string()),
                    group_id: "grp_1".to_string(),
                    layer: 2,
                    color: 6,
                    line_width: 6,
                    dynamic: true,
                    visible: true,
                    locked: false,
                    center_x: 670,
                    center_y: 540,
                    rx: 180,
                    ry: 180,
                    start_angle: 225,
                    end_angle: 310,
                },
                MkuiGraphic::Text {
                    id: "g_2".to_string(),
                    figure_name: "g02".to_string(),
                    display_name: "模式状态".to_string(),
                    var_key: Some("chassis.spin".to_string()),
                    group_id: "grp_1".to_string(),
                    layer: 3,
                    color: 1,
                    line_width: 2,
                    dynamic: true,
                    visible: true,
                    locked: false,
                    x: 120,
                    y: 800,
                    font_size: 20,
                    text: text.to_string(),
                },
            ],
        }],
        created_at: "2026-11-25T00:00:00Z".to_string(),
        updated_at: "2026-11-25T00:00:00Z".to_string(),
    }
}

#[test]
fn roundtrip_msgpack_archive_and_preserve_history() {
    let dir = tempfile::tempdir().unwrap();
    let mkui_path = dir.path().join("infantry.mkui");

    let doc_v1 = sample_doc("SPIN: OFF");
    let saved_v1 = save_mkui_archive(&mkui_path, &doc_v1, None).unwrap();
    let json_len = serde_json::to_vec(&doc_v1).unwrap().len();
    assert!(saved_v1.msgpack_bytes < json_len);

    // 提交 v1 快照
    let idx1 = commit_version_to_archive(
        &mkui_path,
        &doc_v1,
        "初始版本",
        Some("v1.0".into()),
        "Esuny",
    )
    .unwrap();
    assert_eq!(idx1.commits.len(), 1);
    let c1_id = idx1.head_commit_id.clone().unwrap();

    // 修改并提交 v2 快照
    let doc_v2 = sample_doc("SPIN: ON");
    let idx2 = commit_version_to_archive(
        &mkui_path,
        &doc_v2,
        "开启小陀螺状态",
        Some("v2.0".into()),
        "Esuny",
    )
    .unwrap();
    assert_eq!(idx2.commits.len(), 2);

    // 常规保存不应丢失历史快照
    let doc_v3 = sample_doc("SPIN: BOOST");
    let receipt = save_mkui_archive(&mkui_path, &doc_v3, None).unwrap();
    assert_eq!(receipt.manifest.commit_count, 2);

    let opened = open_mkui_archive(&mkui_path).unwrap();
    assert_eq!(opened.document, doc_v3);
    assert_eq!(opened.history.commits.len(), 2);

    // 读取清单
    let manifest = read_mkui_manifest(&mkui_path).unwrap();
    assert_eq!(manifest.stats.graphic_count, 2);
    assert_eq!(manifest.stats.text_count, 1);

    // 恢复 v1 快照并导出独立包
    let restored = load_commit_snapshot(&mkui_path, &c1_id).unwrap();
    assert_eq!(restored, doc_v1);

    let export_path = dir.path().join("v1_export.mkui");
    export_commit_to_mkui(&mkui_path, &export_path, &c1_id).unwrap();
    let exported_opened = open_mkui_archive(&export_path).unwrap();
    assert_eq!(exported_opened.document, doc_v1);
}

#[test]
fn reject_zip_slip_paths() {
    use crate::archive::unpack::validate_archive_entry_name;
    assert!(validate_archive_entry_name("../evil.msgpack").is_err());
    assert!(validate_archive_entry_name("/abs/path").is_err());
    assert!(validate_archive_entry_name("C:\\evil").is_err());
    assert!(validate_archive_entry_name("history/commits/c_1.msgpack").is_ok());
}

#[test]
fn preserve_codegen_entries_on_save_and_export_commit() {
    use crate::archive::pack::save_mkui_archive_with_codegen;
    use crate::model::CodegenBundle;

    let dir = tempfile::tempdir().unwrap();
    let mkui_path = dir.path().join("with_codegen.mkui");

    let doc_v1 = sample_doc("V1");
    let mut bundle = CodegenBundle {
        profile_toml: "schema = 1\nmode = \"api\"\nprefix = \"mk_hud\"\n".to_string(),
        code_files: BTreeMap::new(),
        lib_overrides: BTreeMap::new(),
    };
    bundle.code_files.insert(
        "nodes.c".to_string(),
        "int32_t add_one(int32_t x) { return x + 1; }\n".to_string(),
    );
    bundle.lib_overrides.insert(
        "runtime.c.j2".to_string(),
        "/* custom runtime */\n".to_string(),
    );

    save_mkui_archive_with_codegen(&mkui_path, &doc_v1, None, Some(&bundle)).unwrap();
    let idx =
        commit_version_to_archive(&mkui_path, &doc_v1, "含代码生成配置", None, "Esuny").unwrap();
    let c1_id = idx.head_commit_id.unwrap();

    // 常规保存（不传 codegen）应原样保留 codegen/*
    let doc_v2 = sample_doc("V2");
    save_mkui_archive(&mkui_path, &doc_v2, None).unwrap();
    let opened = open_mkui_archive(&mkui_path).unwrap();
    assert_eq!(opened.codegen, Some(bundle.clone()));

    // 从历史快照导出也应保留当前工作区的 codegen/*
    let exported_path = dir.path().join("exported.mkui");
    export_commit_to_mkui(&mkui_path, &exported_path, &c1_id).unwrap();
    let exported = open_mkui_archive(&exported_path).unwrap();
    assert_eq!(exported.document, doc_v1);
    assert_eq!(exported.codegen, Some(bundle));
}

#[test]
fn byte_history_round_trip_preserves_workspace_codegen_and_detaches_export() {
    use crate::archive::pack::save_mkui_bytes;
    use crate::archive::unpack::{open_mkui_bytes, read_mkui_manifest_bytes};
    use crate::model::CodegenBundle;

    let name = "测试.mkui";
    let doc1 = sample_doc("V1");
    let doc2 = sample_doc("V2");
    let bundle = CodegenBundle {
        profile_toml: "schema = 1\n".into(),
        code_files: BTreeMap::from([("node.c".into(), "// 节点\n".into())]),
        lib_overrides: BTreeMap::from([("runtime.j2".into(), "// 模板\n".into())]),
    };
    let (saved, receipt) = save_mkui_bytes(None, name, &doc1, None, Some(&bundle)).unwrap();
    assert_eq!(receipt.archive_size_bytes, saved.len() as u64);
    assert_eq!(
        list_versions_in_bytes(&saved).unwrap(),
        VersionIndex::default()
    );
    let (first, first_index) =
        commit_version_to_bytes(&saved, &doc1, "", Some(" v1 ".into()), "").unwrap();
    let id1 = first_index.head_commit_id.as_deref().unwrap();
    let (second, second_index) =
        commit_version_to_bytes(&first, &doc2, "第二版", None, "Editor").unwrap();
    let id2 = second_index.head_commit_id.as_deref().unwrap();
    assert_eq!(second_index.commits.len(), 2);
    assert_eq!(second_index.commits[0], first_index.commits[0]);
    assert_eq!(second_index.commits[0].author, "Designer");
    assert_eq!(second_index.commits[0].message, "保存版本快照");
    assert_eq!(second_index.commits[0].version_tag.as_deref(), Some("v1"));
    assert_eq!(second_index.commits[1].parent_id.as_deref(), Some(id1));
    assert_eq!(load_commit_snapshot_bytes(&second, id1).unwrap(), doc1);
    assert_eq!(load_commit_snapshot_bytes(&second, id2).unwrap(), doc2);
    let opened = open_mkui_bytes(&second, name).unwrap();
    assert_eq!(opened.document, doc2);
    assert_eq!(opened.codegen.as_ref(), Some(&bundle));
    assert_eq!(opened.history, second_index);
    assert_eq!(list_versions_in_bytes(&second).unwrap(), second_index);
    let manifest = read_mkui_manifest_bytes(&second).unwrap();
    assert_eq!(manifest.head_commit_id.as_deref(), Some(id2));
    assert_eq!(manifest.commit_count, 2);

    // 在第二次提交后修改工作区代码配置，导出旧设计时应带上新配置。
    let mut updated_bundle = bundle;
    updated_bundle
        .code_files
        .insert("extra.c".into(), "// V2\n".into());
    let (working, _) =
        save_mkui_bytes(Some(&second), name, &doc2, None, Some(&updated_bundle)).unwrap();
    let exported = export_commit_to_bytes(&working, id1).unwrap();
    let detached = open_mkui_bytes(&exported, "detached.mkui").unwrap();
    assert_eq!(detached.document, doc1);
    assert_eq!(detached.codegen, Some(updated_bundle));
    assert_eq!(detached.manifest.commit_count, 1);
    assert_eq!(detached.history.head_commit_id.as_deref(), Some(id1));
    assert_eq!(detached.history.commits.len(), 1);
    assert_eq!(detached.history.commits[0].parent_id, None);
    assert_eq!(
        detached.history.commits[0].sha256,
        hex::encode(Sha256::digest(rmp_serde::to_vec_named(&doc1).unwrap()))
    );
    assert_eq!(load_commit_snapshot_bytes(&exported, id1).unwrap(), doc1);
    assert!(matches!(
        load_commit_snapshot_bytes(&exported, id2),
        Err(AppError::NotFound(_))
    ));

    // 磁盘与内存入口必须互读同一份归档。
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join(name);
    std::fs::write(&path, working).unwrap();
    assert_eq!(list_versions_in_archive(&path).unwrap(), second_index);
    let disk_index = commit_version_to_archive(&path, &doc1, "第三版", None, "Editor").unwrap();
    assert_eq!(
        list_versions_in_bytes(&std::fs::read(&path).unwrap()).unwrap(),
        disk_index
    );
}

#[test]
fn history_rejects_unsafe_archives_and_snapshot_names() {
    use crate::archive::pack::save_mkui_bytes;
    use std::io::Write;
    use zip::{ZipWriter, write::SimpleFileOptions};

    let doc = sample_doc("V1");
    let (saved, _) = save_mkui_bytes(None, "safe.mkui", &doc, None, None).unwrap();
    let (valid, index) = commit_version_to_bytes(&saved, &doc, "v1", None, "").unwrap();
    let id = index.head_commit_id.unwrap();
    for invalid_id in ["", "../outside", "/absolute", "nested/id", "C:evil"] {
        assert!(matches!(
            load_commit_snapshot_bytes(&valid, invalid_id),
            Err(AppError::SecurityViolation(_))
        ));
        assert!(matches!(
            export_commit_to_bytes(&valid, invalid_id),
            Err(AppError::SecurityViolation(_))
        ));
    }
    // 在一个本可正常读取的包中加入非法条目，确保拒绝原因确实是路径校验。
    let mut zip = ZipWriter::new_append(Cursor::new(valid)).unwrap();
    zip.start_file("../outside.txt", SimpleFileOptions::default())
        .unwrap();
    zip.write_all(b"invalid").unwrap();
    let unsafe_archive = zip.finish().unwrap().into_inner();
    assert!(matches!(
        list_versions_in_bytes(&unsafe_archive),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        load_commit_snapshot_bytes(&unsafe_archive, &id),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        commit_version_to_bytes(&unsafe_archive, &doc, "next", None, ""),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        export_commit_to_bytes(&unsafe_archive, &id),
        Err(AppError::SecurityViolation(_))
    ));
}

#[test]
fn history_rejects_oversized_codegen_entry_in_an_existing_archive() {
    use crate::archive::{MAX_CODEGEN_ENTRY_BYTES, pack::save_mkui_bytes};
    use std::io::Write;
    use zip::{ZipWriter, write::SimpleFileOptions};

    let doc = sample_doc("V1");
    let (bytes, _) = save_mkui_bytes(None, "size.mkui", &doc, None, None).unwrap();
    let (versioned, index) = commit_version_to_bytes(&bytes, &doc, "v1", None, "").unwrap();
    let id = index.head_commit_id.unwrap();
    let mut zip = ZipWriter::new_append(Cursor::new(versioned)).unwrap();
    zip.start_file("codegen/code/oversized.c", SimpleFileOptions::default())
        .unwrap();
    zip.write_all(&vec![b' '; MAX_CODEGEN_ENTRY_BYTES + 1])
        .unwrap();
    let bytes = zip.finish().unwrap().into_inner();
    assert!(matches!(
        list_versions_in_bytes(&bytes),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        load_commit_snapshot_bytes(&bytes, &id),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        commit_version_to_bytes(&bytes, &doc, "v2", None, ""),
        Err(AppError::SecurityViolation(_))
    ));
    assert!(matches!(
        export_commit_to_bytes(&bytes, &id),
        Err(AppError::SecurityViolation(_))
    ));
}
