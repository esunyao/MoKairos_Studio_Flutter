part of 'right_inspector.dart';

/// 预算与问题均取自同一画面的实时预检。
class _Overview extends ConsumerWidget {
  const _Overview();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(documentDiagnosticsProvider);
    final budget = report.budget;
    final ratio = budget.bandwidthRatioAt10Hz;
    final metrics = {
      '图元总数': '${budget.totalGraphics}',
      '普通图形包（7/5/2/1）': '${budget.graphicPacketCount}',
      '字符独占包（60 B）': '${budget.charPacketCount}',
      '全量单轮载荷': '${budget.fullRefreshBytes} B',
      '动态刷新上限': '~${budget.estimatedRefreshHz} Hz',
    };
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        const _Heading('画面概览'),
        MkSurfaceCard(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              const Text('串口分包预算 · 0x0301'),
              MkBadge(
                label: '${(100 * ratio).toStringAsFixed(1)}% @ 10Hz',
                tone: ratio > .85 ? MkBadgeTone.warn : MkBadgeTone.primary,
              ),
              for (final row in metrics.entries)
                Row(
                  children: [
                    Expanded(child: Text(row.key)),
                    Text(row.value, style: MkTypography.mono()),
                  ],
                ),
            ],
          ),
        ),
        _Heading('协议预检（${report.issues.length}）'),
        if (report.issues.isEmpty)
          const Align(
            alignment: Alignment.centerLeft,
            child: MkBadge(label: '协议预检通过', tone: MkBadgeTone.ok),
          ),
        for (final issue in report.issues)
          MkSurfaceCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MkBadge(
                  label: issue.severity == PreflightSeverity.error
                      ? '错误'
                      : '警告',
                  tone: issue.severity == PreflightSeverity.error
                      ? MkBadgeTone.error
                      : MkBadgeTone.warn,
                ),
                Text(issue.message),
                if (issue.detail != null) Text(issue.detail!),
                if (issue.graphicId != null)
                  TextButton(
                    onPressed: () => ref
                        .read(editorUiProvider.notifier)
                        .setSelectedIds([issue.graphicId!]),
                    child: const Text('定位图元'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
