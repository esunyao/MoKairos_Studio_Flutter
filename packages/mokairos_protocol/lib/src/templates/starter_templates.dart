import '../protocol/constants.dart';
import '../protocol/models.dart';
import '../protocol/naming.dart';

/// 可离线创建的通用遥测画布。
enum StarterTemplateId { blank, batteryGauge, attitudeDisplay, linkStatus }

/// 模板目录中的显示名称、用途和推荐角色。
final class StarterTemplateMeta {
  const StarterTemplateMeta(
    this.id,
    this.name,
    this.subtitle, {
    this.recommendedRole = RobotRole2027.custom,
  });

  final StarterTemplateId id;
  final String name;
  final String subtitle;
  final RobotRole2027 recommendedRole;
}

const starterTemplates = [
  StarterTemplateMeta(StarterTemplateId.blank, '空白画布', '默认分组与空白画面'),
  StarterTemplateMeta(StarterTemplateId.batteryGauge, '电池仪表', '电池电量百分比'),
  StarterTemplateMeta(StarterTemplateId.attitudeDisplay, '姿态显示', '底盘横滚角与俯仰角'),
  StarterTemplateMeta(StarterTemplateId.linkStatus, '链路状态', '连接状态与往返时延'),
];

/// 每次创建分配独立 ID；固定的变量名供数据源绑定。
MkuiDocument createDocumentFromTemplate(
  StarterTemplateId id, {
  String? projectName,
  RobotRole2027 robotRole = RobotRole2027.custom,
}) {
  final meta = starterTemplates.firstWhere((entry) => entry.id == id);
  final frameId = createStableId('frm');
  final groupId = createStableId('grp');
  final now = DateTime.now().toUtc().toIso8601String();

  TextGraphic label(
    String name,
    String shortName,
    String text,
    int y, {
    String? key,
  }) => TextGraphic(
    id: createStableId('g'),
    groupId: groupId,
    figureName: shortName,
    displayName: name,
    layer: 1,
    color: 8,
    lineWidth: 2,
    visible: true,
    locked: false,
    dynamic: key != null,
    varKey: key,
    x: 120,
    y: y,
    fontSize: 24,
    text: text,
  );
  FloatGraphic reading(String name, String shortName, String key, int y) =>
      FloatGraphic(
        id: createStableId('g'),
        groupId: groupId,
        figureName: shortName,
        displayName: name,
        layer: 1,
        color: 2,
        lineWidth: 2,
        visible: true,
        locked: false,
        dynamic: true,
        varKey: key,
        x: 420,
        y: y,
        fontSize: 24,
        value: 0,
      );
  final graphics = <MkuiGraphic>[
    ...switch (id) {
      StarterTemplateId.blank => <MkuiGraphic>[],
      StarterTemplateId.batteryGauge => [
        label('电量标签', 'b01', '电量 (%)', 900),
        reading('电量百分比', 'b02', 'battery.percent', 900),
      ],
      StarterTemplateId.attitudeDisplay => [
        label('横滚标签', 'a01', '横滚 (deg)', 900),
        reading('横滚角', 'a02', 'attitude.roll', 900),
        label('俯仰标签', 'a03', '俯仰 (deg)', 830),
        reading('俯仰角', 'a04', 'attitude.pitch', 830),
      ],
      StarterTemplateId.linkStatus => [
        label('链路状态', 'l01', '等待连接', 900, key: 'link.status'),
        label('时延标签', 'l02', '时延 (ms)', 830),
        reading('往返时延', 'l03', 'link.latency', 830),
      ],
    },
  ];
  return MkuiDocument(
    schemaVersion: 1,
    projectId: createStableId('prj'),
    name: projectName ?? meta.name,
    description: meta.subtitle,
    robotRole: robotRole,
    activeFrameId: frameId,
    createdAt: now,
    updatedAt: now,
    frames: [
      MkuiFrame(
        id: frameId,
        name: 'Main_HUD',
        graphics: graphics,
        groups: [
          MkuiGroup(
            id: groupId,
            name: 'Default',
            visible: true,
            locked: false,
            collapsed: false,
          ),
        ],
      ),
    ],
  );
}
