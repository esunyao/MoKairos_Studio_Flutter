/// 客户端逻辑画布尺寸，单位为像素。
const int rmCanvasWidth = 1920;
const int rmCanvasHeight = 1080;

/// 编辑、校验与遥测预算共用的协议边界。
abstract final class RmProtocolLimits {
  static const int maxCoordinateX = 1920;
  static const int maxCoordinateY = 1080;
  static const int minLineWidth = 1;
  static const int maxLineWidth = 1023;
  static const int minLayer = 0;
  static const int maxLayer = 9;
  static const int minRadius = 1;
  static const int maxRadius = 1023;
  static const int minSemiAxis = 1;
  static const int maxSemiAxis = 2047;
  static const int minFontSize = 1;
  static const int maxFontSize = 511;
  static const int maxFigureNameBytes = 3;
  static const int maxTextUtf8Bytes = 30;
  static const int floatScaleFactor = 1000;
  static const int int32Min = -2147483648;
  static const int int32Max = 2147483647;
  static const int maxCommandHz = 30;
  static const int standardBandwidthBytesPerSec = 3720;
  static const int sentryBandwidthBytesPerSec = 5120;
}

/// 单种图元的协议编号、编辑器名称与 RMUI 类型名。
final class GraphicKindMeta {
  const GraphicKindMeta(
    this.protocolCode,
    this.label,
    this.shortLabel,
    this.rmuiType,
  );
  final int protocolCode;
  final String label;
  final String shortLabel;
  final String rmuiType;
}

/// 图元鉴别值。整数图元在文件中的名称为 int。
enum GraphicKind {
  line('line', GraphicKindMeta(0, '直线', '直线', 'UiLine')),
  rect('rect', GraphicKindMeta(1, '矩形', '矩形', 'UiRect')),
  circle('circle', GraphicKindMeta(2, '正圆', '正圆', 'UiRound')),
  ellipse('ellipse', GraphicKindMeta(3, '椭圆', '椭圆', 'UiEllipse')),
  arc('arc', GraphicKindMeta(4, '圆弧', '圆弧', 'UiArc')),
  float('float', GraphicKindMeta(5, '浮点数', '浮点', 'UiFloat')),
  intValue('int', GraphicKindMeta(6, '整型数', '整型', 'UiNumber')),
  text('text', GraphicKindMeta(7, '字符', '字符', 'UiText'));

  const GraphicKind(this.jsonValue, this.meta);
  final String jsonValue;
  final GraphicKindMeta meta;
  int get protocolCode => meta.protocolCode;
  static GraphicKind fromJson(String value) => values.firstWhere(
    (kind) => kind.jsonValue == value,
    orElse: () => throw FormatException('未知图元类型', value),
  );
}

enum TeamSide { red, blue }

/// 同一协议色号在双方客户端上的预览色。
final class RmProtocolColorMeta {
  const RmProtocolColorMeta(
    this.id,
    this.enumName,
    this.label,
    this.redPreviewHex,
    this.bluePreviewHex,
  );
  final int id;
  final String enumName;
  final String label;
  final String redPreviewHex;
  final String bluePreviewHex;
}

const rmProtocolColors = [
  RmProtocolColorMeta(0, 'main', '红蓝主色', '#FF3B30', '#00A8FF'),
  RmProtocolColorMeta(1, 'yellow', '黄色', '#FFD60A', '#FFD60A'),
  RmProtocolColorMeta(2, 'green', '绿色', '#00E676', '#00E676'),
  RmProtocolColorMeta(3, 'orange', '橙色', '#FF8C00', '#FF8C00'),
  RmProtocolColorMeta(4, 'purple', '紫红色', '#C040FF', '#C040FF'),
  RmProtocolColorMeta(5, 'pink', '粉色', '#FF69B4', '#FF69B4'),
  RmProtocolColorMeta(6, 'cyan', '青色', '#00E5FF', '#00E5FF'),
  RmProtocolColorMeta(7, 'black', '黑色', '#000000', '#000000'),
  RmProtocolColorMeta(8, 'white', '白色', '#FFFFFF', '#FFFFFF'),
];

