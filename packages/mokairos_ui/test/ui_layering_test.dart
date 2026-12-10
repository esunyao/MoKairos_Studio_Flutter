import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _allowed = {
  'flutter',
  'material_ui',
  'mokairos_ui',
  'mokairos_protocol',
  'lucide_icons_flutter',
  're_editor',
  're_highlight',
  'vyuh_node_flow',
};
const _internal = {
  'material_ui',
  'lucide_icons_flutter',
  're_editor',
  're_highlight',
  'vyuh_node_flow',
};

/// 检查完整指令，包括条件导入的备选 URI。
Iterable<String> _violations(String path, String source) sync* {
  final directives = RegExp(
    r'''^\s*(import|export)\s+([^;]+);''',
    multiLine: true,
  );
  final uris = RegExp(r'''['"]([^'"]+)['"]''');
  final base = Uri.parse('file:///ui/lib/').resolve(path);
  for (final directive in directives.allMatches(source)) {
    for (final match in uris.allMatches(directive[2]!)) {
      final target = Uri.parse(match[1]!);
      if (target.scheme == 'dart') continue;
      if (target.scheme != 'package') {
        if (target.hasScheme ||
            !base.resolveUri(target).path.startsWith('/ui/lib/')) {
          yield '$path → $target';
        }
        continue;
      }
      final package = target.pathSegments.first;
      if (!_allowed.contains(package) ||
          (directive[1] == 'export' && _internal.contains(package)) ||
          (package == 'mokairos_protocol' &&
              !path.startsWith('src/protocol/'))) {
        yield '$path → $target';
      }
    }
  }
}

Set<String> _dependencies(String yaml) {
  final section = RegExp(
    r'^dependencies:[ \t]*\r?\n((?:[ \t]+[^\n]*\n|\r?\n)*)',
    multiLine: true,
  ).firstMatch(yaml)!;
  return RegExp(
    r'^  ([a-zA-Z_0-9]+):',
    multiLine: true,
  ).allMatches(section[1]!).map((m) => m[1]!).toSet();
}

void main() {
  test('生产源码与清单仅访问获准依赖，协议读取集中于专属控件', () {
    final workspace = Directory('packages/mokairos_ui');
    final root = workspace.existsSync() ? workspace : Directory.current;
    final lib = Directory.fromUri(root.uri.resolve('lib/'));
    final errors = [
      for (final file in lib.listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart'))
          ..._violations(
            file.uri.path.substring(lib.uri.path.length),
            file.readAsStringSync(),
          ),
    ];
    expect(errors, isEmpty);
    final dependencies = _dependencies(
      File.fromUri(root.uri.resolve('pubspec.yaml')).readAsStringSync(),
    );
    expect(dependencies, _allowed.difference({'mokairos_ui'}));
  });

  test('守卫覆盖条件导入、第三方转导出、未批准依赖以及允许的内部引用', () {
    for (final package in [
      'riverpod',
      'flutter_riverpod',
      'mokairos',
      'mokairos_bridge',
      'flutter_rust_bridge',
      'window_manager',
      'shared_preferences',
      'file_selector',
      'liquid_glass_easy',
    ]) {
      expect(
        _violations(
          'src/x.dart',
          "import 'dart:io' if (dart.library.js_interop) 'package:$package/x.dart';",
        ),
        isNotEmpty,
      );
    }
    for (final package in _internal) {
      expect(
        _violations(
          'mokairos_ui.dart',
          "export 'package:$package/x.dart' show SomeType;",
        ),
        isNotEmpty,
      );
      expect(
        _violations('src/wrappers/x.dart', "import 'package:$package/x.dart';"),
        isEmpty,
      );
    }
    expect(
      _violations('src/wrappers/a.dart', "import '../../../../lib/main.dart';"),
      isNotEmpty,
    );
    expect(
      _violations('src/controls/a.dart', "import '../theme/mk_theme.dart';"),
      isEmpty,
    );
    const protocol =
        "import 'package:mokairos_protocol/mokairos_protocol.dart';";
    expect(_violations('src/protocol/color.dart', protocol), isEmpty);
    expect(_violations('src/gallery/gallery.dart', protocol), isNotEmpty);
    expect(
      _dependencies('''dependencies:
  flutter:
    sdk: flutter
  riverpod: any
dev_dependencies:
  test: any
'''),
      {'flutter', 'riverpod'},
    );
  });
}
