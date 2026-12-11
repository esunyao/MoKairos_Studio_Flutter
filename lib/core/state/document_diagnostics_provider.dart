import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

import 'document_provider.dart';

/// 同一活动画面的分包预算与预检结果，供检查器和模拟器共享。
@immutable
final class DocumentDiagnostics {
  DocumentDiagnostics({
    required this.activeFrame,
    required this.budget,
    required List<PreflightIssue> issues,
    required this.errorCount,
    required this.warningCount,
  }) : issues = List.unmodifiable(issues);

  final MkuiFrame activeFrame;
  final PacketBudgetReport budget;
  final List<PreflightIssue> issues;
  final int errorCount;
  final int warningCount;
}

final documentDiagnosticsProvider = Provider<DocumentDiagnostics>((ref) {
  final doc = ref.watch(documentProvider.select((s) => s.doc));
  final frame =
      doc.frames.where((f) => f.id == doc.activeFrameId).firstOrNull ??
      doc.frames.firstOrNull ??
      (throw StateError('当前文档没有画面'));
  final issues = preflightFrame(frame, doc.robotRole);
  return DocumentDiagnostics(
    activeFrame: frame,
    budget: calculatePacketBudget(frame, doc.robotRole),
    issues: issues,
    errorCount: issues
        .where((i) => i.severity == PreflightSeverity.error)
        .length,
    warningCount: issues
        .where((i) => i.severity == PreflightSeverity.warn)
        .length,
  );
});