/// 未知色号按参考客户端显示为白色。
String getProtocolColorHex(int colorId, TeamSide team) {
  final color = colorId >= 0 && colorId < rmProtocolColors.length
      ? rmProtocolColors[colorId]
      : rmProtocolColors.last;
  return team == TeamSide.blue ? color.bluePreviewHex : color.redPreviewHex;
}

/// 归档使用的角色标识。
enum RobotRole2027 {
  // ignore: constant_identifier_names
  heavy_1,
  // ignore: constant_identifier_names
  infantry_3,
  // ignore: constant_identifier_names
  infantry_4,
  // ignore: constant_identifier_names
  infantry_5,
  // ignore: constant_identifier_names
  aerial_6,
  // ignore: constant_identifier_names
  sentry_7,
  custom;

  String get jsonValue => name;
  static RobotRole2027 fromJson(String value) => values.byName(value);
}

/// 双方角色地址与每秒字节额度。无选手端时客户端地址为空。
final class RobotRoleMeta {
  const RobotRoleMeta(
    this.role,
    this.label,
    this.shortLabel,
    this.redRobotId,
    this.redClientId,
    this.blueRobotId,
    this.blueClientId,
    this.bandwidthLimitBytesPerSec,
  );
  final RobotRole2027 role;
  final String label;
  final String shortLabel;
  final int redRobotId;
  final int? redClientId;
  final int blueRobotId;
  final int? blueClientId;
  final int bandwidthLimitBytesPerSec;
}

const robotRoles2027 = [
  RobotRoleMeta(
    RobotRole2027.infantry_3,
    '3 号步兵机器人',
    '步兵 #3',
    3,
    0x0103,
    103,
    0x0167,
    3720,
  ),
  RobotRoleMeta(
    RobotRole2027.infantry_4,
    '4 号步兵机器人',
    '步兵 #4',
    4,
    0x0104,
    104,
    0x0168,
    3720,
  ),
  RobotRoleMeta(
    RobotRole2027.infantry_5,
    '5 号步兵机器人',
    '步兵 #5',
    5,
    0x0105,
    105,
    0x0169,
    3720,
  ),
  RobotRoleMeta(
    RobotRole2027.heavy_1,
    '1 号重装机器人',
    '重装 #1',
    1,
    0x0101,
    101,
    0x0165,
    3720,
  ),
  RobotRoleMeta(
    RobotRole2027.aerial_6,
    '6 号空中系统',
    '空中 #6',
    6,
    0x0106,
    106,
    0x016a,
    3720,
  ),
  RobotRoleMeta(
    RobotRole2027.sentry_7,
    '7 号哨兵机器人（无选手端）',
    '哨兵 #7',
    7,
    null,
    107,
    null,
    5120,
  ),
  RobotRoleMeta(
    RobotRole2027.custom,
    '通用自定义工程',
    '通用',
    3,
    0x0103,
    103,
    0x0167,
    3720,
  ),
];

RobotRoleMeta getRobotRoleMeta(RobotRole2027 role) =>
    robotRoles2027.firstWhere((meta) => meta.role == role);

({int robotId, int? clientId, int bandwidthLimit}) deriveRobotAndClientIds(
  RobotRole2027 role,
  TeamSide team,
) {
  final meta = getRobotRoleMeta(role);
  return (
    robotId: team == TeamSide.red ? meta.redRobotId : meta.blueRobotId,
    clientId: team == TeamSide.red ? meta.redClientId : meta.blueClientId,
    bandwidthLimit: meta.bandwidthLimitBytesPerSec,
  );
}

/// 各类绘图包的整帧字节数。
abstract final class PacketTotalBytes {
  static const int deleteLayer = 17;
  static const int graphic1 = 30;
  static const int graphic2 = 45;
  static const int graphic5 = 90;
  static const int graphic7 = 120;
  static const int character = 60;
}
