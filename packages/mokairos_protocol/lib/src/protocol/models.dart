import 'constants.dart';

part 'graphic_models.dart';
part 'archive_models.dart';
part 'report_models.dart';

const _absent = Object();

/// 按 JSON 结构比较值，列表有序，映射忽略键的插入顺序。
abstract base class _Model {
  const _Model();
  Map<String, dynamic> toJson();
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _Model &&
          runtimeType == other.runtimeType &&
          _equalJson(toJson(), other.toJson());
  @override
  int get hashCode => Object.hash(runtimeType, _hashJson(toJson()));
}

bool _equalJson(Object? left, Object? right) {
  if (identical(left, right)) return true;
  if (left is List && right is List) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (!_equalJson(left[i], right[i])) return false;
    }
    return true;
  }
  if (left is Map && right is Map) {
    return left.length == right.length &&
        left.keys.every(
          (key) => right.containsKey(key) && _equalJson(left[key], right[key]),
        );
  }
  return left == right;
}

int _hashJson(Object? value) {
  if (value is List) return Object.hashAll(value.map(_hashJson));
  if (value is Map) {
    return Object.hashAllUnordered(
      value.entries.map(
        (entry) => Object.hash(entry.key, _hashJson(entry.value)),
      ),
    );
  }
  return value.hashCode;
}

/// 图元分组及编辑器折叠、锁定状态。
final class MkuiGroup extends _Model {
  const MkuiGroup({
    required this.id,
    required this.name,
    this.visible = true,
    this.locked = false,
    this.collapsed = false,
  });
  final String id;
  final String name;
  final bool visible;
  final bool locked;
  final bool collapsed;
  factory MkuiGroup.fromJson(Map<String, dynamic> json) => MkuiGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    visible: json['visible'] as bool,
    locked: json['locked'] as bool,
    collapsed: json['collapsed'] as bool,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'visible': visible,
    'locked': locked,
    'collapsed': collapsed,
  };
  MkuiGroup copyWith({
    String? id,
    String? name,
    bool? visible,
    bool? locked,
    bool? collapsed,
  }) => MkuiGroup(
    id: id ?? this.id,
    name: name ?? this.name,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    collapsed: collapsed ?? this.collapsed,
  );
}

/// 一个画面中的分组和有序图元。
final class MkuiFrame extends _Model {
  MkuiFrame({
    required this.id,
    required this.name,
    List<MkuiGroup> groups = const [],
    List<MkuiGraphic> graphics = const [],
  }) : groups = List.unmodifiable(groups),
       graphics = List.unmodifiable(graphics);
  final String id;
  final String name;
  final List<MkuiGroup> groups;
  final List<MkuiGraphic> graphics;
  factory MkuiFrame.fromJson(Map<String, dynamic> json) => MkuiFrame(
    id: json['id'] as String,
    name: json['name'] as String,
    groups: (json['groups'] as List)
        .map((item) => MkuiGroup.fromJson(item as Map<String, dynamic>))
        .toList(),
    graphics: (json['graphics'] as List)
        .map((item) => MkuiGraphic.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'groups': groups.map((item) => item.toJson()).toList(),
    'graphics': graphics.map((item) => item.toJson()).toList(),
  };
  MkuiFrame copyWith({
    String? id,
    String? name,
    List<MkuiGroup>? groups,
    List<MkuiGraphic>? graphics,
  }) => MkuiFrame(
    id: id ?? this.id,
    name: name ?? this.name,
    groups: groups ?? this.groups,
    graphics: graphics ?? this.graphics,
  );
}

/// 工程文档与活动画面；时间保留归档原始字符串。
final class MkuiDocument extends _Model {
  MkuiDocument({
    this.schemaVersion = 1,
    required this.projectId,
    required this.name,
    this.description = '',
    required this.robotRole,
    required this.activeFrameId,
    List<MkuiFrame> frames = const [],
    required this.createdAt,
    required this.updatedAt,
  }) : frames = List.unmodifiable(frames);
  final int schemaVersion;
  final String projectId;
  final String name;
  final String description;
  final RobotRole2027 robotRole;
  final String activeFrameId;
  final List<MkuiFrame> frames;
  final String createdAt;
  final String updatedAt;
  factory MkuiDocument.fromJson(Map<String, dynamic> json) => MkuiDocument(
    schemaVersion: json['schemaVersion'] as int,
    projectId: json['projectId'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    robotRole: RobotRole2027.fromJson(json['robotRole'] as String),
    activeFrameId: json['activeFrameId'] as String,
    frames: (json['frames'] as List)
        .map((item) => MkuiFrame.fromJson(item as Map<String, dynamic>))
        .toList(),
    createdAt: json['createdAt'] as String,
    updatedAt: json['updatedAt'] as String,
  );
  @override
  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'projectId': projectId,
    'name': name,
    'description': description,
    'robotRole': robotRole.jsonValue,
    'activeFrameId': activeFrameId,
    'frames': frames.map((item) => item.toJson()).toList(),
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
  MkuiDocument copyWith({
    int? schemaVersion,
    String? projectId,
    String? name,
    String? description,
    RobotRole2027? robotRole,
    String? activeFrameId,
    List<MkuiFrame>? frames,
    String? createdAt,
    String? updatedAt,
  }) => MkuiDocument(
    schemaVersion: schemaVersion ?? this.schemaVersion,
    projectId: projectId ?? this.projectId,
    name: name ?? this.name,
    description: description ?? this.description,
    robotRole: robotRole ?? this.robotRole,
    activeFrameId: activeFrameId ?? this.activeFrameId,
    frames: frames ?? this.frames,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
