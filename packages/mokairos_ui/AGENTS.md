# UI 设计系统

本包负责桌面与 Web 的视觉组件。接入宿主、选择组件或定位降级行为时，先读[模块说明](doc/README.md)与[包级导出](lib/mokairos_ui.dart)。仓库约束见[根 AGENTS.md](../../AGENTS.md)。

| 任务 | 实现与依据 |
| --- | --- |
| 修改主题、表面、形状或弹簧曲线 | [主题入口](lib/src/theme/mk_theme.dart) 汇总 API；[主题测试](test/theme_surface_test.dart) 检查色板与层级。视觉依据见[设计规格](../../doc/ui-spec.md)。 |
| 修改玻璃或排查回退 | [玻璃引擎](lib/src/glass/liquid_glass.dart)、[捕获宿主](lib/src/glass/liquid_glass_capture.dart)、[浮层容器](lib/src/glass/mk_glass_panel.dart)、[着色器](shaders/liquid_glass.frag)。参阅[材质与菜单约束](../../.agents/skills/liquid-glass-ui/SKILL.md)。 |
| 修改桌面交互 | [菜单](lib/src/menu/)、[反馈](lib/src/feedback/)与[基础控件](lib/src/controls/)分别负责菜单路由、通知弹窗和输入控件。 |
| 修改协议选择控件 | [协议控件](lib/src/protocol/)读取协议色表和层级限制，组件向调用方报告选择。依据见[协议与画布边界](../../.agents/skills/protocol-canvas-rules/SKILL.md)。 |
| 检查第三方封装与跨组件接入 | [封装目录](lib/src/wrappers/)、[依赖探针测试](test/mokairos_ui_test.dart)、[分层守卫](test/ui_layering_test.dart)和[展示页](lib/src/gallery/mk_design_system_gallery.dart)。 |

包内组件测试从本目录运行 `flutter test`。应用级启动入口见[根应用](../../lib/main.dart)，平台构建与交付流程见[开发说明](../../doc/development.md)。
