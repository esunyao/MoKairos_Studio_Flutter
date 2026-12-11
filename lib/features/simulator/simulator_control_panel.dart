part of 'simulator_view.dart';

/// 实体侧栏仅控制本地编码会话，角色选择沿用工程元数据。
class SimulatorControlPanel extends ConsumerWidget {
  const SimulatorControlPanel({
    super.key,
    required this.frame,
    required this.role,
    required this.team,
    required this.onOverride,
    required this.onBurst,
  });
  final MkuiFrame frame;
  final RobotRole2027 role;
  final TeamSide team;
  final void Function(String, TelemetryOverride) onOverride;
  final VoidCallback onBurst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sim = ref.watch(simulatorProvider);
    final actions = ref.read(simulatorProvider.notifier);
    final ids = deriveRobotAndClientIds(role, team);
    final budget = ref.watch(
      documentDiagnosticsProvider.select((s) => s.budget),
    );
    final bytes = budget.dynamicRefreshBytes > 0
        ? budget.dynamicRefreshBytes
        : budget.fullRefreshBytes;
    final rate = bytes * sim.refreshHz;
    final ratio = rate / ids.bandwidthLimit;
    final graphics = frame.graphics.where((g) => g.dynamic).toList();
    return Material(
      color: SurfaceLevel.card.colorOf(context.colorScheme),
      child: SurfaceScope(
        level: SurfaceLevel.card,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Text('模拟器控制台', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  MkSegmentedControl<SimulatorMode>(
                    value: sim.mode,
                    options: const {
                      SimulatorMode.localMock: '本地模拟',
                      SimulatorMode.fromRobot: '机器人上行',
                      SimulatorMode.toReferee: '下发裁判',
                    },
                    onChanged: actions.setMode,
                  ),
                  if (sim.mode != SimulatorMode.localMock) ...[
                    const SizedBox(height: 8),
                    const MkSurfaceCard(
                      padding: EdgeInsets.all(10),
                      child: Text('物理串口联调占位说明\n当前仅在本地推导身份并编码比赛图形帧。真实串口收发待接入。'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  MkSurfaceCard(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: Text('2027 链路身份')),
                            MkTeamToggle(
                              team: team,
                              onChanged: ref
                                  .read(editorUiProvider.notifier)
                                  .setPreviewTeam,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        MkSelect<RobotRole2027>(
                          value: role,
                          options: {
                            for (final r in robotRoles2027) r.role: r.label,
                          },
                          onChanged: (r) => ref
                              .read(documentProvider.notifier)
                              .updateMeta(robotRole: r),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '发送 ${ids.robotId} → ${_clientLabel(role, ids.clientId, prefix: '接收 ')}',
                        ),
                        if (role == RobotRole2027.custom)
                          Text('本地默认模拟接收地址 ${_hex(ids.clientId ?? 0)}'),
                        Text('上限 ${ids.bandwidthLimit} B/s'),
                        const Divider(),
                        Text('模拟频率 ${sim.refreshHz} Hz'),
                        MkSlider(
                          min: 1,
                          max: 30,
                          divisions: 29,
                          value: sim.refreshHz.toDouble(),
                          onChanged: (v) => actions.setRefreshHz(v.round()),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: MkBadge(
                            label:
                                '预计 $rate B/s · ${(ratio * 100).toStringAsFixed(1)}%',
                            tone: ratio > .85
                                ? MkBadgeTone.warn
                                : MkBadgeTone.neutral,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: Text('动态变量遥测 (${graphics.length})')),
                      MkButton(
                        label: '重置',
                        size: MkButtonSize.sm,
                        variant: MkButtonVariant.ghost,
                        onPressed: sim.overrides.isEmpty
                            ? null
                            : actions.resetOverrides,
                      ),
                    ],
                  ),
                  if (graphics.isEmpty) const Text('当前画面没有动态图元，可在编辑器中开启动态刷新。'),
                  for (final g in graphics)
                    Padding(
                      key: ValueKey(g.id),
                      padding: const EdgeInsets.only(bottom: 6),
                      child: _TelemetryControl(
                        graphic: g,
                        patch: sim.overrides[g.id],
                        onChanged: (p) => onOverride(g.id, p),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: MkButton(
                      label: sim.running ? '暂停监听' : '启动监听',
                      variant: MkButtonVariant.secondary,
                      onPressed: () => actions.setRunning(!sim.running),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: MkButton(label: '发送整帧突发', onPressed: onBurst),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
