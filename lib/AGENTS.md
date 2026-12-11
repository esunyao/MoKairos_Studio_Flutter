# 主应用导航

| 任务 | 入口 |
| --- | --- |
| 确认启动模式与工作区路由 | [主应用说明](doc/README.md) · [启动入口](main.dart) · [路由表](app/router/app_router.dart) |
| 调整外壳、宿主与桌面窗口 | [应用根容器](app/app.dart) · [桌面窗口控制](app/window/desktop_window_controller.dart) |
| 查找工程大厅与版本历史 | [工程大厅](features/launchpad/launchpad_view.dart) · [版本抽屉](features/version_control/version_drawer.dart) |
| 调整编辑工具、画布交互或属性检查 | [编辑工作区](features/editor/editor_workspace.dart) · [编辑舞台](features/editor/editor_canvas_stage.dart) · [检查器](features/editor/right_inspector.dart) |
| 查找编辑器与模拟器共用的画布绘制、命中和视口 | [共享画布](core/canvas/) · [视口入口](core/canvas/protocol_canvas_viewport.dart) |
| 调整本地遥测或检查模拟报文 | [模拟器](features/simulator/simulator_view.dart) · [报文抽屉](features/simulator/packet_log_drawer.dart) |
| 查找活动画面的预算与预检 | [派生诊断](core/state/document_diagnostics_provider.dart) · [文档状态](core/state/document_provider.dart) |
| 处理跨页面状态、存储与未保存修改 | [状态切片](core/state/) · [服务](core/services/) · [未保存守卫](core/unsaved_guard/unsaved_guard.dart) |
| 核对导入或导出是否越层 | [项目架构](../doc/architecture.md) · [应用分层守卫](../test/app_layering_test.dart) |

协作规范见[根指南](../AGENTS.md)。
