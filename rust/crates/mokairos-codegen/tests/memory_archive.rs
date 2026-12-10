use std::collections::BTreeMap;
use std::fs;
use std::io::{Cursor, Write};

use mokairos_codegen::archive::MAX_CODEGEN_ENTRY_BYTES;
use mokairos_codegen::archive::pack::{
    atomic_write_bytes, read_preserved_entries_from_bytes, save_mkui_archive_with_codegen,
    save_mkui_bytes, write_zip_entries_to_vec,
};
use mokairos_codegen::archive::unpack::checked_archive;
use mokairos_codegen::archive::unpack::{
    open_mkui_archive, open_mkui_bytes, read_entry_bytes, read_mkui_manifest_bytes,
};
use mokairos_codegen::error::AppError;
use mokairos_codegen::generate::pack_generated_sources_zip;
use mokairos_codegen::model::{CodegenBundle, MkuiDocument, MkuiFrame};
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipArchive, ZipWriter};

fn document() -> MkuiDocument {
    MkuiDocument {
        schema_version: 1,
        project_id: "test-project".into(),
        name: "示例".into(),
        description: String::new(),
        robot_role: "infantry_3".into(),
        active_frame_id: "frame".into(),
        frames: vec![MkuiFrame {
            id: "frame".into(),
            name: "Frame".into(),
            groups: vec![],
            graphics: vec![],
        }],
        created_at: "2026-01-01T00:00:00Z".into(),
        updated_at: "2026-01-01T00:00:00Z".into(),
    }
}

// 使用普通 ZIP 写入器，避免被测写入校验先行拒绝测试数据。
fn external_zip(name: &str, content: &[u8]) -> Vec<u8> {
    let mut writer = ZipWriter::new(Cursor::new(Vec::new()));
    let options = SimpleFileOptions::default().compression_method(CompressionMethod::Deflated);
    if name.ends_with('/') {
        writer.add_directory(name, options).unwrap();
    } else {
        writer.start_file(name, options).unwrap();
        writer.write_all(content).unwrap();
    }
    writer.finish().unwrap().into_inner()
}

#[test]
fn resave_preserves_history_assets_and_codegen_across_desktop_and_memory() {
    let doc = document();
    let mut codegen = CodegenBundle::default();
    codegen
        .code_files
        .insert("nested/main.c".into(), "a\r\nb\rc\n".into());
    let extra = BTreeMap::from([
        ("assets/icon.bin".to_owned(), vec![0, 255]),
        ("history/commits/old.msgpack".to_owned(), vec![42]),
    ]);
    let seed = write_zip_entries_to_vec(&extra).unwrap();
    let (bytes, receipt) =
        save_mkui_bytes(Some(&seed), "目录/demo.mkui", &doc, None, Some(&codegen)).unwrap();
    assert_eq!(receipt.archive_size_bytes, bytes.len() as u64);
    assert_eq!(receipt.file_path, "目录/demo.mkui");
    assert_eq!(receipt.manifest, read_mkui_manifest_bytes(&bytes).unwrap());
    let temp = tempfile::tempdir().unwrap();
    let path = temp.path().join("demo.mkui");
    fs::write(&path, bytes).unwrap();
    save_mkui_archive_with_codegen(&path, &doc, None, None).unwrap();
    let opened = open_mkui_archive(&path).unwrap();
    assert_eq!(opened.document, doc);
    assert_eq!(
        opened.codegen.unwrap().code_files["nested/main.c"],
        "a\nb\nc\n"
    );
    let disk = fs::read(&path).unwrap();
    let (bytes, _) = save_mkui_bytes(Some(&disk), "resaved.mkui", &doc, None, None).unwrap();
    assert_eq!(
        open_mkui_bytes(&bytes, "resaved.mkui").unwrap().file_path,
        "resaved.mkui"
    );
    let preserved = read_preserved_entries_from_bytes(Some(&bytes)).unwrap();
    for (name, content) in extra {
        assert_eq!(preserved[&name], content);
    }
    assert_eq!(preserved["codegen/code/nested/main.c"], b"a\nb\nc\n");
    let (cleared, _) = save_mkui_bytes(
        Some(&bytes),
        "new.mkui",
        &doc,
        None,
        Some(&CodegenBundle::default()),
    )
    .unwrap();
    assert!(
        open_mkui_bytes(&cleared, "new.mkui")
            .unwrap()
            .codegen
            .is_none()
    );
}

#[test]
fn invalid_entries_are_rejected_before_preview_open_or_preservation() {
    for name in [
        "../entry",
        "../directory/",
        "/absolute",
        "D:/drive",
        "assets/../other",
    ] {
        let bytes = external_zip(name, b"");
        assert!(
            matches!(
                read_mkui_manifest_bytes(&bytes),
                Err(AppError::SecurityViolation(_))
            ),
            "{name}"
        );
        assert!(matches!(
            open_mkui_bytes(&bytes, "x"),
            Err(AppError::SecurityViolation(_))
        ));
        assert!(matches!(
            read_preserved_entries_from_bytes(Some(&bytes)),
            Err(AppError::SecurityViolation(_))
        ));
    }
    let mut bundle = CodegenBundle::default();
    bundle
        .code_files
        .insert("/absolute.c".into(), String::new());
    assert!(matches!(
        save_mkui_bytes(None, "x", &document(), None, Some(&bundle)),
        Err(AppError::SecurityViolation(_))
    ));
}

