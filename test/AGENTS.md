# 测试导航

| 验证对象 | 入口 |
| --- | --- |
| 应用默认启动入口 | [Widget 测试](widget_test.dart) |
| 应用分层与功能间依赖 | [分层守卫与正反例](app_layering_test.dart)，检查 `lib/**/*.dart` 的导入、导出和全部条件分支 |
| 根工作区的依赖集成 | [依赖冒烟测试](deps_smoke_test.dart) |
| M3 设计系统展示页挂载 | [UI 展示页冒烟测试](ui_gallery_smoke_test.dart) |
| M5 协议图元绘制、几何命中与视口缩放平移 | [共享画布测试](protocol_canvas_test.dart) |
| M5 编辑工具、侧栏、底图与属性检查器 | [编辑工作区测试](editor_workspace_test.dart) |
| M5 选区、拖拽、变换手柄、右键菜单与快捷键 | [编辑舞台测试](editor_stage_test.dart) |
| M5 只读视口、机器人身份、遥测覆盖与报文日志 | [模拟器测试](simulator_view_test.dart) |
| M5 整体居中、快照粘贴、图层与底图会话、活动画面诊断和图片选择 | [核心状态测试](m5_core_state_test.dart) |
| 协议、视觉组件与桥接门面 | [共享包导航](../packages/AGENTS.md) |

在仓库根运行 `dart test test/app_layering_test.dart` 可单独检查应用分层。违规信息给出引用源文件、行号、目标 URI 和原因。

M4 集成验收还包括核心状态（`core_state_test.dart`）、未保存与桌面关闭守卫（`unsaved_guard_test.dart`）、大厅与弹窗（`launchpad_and_dialogs_test.dart`）、版本抽屉（`version_drawer_test.dart`）以及真实 Windows DLL 的工程与快照往返（`project_version_ffi_test.dart`）。

完整验证流程见[开发说明](../doc/development.md)，协作规范见[根指南](../AGENTS.md)。
