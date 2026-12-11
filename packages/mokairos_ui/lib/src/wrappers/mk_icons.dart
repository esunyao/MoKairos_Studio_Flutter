import 'package:flutter/widgets.dart' show IconData, staticIconProvider;
import 'package:lucide_icons_flutter/lucide_icons.dart' show LucideIcons;

/// 工作台操作的语义图标。调用方可直接使用 `const Icon(MkIcons.save)`。
@staticIconProvider
abstract final class MkIcons {
  // 文件与编辑
  static const IconData file = LucideIcons.file;
  static const IconData newFile = LucideIcons.filePlus;
  static const IconData openFile = LucideIcons.folderOpen;
  static const IconData save = LucideIcons.save;
  static const IconData undo = LucideIcons.undo2;
  static const IconData redo = LucideIcons.redo2;
  static const IconData duplicate = LucideIcons.copy;
  static const IconData delete = LucideIcons.trash2;

  // 画布工具与八类协议图元
  static const IconData select = LucideIcons.mousePointer2;
  static const IconData pan = LucideIcons.hand;
  static const IconData move = LucideIcons.move;
  static const IconData zoomIn = LucideIcons.zoomIn;
  static const IconData zoomOut = LucideIcons.zoomOut;
  static const IconData fitCanvas = LucideIcons.scan;
  static const IconData line = LucideIcons.slash;
  static const IconData rect = LucideIcons.rectangleHorizontal;
  static const IconData circle = LucideIcons.circle;
  static const IconData ellipse = LucideIcons.ellipse;
  static const IconData arc = LucideIcons.radius;
  static const IconData floatNumber = LucideIcons.decimalsArrowRight;
  static const IconData integer = LucideIcons.hash;
  static const IconData text = LucideIcons.type;

  // 对齐、图层与阵营
  static const IconData alignLeft = LucideIcons.alignStartVertical;
  static const IconData alignCenterX = LucideIcons.alignCenterVertical;
  static const IconData alignRight = LucideIcons.alignEndVertical;
  static const IconData alignTop = LucideIcons.alignStartHorizontal;
  static const IconData alignCenterY = LucideIcons.alignCenterHorizontal;
  static const IconData alignBottom = LucideIcons.alignEndHorizontal;
  static const IconData layers = LucideIcons.layers;
  static const IconData lock = LucideIcons.lockKeyhole;
  static const IconData unlock = LucideIcons.lockKeyholeOpen;
  static const IconData visible = LucideIcons.eye;
  static const IconData hidden = LucideIcons.eyeOff;
  static const IconData team = LucideIcons.flag;

  // 外观、版本与交付
  static const IconData glass = LucideIcons.droplets;
  static const IconData lightTheme = LucideIcons.sun;
  static const IconData darkTheme = LucideIcons.moon;
  static const IconData versionHistory = LucideIcons.history;
  static const IconData simulate = LucideIcons.play;
  static const IconData pause = LucideIcons.pause;
  static const IconData codegen = LucideIcons.braces;
  static const IconData exportFile = LucideIcons.download;

  // 通知、弹窗与菜单
  static const IconData notification = LucideIcons.bell;
  static const IconData info = LucideIcons.info;
  static const IconData success = LucideIcons.circleCheck;
  static const IconData warning = LucideIcons.triangleAlert;
  static const IconData error = LucideIcons.circleX;
  static const IconData close = LucideIcons.x;
  static const IconData check = LucideIcons.check;
  static const IconData menu = LucideIcons.menu;
  static const IconData chevronUp = LucideIcons.chevronUp;
  static const IconData chevronDown = LucideIcons.chevronDown;
  static const IconData chevronLeft = LucideIcons.chevronLeft;
  static const IconData chevronRight = LucideIcons.chevronRight;

  // M4 工程大厅、工作区与版本抽屉
  static const IconData home = LucideIcons.house;
  static const IconData settings = LucideIcons.settings;
  static const IconData keyboard = LucideIcons.keyboard;
  static const IconData search = LucideIcons.search;
  static const IconData add = LucideIcons.plus;
  static const IconData importFile = LucideIcons.fileInput;
  static const IconData templates = LucideIcons.layoutTemplate;
  static const IconData editor = LucideIcons.pencilRuler;
  static const IconData rollback = LucideIcons.rotateCcw;
  static const IconData gitBranch = LucideIcons.gitBranch;
  static const IconData cmake = LucideIcons.blocks;
  static const IconData sparkles = LucideIcons.sparkles;
  static const IconData archive = LucideIcons.archive;

  // M5 编辑器、视口与模拟器
  static const IconData crosshair = LucideIcons.crosshair;
  static const IconData grid = LucideIcons.grid2X2;
  static const IconData image = LucideIcons.image;
  static const IconData folderPlus = LucideIcons.folderPlus;
  static const IconData paste = LucideIcons.clipboardPaste;
  static const IconData distributeH =
      LucideIcons.alignHorizontalDistributeCenter;
  static const IconData distributeV = LucideIcons.alignVerticalDistributeCenter;
  static const IconData terminal = LucideIcons.terminal;
  static const IconData send = LucideIcons.send;
  static const IconData stop = LucideIcons.square;
  static const IconData cable = LucideIcons.cable;
  static const IconData locate = LucideIcons.locate;
  static const IconData arrowUp = LucideIcons.arrowUp;
  static const IconData arrowDown = LucideIcons.arrowDown;
  static const IconData arrowUpToLine = LucideIcons.arrowUpToLine;
  static const IconData arrowDownToLine = LucideIcons.arrowDownToLine;
}
