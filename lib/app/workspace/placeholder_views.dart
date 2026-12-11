import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/codegen_provider.dart';

class CodegenPlaceholderView extends ConsumerStatefulWidget {
  const CodegenPlaceholderView({super.key});
  @override
  ConsumerState<CodegenPlaceholderView> createState() =>
      _CodegenPlaceholderState();
}

class _CodegenPlaceholderState extends ConsumerState<CodegenPlaceholderView> {
  late Future<void> metadata;
  @override
  void initState() {
    super.initState();
    metadata = ref.read(codegenProvider.notifier).bootstrapMetadata();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(codegenProvider);
    return _WorkspaceSection(
      title: '代码生成',
      caption: '代码与节点编辑器将在 M6 接入',
      children: [
        Text('Profile  ${state.profile.mode.name} · ${state.profile.prefix}'),
        Text('基底  ${state.profile.base}'),
        Text('Rust 内置预设', style: Theme.of(context).textTheme.titleMedium),
        FutureBuilder<void>(
          future: metadata,
          builder: (context, value) {
            if (value.hasError) {
              return Wrap(
                children: [
                  Text('读取预设失败：${value.error}'),
                  MkButton(
                    label: '重试',
                    onPressed: () => setState(
                      () => metadata = ref
                          .read(codegenProvider.notifier)
                          .bootstrapMetadata(),
                    ),
                  ),
                ],
              );
            }
            if (value.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in state.builtinPresets)
                  MkBadge(label: preset.id),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WorkspaceSection extends StatelessWidget {
  const _WorkspaceSection({
    required this.title,
    required this.caption,
    required this.children,
  });
  final String title, caption;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      Text(caption, style: TextStyle(color: context.mkTokens.textMuted)),
      const SizedBox(height: 24),
      MkSurfaceCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(height: 14),
              child,
            ],
          ],
        ),
      ),
    ],
  );
}
