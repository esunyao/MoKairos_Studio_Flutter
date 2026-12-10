import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_bridge/mokairos_bridge.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:window_manager/window_manager.dart';

const _uiGallery = bool.fromEnvironment('MOKAIROS_UI_GALLERY');
const _smoke = bool.fromEnvironment('MOKAIROS_DEPS_SMOKE');

/// 探针启动时初始化桌面窗口插件；默认启动页无需访问原生窗口。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? engineReport;
  if (_smoke) {
    await _probeDependencies();
    engineReport = await _probeEngine();
    debugPrint(engineReport);
  }
  runApp(MyApp(engineReport: engineReport));
}

/// 走一遍平台插件与基础库的公开接口，保留正常启动路径的最小开销。
Future<void> _probeDependencies() async {
  const fileType = XTypeGroup(label: 'MoKairos', extensions: ['mkui']);
  final container = ProviderContainer();
  try {
    final extension = container.read(
      Provider((_) => fileType.extensions?.firstOrNull),
    );
    final filename = path.setExtension(const Uuid().v4(), '.$extension');
    final route = GoRoute(path: '/', builder: (_, _) => const MyApp());
    final preference = await SharedPreferencesAsync().getBool(
      'mokairos.m0.probe',
    );
    final bridgeValue = await probeBridgeInt64();
    debugPrint('M0 probe: ${route.path} $filename $preference $bridgeValue');
    probeDesktopWindow(() => WindowManager.instance.getCurrent()?.title);
  } finally {
    container.dispose();
  }
}

/// 通过与业务相同的桥接入口运行预检，报告可由桌面窗口和网页直接读取。
Future<String> _probeEngine() async {
  await MokairosBridge.ensureInitialized();
  final health = await MokairosBridge.bridgeHealthCheck();
  final presets = await MokairosBridge.codegenLoadPresets();
  final report = await MokairosBridge.protocolPreflight(
    documentJson: jsonEncode({
      'schemaVersion': 1,
      'projectId': 'm1-smoke',
      'name': 'Smoke',
      'description': '',
      'robotRole': 'infantry_3',
      'activeFrameId': 'status',
      'frames': [
        {'id': 'status', 'name': 'Status', 'groups': [], 'graphics': []},
      ],
      'createdAt': '',
      'updatedAt': '',
    }),
  );
  final ids = (jsonDecode(presets) as List)
      .map((entry) => (entry as Map)['id'])
      .join(', ');
  final passed = (jsonDecode(report) as Map)['passed'];
  return 'M1 Rust: engineVersion=${health.engineVersion} '
      'schemaVersion=${health.schemaVersion} targetOs=${health.targetOs} '
      'isWasm=${health.isWasm} presets=[$ids] preflight=$passed';
}

/// Web 没有原生窗口。延迟读取以确保 Web 不会初始化桌面 FFI。
void probeDesktopWindow(String? Function() readTitle) {
  if (!kIsWeb) {
    debugPrint('M0 window: ${readTitle()}');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.engineReport, this.uiGallery = _uiGallery});

  final bool uiGallery;

  final String? engineReport;

  @override
  Widget build(BuildContext context) {
    if (uiGallery && !_smoke && engineReport == null) {
      return const MkDesignSystemGallery();
    }
    return MaterialApp(
      title: 'MoKairos Studio',
      theme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF00D4FF),
      ),
      home: Scaffold(
        body: engineReport != null
            ? Column(
                children: [
                  SelectableText(engineReport!),
                  const Expanded(child: MkDependencySmokePanel()),
                ],
              )
            : const Center(
                child: Text(
                  'MoKairos Studio · M0\n$rmCanvasWidth × $rmCanvasHeight',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontSize: 24),
                ),
              ),
      ),
    );
  }
}
