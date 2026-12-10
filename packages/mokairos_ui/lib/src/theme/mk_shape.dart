import 'package:material_ui/material_ui.dart';

/// 外壳各控件共用的超椭圆圆角，单位为逻辑像素。
abstract final class MkCorner {
  static const double none = 0;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double alert = 28;
  static const double full = 1000;
}

abstract final class MkRadius {
  static const none = BorderRadius.zero;
  static const xs = BorderRadius.all(Radius.circular(MkCorner.xs));
  static const sm = BorderRadius.all(Radius.circular(MkCorner.sm));
  static const md = BorderRadius.all(Radius.circular(MkCorner.md));
  static const lg = BorderRadius.all(Radius.circular(MkCorner.lg));
  static const xl = BorderRadius.all(Radius.circular(MkCorner.xl));
  static const alert = BorderRadius.all(Radius.circular(MkCorner.alert));
  static const full = BorderRadius.all(Radius.circular(MkCorner.full));
}

abstract final class MkShape {
  static const none = RoundedSuperellipseBorder();
  static const xs = RoundedSuperellipseBorder(borderRadius: MkRadius.xs);
  static const sm = RoundedSuperellipseBorder(borderRadius: MkRadius.sm);
  static const md = RoundedSuperellipseBorder(borderRadius: MkRadius.md);
  static const lg = RoundedSuperellipseBorder(borderRadius: MkRadius.lg);
  static const xl = RoundedSuperellipseBorder(borderRadius: MkRadius.xl);
  static const alert = RoundedSuperellipseBorder(borderRadius: MkRadius.alert);
  static const full = RoundedSuperellipseBorder(borderRadius: MkRadius.full);
  static const input = MkInputBorder();
}

/// 输入框与其他控件共用超椭圆轮廓，浮动标签缺口由 Material 绘制。
class MkInputBorder extends ShapedInputBorder {
  const MkInputBorder({
    super.borderSide,
    super.shape = MkShape.md,
    super.gapPadding,
  });
}
