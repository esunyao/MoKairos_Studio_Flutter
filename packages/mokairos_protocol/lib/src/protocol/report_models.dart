part of 'models.dart';

/// 预检问题的严重程度。
enum PreflightSeverity { error, warn }

/// 预检问题及其可选画面、图元定位。
final class PreflightIssue extends _Model {
  const PreflightIssue({
    required this.id,
    required this.severity,
    required this.code,
    required this.message,
    this.detail,
    this.frameId,
    this.graphicId,
  });
  final String id;
  final PreflightSeverity severity;
  final String code;
  final String message;
  final String? detail;
  final String? frameId;
  final String? graphicId;
  factory PreflightIssue.fromJson(Map<String, dynamic> json) => PreflightIssue(
    id: json['id'] as String,
    severity: PreflightSeverity.values.byName(json['severity'] as String),
    code: json['code'] as String,
    message: json['message'] as String,
    detail: json['detail'] as String?,
    frameId: json['frameId'] as String?,
    graphicId: json['graphicId'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id,
    'severity': severity.name,
    'code': code,
    'message': message,
    'detail': detail,
    'frameId': frameId,
    'graphicId': graphicId,
  };
  PreflightIssue copyWith({
    String? id,
    PreflightSeverity? severity,
    String? code,
    String? message,
    Object? detail = _absent,
    Object? frameId = _absent,
    Object? graphicId = _absent,
  }) => PreflightIssue(
    id: id ?? this.id,
    severity: severity ?? this.severity,
    code: code ?? this.code,
    message: message ?? this.message,
    detail: identical(detail, _absent) ? this.detail : detail as String?,
    frameId: identical(frameId, _absent) ? this.frameId : frameId as String?,
    graphicId: identical(graphicId, _absent)
        ? this.graphicId
        : graphicId as String?,
  );
}

/// 文档预检结果及错误与警告明细。
final class PreflightReport extends _Model {
  PreflightReport({
    required this.passed,
    required this.errorCount,
    required this.warningCount,
    List<PreflightIssue> issues = const [],
  }) : issues = List.unmodifiable(issues);
  final bool passed;
  final int errorCount;
  final int warningCount;
  final List<PreflightIssue> issues;
  factory PreflightReport.fromJson(Map<String, dynamic> json) =>
      PreflightReport(
        passed: json['passed'] as bool,
        errorCount: json['errorCount'] as int,
        warningCount: json['warningCount'] as int,
        issues: (json['issues'] as List)
            .map(
              (item) => PreflightIssue.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
  @override
  Map<String, dynamic> toJson() => {
    'passed': passed,
    'errorCount': errorCount,
    'warningCount': warningCount,
    'issues': issues.map((item) => item.toJson()).toList(),
  };
  PreflightReport copyWith({
    bool? passed,
    int? errorCount,
    int? warningCount,
    List<PreflightIssue>? issues,
  }) => PreflightReport(
    passed: passed ?? this.passed,
    errorCount: errorCount ?? this.errorCount,
    warningCount: warningCount ?? this.warningCount,
    issues: issues ?? this.issues,
  );
}

/// 一个分组内一份数据包的字节与图元计数。
final class GroupPacketSlice extends _Model {
  const GroupPacketSlice({
    required this.groupId,
    required this.groupName,
    required this.subCmdId,
    required this.itemCount,
    required this.packetBytes,
    required this.dynamicCount,
  });
  final String groupId;
  final String groupName;
  final int subCmdId;
  final int itemCount;
  final int packetBytes;
  final int dynamicCount;
  factory GroupPacketSlice.fromJson(Map<String, dynamic> json) =>
      GroupPacketSlice(
        groupId: json['groupId'] as String,
        groupName: json['groupName'] as String,
        subCmdId: json['subCmdId'] as int,
        itemCount: json['itemCount'] as int,
        packetBytes: json['packetBytes'] as int,
        dynamicCount: json['dynamicCount'] as int,
      );
  @override
  Map<String, dynamic> toJson() => {
    'groupId': groupId,
    'groupName': groupName,
    'subCmdId': subCmdId,
    'itemCount': itemCount,
    'packetBytes': packetBytes,
    'dynamicCount': dynamicCount,
  };
  GroupPacketSlice copyWith({
    String? groupId,
    String? groupName,
    int? subCmdId,
    int? itemCount,
    int? packetBytes,
    int? dynamicCount,
  }) => GroupPacketSlice(
    groupId: groupId ?? this.groupId,
    groupName: groupName ?? this.groupName,
    subCmdId: subCmdId ?? this.subCmdId,
    itemCount: itemCount ?? this.itemCount,
    packetBytes: packetBytes ?? this.packetBytes,
    dynamicCount: dynamicCount ?? this.dynamicCount,
  );
}

/// 画面的全量、动态刷新预算及分包明细。
final class PacketBudgetReport extends _Model {
  PacketBudgetReport({
    required this.frameId,
    required this.frameName,
    required this.totalGraphics,
    required this.shapeCount,
    required this.textCount,
    required this.dynamicCount,
    required this.graphicPacketCount,
    required this.charPacketCount,
    required this.totalPacketCount,
    required this.fullRefreshBytes,
    required this.dynamicRefreshBytes,
    required this.bandwidthLimitBytesPerSec,
    required this.estimatedRefreshHz,
    required this.bandwidthRatioAt10Hz,
    List<GroupPacketSlice> slices = const [],
  }) : slices = List.unmodifiable(slices);
  final String frameId;
  final String frameName;
  final int totalGraphics;
  final int shapeCount;
  final int textCount;
  final int dynamicCount;
  final int graphicPacketCount;
  final int charPacketCount;
  final int totalPacketCount;
  final int fullRefreshBytes;
  final int dynamicRefreshBytes;
  final int bandwidthLimitBytesPerSec;
  final int estimatedRefreshHz;
  final double bandwidthRatioAt10Hz;
  final List<GroupPacketSlice> slices;
  factory PacketBudgetReport.fromJson(Map<String, dynamic> json) =>
      PacketBudgetReport(
        frameId: json['frameId'] as String,
        frameName: json['frameName'] as String,
        totalGraphics: json['totalGraphics'] as int,
        shapeCount: json['shapeCount'] as int,
        textCount: json['textCount'] as int,
        dynamicCount: json['dynamicCount'] as int,
        graphicPacketCount: json['graphicPacketCount'] as int,
        charPacketCount: json['charPacketCount'] as int,
        totalPacketCount: json['totalPacketCount'] as int,
        fullRefreshBytes: json['fullRefreshBytes'] as int,
        dynamicRefreshBytes: json['dynamicRefreshBytes'] as int,
        bandwidthLimitBytesPerSec: json['bandwidthLimitBytesPerSec'] as int,
        estimatedRefreshHz: json['estimatedRefreshHz'] as int,
        bandwidthRatioAt10Hz: (json['bandwidthRatioAt10Hz'] as num).toDouble(),
        slices: (json['slices'] as List)
            .map(
              (item) => GroupPacketSlice.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
  @override
  Map<String, dynamic> toJson() => {
    'frameId': frameId,
    'frameName': frameName,
    'totalGraphics': totalGraphics,
    'shapeCount': shapeCount,
    'textCount': textCount,
    'dynamicCount': dynamicCount,
    'graphicPacketCount': graphicPacketCount,
    'charPacketCount': charPacketCount,
    'totalPacketCount': totalPacketCount,
    'fullRefreshBytes': fullRefreshBytes,
    'dynamicRefreshBytes': dynamicRefreshBytes,
    'bandwidthLimitBytesPerSec': bandwidthLimitBytesPerSec,
    'estimatedRefreshHz': estimatedRefreshHz,
    'bandwidthRatioAt10Hz': bandwidthRatioAt10Hz,
    'slices': slices.map((item) => item.toJson()).toList(),
  };
  PacketBudgetReport copyWith({
    String? frameId,
    String? frameName,
    int? totalGraphics,
    int? shapeCount,
    int? textCount,
    int? dynamicCount,
    int? graphicPacketCount,
    int? charPacketCount,
    int? totalPacketCount,
    int? fullRefreshBytes,
    int? dynamicRefreshBytes,
    int? bandwidthLimitBytesPerSec,
    int? estimatedRefreshHz,
    double? bandwidthRatioAt10Hz,
    List<GroupPacketSlice>? slices,
  }) => PacketBudgetReport(
    frameId: frameId ?? this.frameId,
    frameName: frameName ?? this.frameName,
    totalGraphics: totalGraphics ?? this.totalGraphics,
    shapeCount: shapeCount ?? this.shapeCount,
    textCount: textCount ?? this.textCount,
    dynamicCount: dynamicCount ?? this.dynamicCount,
    graphicPacketCount: graphicPacketCount ?? this.graphicPacketCount,
    charPacketCount: charPacketCount ?? this.charPacketCount,
    totalPacketCount: totalPacketCount ?? this.totalPacketCount,
    fullRefreshBytes: fullRefreshBytes ?? this.fullRefreshBytes,
    dynamicRefreshBytes: dynamicRefreshBytes ?? this.dynamicRefreshBytes,
    bandwidthLimitBytesPerSec:
        bandwidthLimitBytesPerSec ?? this.bandwidthLimitBytesPerSec,
    estimatedRefreshHz: estimatedRefreshHz ?? this.estimatedRefreshHz,
    bandwidthRatioAt10Hz: bandwidthRatioAt10Hz ?? this.bandwidthRatioAt10Hz,
    slices: slices ?? this.slices,
  );
}

/// 图元字段的一次修改与供界面显示的前后值。
final class GraphicFieldChange extends _Model {
  const GraphicFieldChange({
    required this.field,
    required this.label,
    required this.before,
    required this.after,
  });
  final String field;
  final String label;
  final String before;
  final String after;
  factory GraphicFieldChange.fromJson(Map<String, dynamic> json) =>
      GraphicFieldChange(
        field: json['field'] as String,
        label: json['label'] as String,
        before: json['before'] as String,
        after: json['after'] as String,
      );
  @override
  Map<String, dynamic> toJson() => {
    'field': field,
    'label': label,
    'before': before,
    'after': after,
  };
  GraphicFieldChange copyWith({
    String? field,
    String? label,
    String? before,
    String? after,
  }) => GraphicFieldChange(
    field: field ?? this.field,
    label: label ?? this.label,
    before: before ?? this.before,
    after: after ?? this.after,
  );
}

/// 一次图元增删改，附带可显示的字段变化。
final class GraphicDiffItem extends _Model {
  GraphicDiffItem({
    required this.kind,
    required this.frameId,
    required this.frameName,
    required this.graphicId,
    required this.displayName,
    required this.figureName,
    required this.graphicKind,
    List<GraphicFieldChange> changes = const [],
  }) : changes = List.unmodifiable(changes);
  final String kind;
  final String frameId;
  final String frameName;
  final String graphicId;
  final String displayName;
  final String figureName;
  final GraphicKind graphicKind;
  final List<GraphicFieldChange> changes;
  factory GraphicDiffItem.fromJson(Map<String, dynamic> json) =>
      GraphicDiffItem(
        kind: json['kind'] as String,
        frameId: json['frameId'] as String,
        frameName: json['frameName'] as String,
        graphicId: json['graphicId'] as String,
        displayName: json['displayName'] as String,
        figureName: json['figureName'] as String,
        graphicKind: GraphicKind.fromJson(json['graphicKind'] as String),
        changes: (json['changes'] as List)
            .map(
              (item) =>
                  GraphicFieldChange.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
  @override
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'frameId': frameId,
    'frameName': frameName,
    'graphicId': graphicId,
    'displayName': displayName,
    'figureName': figureName,
    'graphicKind': graphicKind.jsonValue,
    'changes': changes.map((item) => item.toJson()).toList(),
  };
  GraphicDiffItem copyWith({
    String? kind,
    String? frameId,
    String? frameName,
    String? graphicId,
    String? displayName,
    String? figureName,
    GraphicKind? graphicKind,
    List<GraphicFieldChange>? changes,
  }) => GraphicDiffItem(
    kind: kind ?? this.kind,
    frameId: frameId ?? this.frameId,
    frameName: frameName ?? this.frameName,
    graphicId: graphicId ?? this.graphicId,
    displayName: displayName ?? this.displayName,
    figureName: figureName ?? this.figureName,
    graphicKind: graphicKind ?? this.graphicKind,
    changes: changes ?? this.changes,
  );
}

/// 画面的新增、移除或重命名。
final class FrameDiffItem extends _Model {
  const FrameDiffItem({
    required this.kind,
    required this.frameId,
    this.beforeName,
    this.afterName,
  });
  final String kind;
  final String frameId;
  final String? beforeName;
  final String? afterName;
  factory FrameDiffItem.fromJson(Map<String, dynamic> json) => FrameDiffItem(
    kind: json['kind'] as String,
    frameId: json['frameId'] as String,
    beforeName: json['beforeName'] as String?,
    afterName: json['afterName'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'kind': kind,
    'frameId': frameId,
    if (beforeName != null) 'beforeName': beforeName,
    if (afterName != null) 'afterName': afterName,
  };
  FrameDiffItem copyWith({
    String? kind,
    String? frameId,
    Object? beforeName = _absent,
    Object? afterName = _absent,
  }) => FrameDiffItem(
    kind: kind ?? this.kind,
    frameId: frameId ?? this.frameId,
    beforeName: identical(beforeName, _absent)
        ? this.beforeName
        : beforeName as String?,
    afterName: identical(afterName, _absent)
        ? this.afterName
        : afterName as String?,
  );
}

/// 两份工程文档之间有序的结构化差异。
final class DocumentDiff extends _Model {
  DocumentDiff({
    List<FrameDiffItem> frameDiffs = const [],
    List<GraphicDiffItem> graphicDiffs = const [],
    required this.addedCount,
    required this.removedCount,
    required this.modifiedCount,
  }) : frameDiffs = List.unmodifiable(frameDiffs),
       graphicDiffs = List.unmodifiable(graphicDiffs);
  final List<FrameDiffItem> frameDiffs;
  final List<GraphicDiffItem> graphicDiffs;
  final int addedCount;
  final int removedCount;
  final int modifiedCount;
  factory DocumentDiff.fromJson(Map<String, dynamic> json) => DocumentDiff(
    frameDiffs: (json['frameDiffs'] as List)
        .map((item) => FrameDiffItem.fromJson(item as Map<String, dynamic>))
        .toList(),
    graphicDiffs: (json['graphicDiffs'] as List)
        .map((item) => GraphicDiffItem.fromJson(item as Map<String, dynamic>))
        .toList(),
    addedCount: json['addedCount'] as int,
    removedCount: json['removedCount'] as int,
    modifiedCount: json['modifiedCount'] as int,
  );
  @override
  Map<String, dynamic> toJson() => {
    'frameDiffs': frameDiffs.map((item) => item.toJson()).toList(),
    'graphicDiffs': graphicDiffs.map((item) => item.toJson()).toList(),
    'addedCount': addedCount,
    'removedCount': removedCount,
    'modifiedCount': modifiedCount,
  };
  DocumentDiff copyWith({
    List<FrameDiffItem>? frameDiffs,
    List<GraphicDiffItem>? graphicDiffs,
    int? addedCount,
    int? removedCount,
    int? modifiedCount,
  }) => DocumentDiff(
    frameDiffs: frameDiffs ?? this.frameDiffs,
    graphicDiffs: graphicDiffs ?? this.graphicDiffs,
    addedCount: addedCount ?? this.addedCount,
    removedCount: removedCount ?? this.removedCount,
    modifiedCount: modifiedCount ?? this.modifiedCount,
  );
}
