import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 向导先返回用户选择，再由大厅在自己的路由上下文执行工程切换。
sealed class NewProjectChoice {
  const NewProjectChoice();
}

class CreateProjectChoice extends NewProjectChoice {
  const CreateProjectChoice(this.template, this.name, this.role);
  final StarterTemplateId template;
  final String name;
  final RobotRole2027 role;
}

class ImportProjectChoice extends NewProjectChoice {
  const ImportProjectChoice();
}

Future<NewProjectChoice?> showNewProjectDialog(
  BuildContext context, {
  StarterTemplateId initialTemplate = StarterTemplateId.blank,
}) => showMkDialog<NewProjectChoice>(
  context,
  builder: (_) => NewProjectDialog(initialTemplate: initialTemplate),
);

/// 工程名与角色可以自定义。切换模板时采用目录中的推荐角色。
class NewProjectDialog extends StatefulWidget {
  const NewProjectDialog({
    super.key,
    this.initialTemplate = StarterTemplateId.blank,
  });
  final StarterTemplateId initialTemplate;

  @override
  State<NewProjectDialog> createState() => _NewProjectDialogState();
}

class _NewProjectDialogState extends State<NewProjectDialog> {
  late var template = starterTemplates.firstWhere(
    (item) => item.id == widget.initialTemplate,
  );
  late var role = template.recommendedRole;
  late final name = TextEditingController(text: template.name);

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void select(StarterTemplateMeta next) => setState(() {
    if (name.text == template.name) name.text = next.name;
    template = next;
    role = next.recommendedRole;
  });

  @override
  Widget build(BuildContext context) => MkDialogFrame(
    title: '新建 1920×1080 HUD 工程',
    maxWidth: 560,
    actions: [
      MkButton(
        label: '取消',
        variant: MkButtonVariant.ghost,
        onPressed: () => Navigator.pop(context),
      ),
      MkButton(
        label: '创建并进入画布',
        onPressed: () => Navigator.of(context).pop(
          CreateProjectChoice(
            template.id,
            name.text.trim().isEmpty ? '未命名 HUD 工程' : name.text.trim(),
            role,
          ),
        ),
      ),
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: '工程名称'),
        ),
        const SizedBox(height: 16),
        const Text('目标角色'),
        const SizedBox(height: 6),
        MkSelect<RobotRole2027>(
          value: role,
          options: {for (final meta in robotRoles2027) meta.role: meta.label},
          onChanged: (value) => setState(() => role = value),
        ),
        const SizedBox(height: 16),
        const Text('起始模板'),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, bounds) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in starterTemplates)
                SizedBox(
                  width: (bounds.maxWidth - 8) / 2,
                  child: Semantics(
                    selected: template.id == item.id,
                    button: true,
                    child: MkSurfaceCard(
                      child: InkWell(
                        onTap: () => select(item),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  if (item.id == template.id)
                                    Icon(
                                      MkIcons.check,
                                      size: 16,
                                      color: context.colorScheme.primary,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(item.subtitle),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const ImportProjectChoice()),
            child: const Text('改为导入 .rmui 文件…'),
          ),
        ),
      ],
    ),
  );
}
