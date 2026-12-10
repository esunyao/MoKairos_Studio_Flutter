import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// 保留物理弹簧的回弹，并在线性分摊剩余位移后准确到达终点。
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring, {required this.seconds})
    : assert(seconds > 0 && seconds.isFinite),
      _simulation = SpringSimulation(spring, 0, 1, 0);

  final double seconds;
  final SpringSimulation _simulation;
  late final double _residual = 1 - _simulation.x(seconds);

  @override
  double transformInternal(double t) =>
      _simulation.x(t * seconds) + _residual * t;
}
