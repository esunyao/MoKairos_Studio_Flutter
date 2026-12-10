import 'constants.dart';
import 'geometry.dart';
import 'models.dart';
import 'naming.dart';
import 'packet_budget.dart';

/// 检查单个画面；短名只在本画面内去重。
List<PreflightIssue> preflightFrame(MkuiFrame frame, RobotRole2027 robotRole) {
  var seq = 0;
  return _checkFrame(frame, robotRole, () => 'rc_${++seq}');
}

List<PreflightIssue> _checkFrame(
  MkuiFrame frame,
  RobotRole2027 role,
  String Function() nextProtocolId,
) {
  final issues = <PreflightIssue>[];
  final seen = <String, String>{};
  final groups = {for (final group in frame.groups) group.id};
  var editorSeq = 0;
  void add(
    PreflightSeverity severity,
    String code,
    String message, {
    MkuiGraphic? graphic,
    String? detail,
    bool editor = false,
  }) {
    issues.add(
      PreflightIssue(
        id: editor ? 'chk_${frame.id}_${++editorSeq}' : nextProtocolId(),
        severity: severity,
        code: code,
        message: message,
        detail: detail,
        frameId: frame.id,
        graphicId: graphic?.id,
      ),
    );
  }

  const error = PreflightSeverity.error;
  const warn = PreflightSeverity.warn;
  if (frame.name.trim().isEmpty) {
    add(error, 'FRAME_NAME_EMPTY', '画面名称不能为空');
  }
  for (final g in frame.graphics) {
    final name = g.figureName;
    final label = '图元「${g.displayName}」';
    final nameBytes = getUtf8ByteLength(name);
    if (name.isEmpty ||
        name.contains('\u0000') ||
        nameBytes > RmProtocolLimits.maxFigureNameBytes) {
      add(
        error,
        'INVALID_FIGURE_NAME',
        '$label的协议短名 "$name" 非法',
        graphic: g,
        detail: 'figure_name 必须为 1~3 字节（当前 $nameBytes B）',
      );
    } else {
      final previous = seen[name];
      if (previous != null) {
        add(
          error,
          'DUPLICATE_FIGURE_NAME',
          '协议短名 "$name" 在画面「${frame.name}」内重复',
          graphic: g,
          detail: '与「$previous」冲突',
        );
      }
      seen[name] = g.displayName;
      if (!isValidFigureName(name)) {
        add(
          warn,
          'FIGURE_NAME_NOT_VISIBLE_ASCII',
          '$label的短名含有可见 ASCII 范围以外的字符',
          graphic: g,
          editor: true,
        );
      }
    }
    if (g.layer < RmProtocolLimits.minLayer ||
        g.layer > RmProtocolLimits.maxLayer) {
      add(
        error,
        'LAYER_OUT_OF_RANGE',
        '$label图层 ${g.layer} 越界 (0..9)',
        graphic: g,
      );
    }
    if (g.color < 0 || g.color >= rmProtocolColors.length) {
      add(
        error,
        'COLOR_OUT_OF_RANGE',
        '$label颜色编号 ${g.color} 超出协议 9 色枚举',
        graphic: g,
      );
    }
    if (g.lineWidth < RmProtocolLimits.minLineWidth ||
        g.lineWidth > RmProtocolLimits.maxLineWidth) {
      add(
        error,
        'LINE_WIDTH_OUT_OF_RANGE',
        '$label线宽 ${g.lineWidth} 超出 1..1023 范围',
        graphic: g,
      );
    } else if (g.lineWidth == 1 &&
        g is! TextGraphic &&
        g is! IntGraphic &&
        g is! FloatGraphic) {
      add(warn, 'THIN_LINE_WIDTH', '$label线宽为 1px', graphic: g, editor: true);
    }
    if (!groups.contains(g.groupId)) {
      add(warn, 'ORPHAN_GROUP', '$label引用了不存在的分组', graphic: g);
    }
    if (g is TextGraphic) {
      final bytes = getUtf8ByteLength(g.text);
      if (bytes > RmProtocolLimits.maxTextUtf8Bytes) {
        add(
          error,
          'TEXT_UTF8_OVERFLOW',
          '文本${label}UTF-8 字节数超限 ($bytes / 30 B)',
          detail: '裁判系统字符帧 data[30] 上限为 30 字节',
          graphic: g,
        );
      }
    }
    final box = getGraphicRmBoundingBox(g);
    if (box.minX < 0 ||
        box.maxX > rmCanvasWidth ||
        box.minY < 0 ||
        box.maxY > rmCanvasHeight) {
      add(
        warn,
        'OUT_OF_VIEWPORT',
        '$label部分超出 1920×1080 可视画板',
        graphic: g,
        editor: true,
      );
    }
    final key = g.varKey;
    if (key != null && key.isNotEmpty && !isValidVarKey(key)) {
      add(
        warn,
        'INVALID_VAR_KEY',
        '$label绑定变量名 "$key" 不符合标识符规范',
        graphic: g,
        editor: true,
      );
    }
  }
  for (final group in frame.groups) {
    if (group.name.trim().isEmpty) {
      add(error, 'GROUP_NAME_EMPTY', '存在名称为空的图元分组', editor: true);
    } else if (!isValidCIdentifier(group.name)) {
      add(
        warn,
        'GROUP_NOT_C_IDENT',
        '分组「${group.name}」包含非 C 标识符字符',
        editor: true,
      );
    }
  }
  final budget = calculatePacketBudget(frame, role);
  if (budget.charPacketCount > 6) {
    add(
      warn,
      'HIGH_CHAR_PACKET_COUNT',
      '画面「${frame.name}」包含 ${budget.charPacketCount} 个独立字符帧',
      editor: true,
    );
  }
  if (budget.bandwidthRatioAt10Hz > 0.85) {
    add(
      warn,
      'BANDWIDTH_PRESSURE',
      '若以 10Hz 刷新，串口带宽占用将达 ${(budget.bandwidthRatioAt10Hz * 100).round()}%',
      detail: '当前额度 ${budget.bandwidthLimitBytesPerSec} B/s',
      editor: true,
    );
  }
  return issues;
}

/// 汇总画面报告。协议诊断 ID 在文档内连续，编辑器提示使用独立编号。
PreflightReport preflightDocument(MkuiDocument doc) {
  var seq = 0;
  final issues = [
    for (final frame in doc.frames)
      ..._checkFrame(frame, doc.robotRole, () => 'rc_${++seq}'),
  ];
  final errors = issues
      .where((issue) => issue.severity == PreflightSeverity.error)
      .length;
  return PreflightReport(
    passed: errors == 0,
    errorCount: errors,
    warningCount: issues.length - errors,
    issues: issues,
  );
}
