import 'dart:io';

// 协议包的测试已锁定 analyzer；M4 的仓库白名单保留根依赖清单。
// ignore: depend_on_referenced_packages
import 'package:analyzer/dart/analysis/utilities.dart';
// ignore: depend_on_referenced_packages
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';

const _featureForbiddenPackages = {
  'window_manager',
  'file_selector',
  'shared_preferences',
  'flutter_rust_bridge',
  'lucide_icons_flutter',
  're_editor',
  're_highlight',
  'vyuh_node_flow',
};

final _lib = Directory('lib').absolute.uri;

/// 将相对路径和本包 URI 映射到同一个 lib 目录，再比较层级与功能目录。
String? _violation(String source, Uri target) {
  final from = source.split('/');
  final feature = from.first == 'features';
  if (target.scheme == 'package') {
    final parts = target.pathSegments;
    final package = parts.first;
    if (feature && _featureForbiddenPackages.contains(package)) {
      return '功能页面须经核心门面或设计系统访问 $package';
    }
    if (feature && package == 'mokairos_bridge') return '功能页面须经核心引擎网关';
    if (feature &&
        package == 'mokairos_ui' &&
        target.path != 'mokairos_ui/mokairos_ui.dart') {
      return '功能页面须使用设计系统公开入口';
    }
    if (package != 'mokairos') return null;
    target = _lib.resolve(parts.skip(1).join('/'));
  }

  final resolved = _lib.resolve(source).resolveUri(target);
  if (!resolved.isScheme('file') || !resolved.path.startsWith(_lib.path)) {
    return null;
  }
  final path = resolved.path.substring(_lib.path.length);
  final to = path.split('/');
  if (path == 'main.dart' &&
      const {'app', 'features', 'core'}.contains(from.first)) {
    return '应用入口只能装配下层';
  }
  if (from.first == 'core' && const {'features', 'app'}.contains(to.first)) {
    return '核心层不能依赖页面或外壳';
  }
  if (feature && to.first == 'app') return '功能页面不能依赖外壳';
  if (feature && to.first == 'features' && from[1] != to[1]) {
    return '不同功能须经核心层联动';
  }
  return null;
}

/// 逐个检查真实 import/export 的默认 URI 和所有条件分支，报告引用所在行。
Iterable<String> _violations(String path, String source) sync* {
  final parsed = parseString(content: source, path: 'lib/$path');
  for (final directive
      in parsed.unit.directives.whereType<NamespaceDirective>()) {
    for (final literal in [
      directive.uri,
      ...directive.configurations.map((branch) => branch.uri),
    ]) {
      final uri = Uri.parse(literal.stringValue!);
      final problem = _violation(path, uri);
      if (problem != null) {
        final line = parsed.lineInfo.getLocation(literal.offset).lineNumber;
        yield 'lib/$path:$line → $uri ($problem)';
      }
    }
  }
}

void main() {
  test('主应用所有 Dart 文件遵守分层边界', () {
    final files = Directory.fromUri(_lib)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files.map((file) => file.uri), contains(_lib.resolve('main.dart')));
    expect([
      for (final file in files)
        ..._violations(
          file.uri.path.substring(_lib.path.length),
          file.readAsStringSync(),
        ),
    ], isEmpty);
  });

  const page = 'features/launchpad/view.dart';
  test('允许同功能、向下依赖和合法条件分支，忽略注释与字符串', () {
    expect(
      _violations(page, '''
import /* 同功能 */ "./widgets/card.dart";
import '../../core/files/stub.dart'
  if (dart.library.io) 'package:mokairos/core/files/desktop.dart';
export 'package:mokairos/features/launchpad/dialog.dart';
export 'package:mokairos_ui/mokairos_ui.dart' show MkIcons;
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
/* export '../version_control/drawer.dart'; */
const example = "import 'package:file_selector/file_selector.dart';";
'''),
      isEmpty,
    );
    expect(
      _violations(
        'app/router/routes.dart',
        "import '../../features/launchpad/view.dart';",
      ),
      isEmpty,
    );
    expect(
      _violations(
        'core/storage/prefs.dart',
        "import 'package:shared_preferences/shared_preferences.dart';",
      ),
      isEmpty,
    );
    expect(
      _violations(
        'app/window/controller.dart',
        "import 'package:window_manager/window_manager.dart';",
      ),
      isEmpty,
    );
  });

  test('拦截跨功能、逆向引用和条件导出，指出每个违规分支', () {
    final errors = _violations(page, '''
import 'widgets/card.dart'
  if (dart.library.io) '../version_control/drawer.dart'
  if (dart.library.js_interop) 'package:mokairos/app/shell.dart';
export './widgets/../../version_control/model.dart';
''');
    expect(errors, [
      contains(':2 → ../version_control/drawer.dart'),
      contains(':3 → package:mokairos/app/shell.dart'),
      contains(':4 → '),
    ]);
    expect(
      _violations('core/state/project.dart', '''
export 'local.dart' if (dart.library.io) '../../app/router.dart';
import 'package:mokairos/features/launchpad/view.dart';
'''),
      [
        contains(':1 → ../../app/router.dart'),
        contains(':2 → package:mokairos/features/'),
      ],
    );
    expect(
      _violations('app/shell/title.dart', '''
import '../../main.dart'; export 'package:mokairos/main.dart';
'''),
      hasLength(2),
    );
  });

  test('功能页面的插件和第三方控件禁用清单逐项生效', () {
    // 期望值独立于规则表，漏掉任何一个任务书列出的包都会使测试失败。
    for (final package in [
      'window_manager',
      'file_selector',
      'shared_preferences',
      'flutter_rust_bridge',
      'lucide_icons_flutter',
      're_editor',
      're_highlight',
      'vyuh_node_flow',
    ]) {
      final uri = 'package:$package/api.dart';
      expect(
        _violations(page, """
import '$uri';
export 'local.dart' if (dart.library.io) '$uri';
"""),
        [contains(':1 → $uri'), contains(':2 → $uri')],
        reason: package,
      );
    }
    for (final uri in [
      'package:mokairos_bridge/mokairos_bridge.dart',
      'package:mokairos_ui/src/wrappers/mk_icons.dart',
    ]) {
      expect(_violations(page, "export '$uri';"), [contains(uri)]);
    }
  });
}
