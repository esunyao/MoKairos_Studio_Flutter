import 'generated/frb_generated.dart';

/// 加载相对于页面基址的 pkg/mokairos_frb.js 及其 WASM 模块。
Future<void> initialize() => RustLib.init();
