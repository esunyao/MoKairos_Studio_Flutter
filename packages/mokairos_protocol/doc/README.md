# mokairos_protocol

本包供 Windows、Linux、macOS 与 Web 编辑器共用。工程文档、图元编辑、遥测模板、协议预检和代码生成配置均可在 Dart VM 中独立使用。跨包调用从 `package:mokairos_protocol/mokairos_protocol.dart` 导入，导出清单见[公共入口](../lib/mokairos_protocol.dart)。

## 公开 API

| 用途 | 主要类型与函数 | 定义 |
| --- | --- | --- |
| 读取画布、图元、颜色和角色常量 | `rmCanvasWidth`、`rmCanvasHeight`、`GraphicKind`、`rmProtocolColors`、`RobotRole2027`、`deriveRobotAndClientIds` | [协议常量](../lib/src/protocol/constants.dart) |
| 创建、复制和序列化工程 | `MkuiDocument` → `MkuiFrame` → `MkuiGroup` 与八种 `MkuiGraphic`。归档、历史版本、预算和差异报告也从此模型库读取 | [数据模型](../lib/src/protocol/models.dart) |
| 变换与编辑图元 | 文档采用 1920×1080 左下原点。用 `rmPointToCanvas`、`canvasPointToRm` 换算显示坐标，用 `resizeGraphicRm`、`alignGraphicsRm` 调整大小和对齐 | [几何](../lib/src/protocol/geometry.dart) |
| 为图元命名和绑定数据 | `allocateFigureName` 分配帧内短名，`getUtf8ByteLength` 计算文本字节数，`isValidVarKey` 校验遥测键 | [命名](../lib/src/protocol/naming.dart) |
| 检查或导出画面 | `preflightDocument` 返回错误与警告，`calculatePacketBudget` 估算刷新开销，`encodeFramePackets` 生成帧，`verifyRefereeFrame` 检查帧 | [预检](../lib/src/protocol/preflight.dart) · [预算](../lib/src/protocol/packet_budget.dart) · [帧编解码](../lib/src/protocol/crc_and_frame.dart) |
| 导入、导出和比较工程 | `importRmuiJson` 读取 v1/v2 并返回文档及告警，`exportToRmuiJson` 输出 v2，`computeDocumentDiff` 比较帧和图元 | [RMUI 适配](../lib/src/adapters/rmui_adapter.dart) · [版本差异](../lib/src/versioning/diff_engine.dart) |
| 编辑代码生成配置 | `CodegenProfile`、`FlowGraph`、`collectGraphicTargetOptions` 描述配置和绑定目标，`validateFlowEdgeCandidate` 检查端口与环，`serializeProfileToToml` 写出配置文本 | [配置模型](../lib/src/codegen/codegen_models.dart) · [节点目录](../lib/src/codegen/node_registry.dart) · [TOML 序列化](../lib/src/codegen/profile_serializer.dart) |

## 四个通用模板

`starterTemplates` 提供模板目录。调用 `createDocumentFromTemplate(StarterTemplateId.batteryGauge)` 即可得到独立工程，可用具名参数 `projectName` 和 `robotRole` 指定工程名与角色。每次创建生成新的工程和画面 ID，数据源可按下表的 `varKey` 绑定。[模板定义](../lib/src/templates/starter_templates.dart)

| 模板 ID | 初始内容 | 动态绑定 |
| --- | --- | --- |
| `blank` | 一个画面和默认分组，图元列表为空 | 无 |
| `batteryGauge` | 电量百分比 | `battery.percent` |
| `attitudeDisplay` | 横滚角和俯仰角，单位为度 | `attitude.roll`、`attitude.pitch` |
| `linkStatus` | 连接状态文本和往返时延，单位为毫秒 | `link.status`、`link.latency` |

## 交换格式的兼容边界

- 编辑器生成 1–3 个可见 ASCII 字符作为图元短名。读取已有工程时，Rust 接受的三字节 UTF-8 短名仍参与帧内查重；Dart 用 `FIGURE_NAME_NOT_VISIBLE_ASCII` 提示编辑者。
- TOML 中的节点位置和布局按浮点坐标输出。通用 `params` 中的整数值在 VM 和浏览器统一写为整数，例如 `2.0` 写为 `2`。流程 ID 含空格或中文时加引号，缺省的节点参数在 Rust 端恢复为 `null`。
- RMUI v2 用画面名称作为字典键。若两个画面同名，导出会报告冲突，调用方可重命名后重试。

## 分层与验证

协议包只依赖纯 Dart 运行库。包内实现相对导入所在模块，Flutter 绘制、Riverpod 状态和 Rust FFI/WASM 调用分别由上层和桥接包负责。分层守卫递归检查 `lib/` 中的导入、导出、条件分支及分片指令，并检查 `pubspec.yaml` 的依赖声明。[分层守卫](../test/protocol_layering_test.dart) · [仓库架构](../../../doc/architecture.md)

| 工作目录 | 命令 | 核查内容 |
| --- | --- | --- |
| `packages/mokairos_protocol` | `dart test test/protocol_layering_test.dart` | 分层规则及正反例 |
| `packages/mokairos_protocol` | `dart test test/starter_templates_test.dart` | 四个 ID、绑定键、工程独立性及模板预检 |
| `packages/mokairos_protocol` | `dart test` | 模型、共享协议向量、几何与对齐、预算与预检、RMUI 往返、版本差异、代码生成配置及分层 |
| `packages/mokairos_bridge` | `dart test test/protocol_rust_parity_test.dart` | 使用已构建的宿主动态库核对 Rust 预检、配置解析、预设和内存归档往返 |

各包的运行顺序、宿主动态库构建及全仓静态分析命令见[开发验证指南](../../../doc/development.md)。
