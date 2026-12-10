import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;

import 'generated/frb_generated.dart';

/// 优先加载实际打包的动态库，也支持在仓库根或包目录运行 Dart 测试。
Future<void> initialize() async {
  final (name, relativePath) = switch (Platform.operatingSystem) {
    'windows' => ('mokairos_frb.dll', 'mokairos_frb.dll'),
    'linux' => ('libmokairos_frb.so', 'lib/libmokairos_frb.so'),
    'macos' => ('libmokairos_frb.dylib', '../Frameworks/libmokairos_frb.dylib'),
    final os => throw UnsupportedError('未支持的 Rust 动态库平台 $os'),
  };
  final binaryDirectory = File(Platform.resolvedExecutable).parent;
  final override =
      Platform.environment['FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR'];
  final locations = [
    if (override != null) File('$override/$name'),
    File('${binaryDirectory.path}/$relativePath'),
    for (final root in [Directory.current, Directory.current.parent.parent])
      if (File('${root.path}/rust/crates/mokairos-frb/Cargo.toml').existsSync())
        for (final profile in ['debug', 'release'])
          File('${root.path}/target/$profile/$name'),
  ];
  for (final file in locations) {
    if (file.existsSync()) {
      await RustLib.init(
        externalLibrary: ExternalLibrary.open(file.absolute.path),
      );
      return;
    }
  }
  await RustLib.init();
}
