part of 'simulator_view.dart';

/// 表格按最新帧在前排列，横向滚动时各列标题与数据保持对齐。
class PacketLogDrawer extends ConsumerStatefulWidget {
  const PacketLogDrawer({super.key});

  @override
  ConsumerState<PacketLogDrawer> createState() => _PacketLogDrawerState();
}

class _PacketLogDrawerState extends ConsumerState<PacketLogDrawer> {
  EncodedProtocolPacket? selected;

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(simulatorProvider.select((s) => s.packetLogs));
    final packet = logs.contains(selected) ? selected : null;
    return Material(
      color: SurfaceLevel.card.colorOf(context.colorScheme),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '0x0301 协议帧日志与 CRC16 检视',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                MkBadge(label: '${logs.length} / $maxPacketLogs'),
                MkButton(
                  label: '清空',
                  size: MkButtonSize.sm,
                  variant: MkButtonVariant.ghost,
                  onPressed: logs.isEmpty
                      ? null
                      : () {
                          setState(() => selected = null);
                          ref
                              .read(simulatorProvider.notifier)
                              .clearPacketLogs();
                        },
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, size) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: math.max(730, size.maxWidth),
                        child: Column(
                          children: [
                            const _LogRow(),
                            Expanded(
                              child: ListView.builder(
                                primary: false,
                                itemCount: logs.length,
                                itemBuilder: (context, index) {
                                  final row = logs[index];
                                  return Material(
                                    color: identical(row, packet)
                                        ? context.colorScheme.primaryContainer
                                        : Colors.transparent,
                                    child: InkWell(
                                      key: ValueKey(row.id),
                                      onTap: () =>
                                          setState(() => selected = row),
                                      child: _LogRow(packet: row),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (packet != null)
                  SizedBox(
                    width: 288,
                    child: ColoredBox(
                      color: SurfaceLevel.block.colorOf(context.colorScheme),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Expanded(child: Text('原始帧字节')),
                                MkIconButton(
                                  icon: Icons.close,
                                  tooltip: '关闭字节检视',
                                  onPressed: () =>
                                      setState(() => selected = null),
                                ),
                              ],
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                child: SelectableText(
                                  formatHexBytes(packet.rawBytes),
                                  style: MkTypography.mono(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({this.packet});
  final EncodedProtocolPacket? packet;

  @override
  Widget build(BuildContext context) {
    final p = packet;
    Widget cell(double width, String text) => SizedBox(
      width: width,
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
    Widget badge(double width, String label, MkBadgeTone tone) => SizedBox(
      width: width,
      child: Align(
        alignment: Alignment.centerLeft,
        child: MkBadge(label: label, tone: tone),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: DefaultTextStyle(
        style: MkTypography.mono(color: context.colorScheme.onSurface),
        child: Row(
          children: [
            cell(100, p?.timestamp ?? 'Time'),
            if (p == null)
              cell(44, 'Dir')
            else
              badge(
                44,
                p.direction,
                p.direction == 'RX' ? MkBadgeTone.ok : MkBadgeTone.primary,
              ),
            cell(
              145,
              p == null
                  ? 'Cmd / Sub'
                  : '${_hex(p.cmdId)} / ${_hex(p.subCmdId)}',
            ),
            cell(
              135,
              p == null
                  ? 'Sender → Client'
                  : '${p.senderId} → ${_hex(p.receiverId)}',
            ),
            cell(70, p == null ? 'Size (B)' : '${p.totalBytes}'),
            if (p == null)
              cell(44, 'CRC')
            else
              badge(
                44,
                p.crcValid ? 'OK' : 'ERR',
                p.crcValid ? MkBadgeTone.ok : MkBadgeTone.error,
              ),
            Expanded(
              child: Text(
                p?.summary ?? '摘要',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