#[test]
fn codegen_limit_applies_to_existing_and_new_entries() {
    let name = "codegen/code/source.c";
    let at_limit = vec![b'x'; MAX_CODEGEN_ENTRY_BYTES];
    let bytes = external_zip(name, &at_limit);
    assert_eq!(
        read_preserved_entries_from_bytes(Some(&bytes)).unwrap()[name],
        at_limit
    );
    let oversized = vec![b'x'; MAX_CODEGEN_ENTRY_BYTES + 1];
    let bytes = external_zip(name, &oversized);
    assert!(matches!(
        read_preserved_entries_from_bytes(Some(&bytes)),
        Err(AppError::SecurityViolation(_))
    ));
    let entries = BTreeMap::from([(name.to_string(), oversized)]);
    assert!(matches!(
        write_zip_entries_to_vec(&entries),
        Err(AppError::SecurityViolation(_))
    ));
}

#[test]
fn general_limit_applies_before_writing_or_reading_an_asset() {
    let limit = 50 * 1024 * 1024;
    let entries = BTreeMap::from([("assets/big".into(), vec![0; limit + 1])]);
    assert!(matches!(
        write_zip_entries_to_vec(&entries),
        Err(AppError::SecurityViolation(_))
    ));
    let bytes = external_zip("assets/big", &entries["assets/big"]);
    assert!(matches!(
        read_preserved_entries_from_bytes(Some(&bytes)),
        Err(AppError::SecurityViolation(_))
    ));
}

#[test]
fn failed_save_keeps_original_and_atomic_replace_cleans_up() {
    let dir = tempfile::tempdir().unwrap();
    let dest = dir.path().join("project.mkui");
    let original = external_zip("../unsafe", b"");
    fs::write(&dest, &original).unwrap();
    assert!(save_mkui_archive_with_codegen(&dest, &document(), None, None).is_err());
    assert_eq!(fs::read(&dest).unwrap(), original);
    let directory_target = dir.path().join("directory");
    fs::create_dir(&directory_target).unwrap();
    assert!(atomic_write_bytes(&directory_target, b"x").is_err());
    assert!(directory_target.is_dir());
    assert_eq!(fs::read_dir(dir.path()).unwrap().count(), 2);
}

#[test]
fn source_zip_lists_exact_deflated_files_and_uses_custom_template() {
    let doc = document();
    let mut bundle = CodegenBundle::default();
    bundle.lib_overrides.insert(
        "custom_scaffold.c.j2".into(),
        "/* {{ prefix }} */\r\n/* custom */".into(),
    );
    for custom in [false, true] {
        let (bytes, paths, diagnostics) =
            pack_generated_sources_zip(&doc, &bundle, custom, Some("example.mkui")).unwrap();
        assert!(diagnostics.iter().all(|d| !d.is_error()));
        let mut archive = ZipArchive::new(Cursor::new(bytes)).unwrap();
        assert_eq!(paths.len(), archive.len());
        assert!(paths.iter().any(|p| p == "generated/mk_hud_gen.c"));
        assert_eq!(paths.iter().any(|p| p == "custom/mk_hud_custom.c"), custom);
        for path in paths {
            assert_eq!(
                archive.by_name(&path).unwrap().compression(),
                CompressionMethod::Deflated
            );
            let data = read_entry_bytes(&mut archive, &path).unwrap();
            assert!(data.ends_with(b"\n"));
            assert!(!data.contains(&b'\r'));
            if path.starts_with("custom/") {
                assert_eq!(data, b"/* mk_hud */\n/* custom */\n");
            }
        }
    }
}

#[test]
fn checked_archive_accepts_safe_explicit_directories() {
    let valid = external_zip("history/commits/", b"");
    assert_eq!(checked_archive(Cursor::new(valid)).unwrap().len(), 1);
    let unsafe_dir = external_zip("assets/../", b"");
    assert!(matches!(
        checked_archive(Cursor::new(unsafe_dir)),
        Err(AppError::SecurityViolation(_))
    ));
}

#[test]
fn source_zip_refuses_invalid_inputs_and_error_diagnostics() {
    let mut codegen = CodegenBundle::default();
    codegen
        .lib_overrides
        .insert("../template".into(), String::new());
    assert!(matches!(
        pack_generated_sources_zip(&document(), &codegen, false, None),
        Err(AppError::SecurityViolation(_))
    ));
    codegen.lib_overrides.clear();
    codegen
        .code_files
        .insert("source.c".into(), "x".repeat(MAX_CODEGEN_ENTRY_BYTES + 1));
    assert!(matches!(
        pack_generated_sources_zip(&document(), &codegen, false, None),
        Err(AppError::SecurityViolation(_))
    ));
    let mut doc = document();
    doc.frames[0].name.clear();
    assert!(matches!(
        pack_generated_sources_zip(&doc, &CodegenBundle::default(), false, None),
        Err(AppError::Codegen(_))
    ));
}
