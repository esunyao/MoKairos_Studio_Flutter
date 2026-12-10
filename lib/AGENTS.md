# 主应用导航

| 任务 | 入口 |
| --- | --- |
| 确认启动模式与 M4 路由 | [主应用说明](doc/README.md) · [启动入口](main.dart) · [路由表](app/router/app_router.dart) |
| 调整外壳、宿主与桌面窗口 | [应用根容器](app/app.dart) · [桌面窗口控制](app/window/desktop_window_controller.dart) |
| 查找工程大厅与版本历史 | [工程大厅](features/launchpad/launchpad_view.dart) · [版本抽屉](features/version_control/version_drawer.dart) |
| 处理跨页面状态、存储与未保存修改 | [状态切片](core/state/) · [服务](core/services/) · [未保存守卫](core/unsaved_guard/unsaved_guard.dart) |
| 核对导入或导出是否越层 | [项目架构](../doc/architecture.md) · [应用分层守卫](../test/app_layering_test.dart) |

协作规范见[根指南](../AGENTS.md)。
