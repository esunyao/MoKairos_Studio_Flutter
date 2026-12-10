# Rust 桥接构建

在仓库根运行。两个入口默认构建宿主 Debug 动态库和 Web Release 模块，可单独选择目标。

| 目标 | Windows PowerShell | Bash |
| --- | --- | --- |
| 桌面与 Web | `pwsh -File tool/build_rust.ps1` | `bash tool/build_rust.sh` |
| 仅宿主动态库 | `pwsh -File tool/build_rust.ps1 native` | `bash tool/build_rust.sh native` |
| 仅 Web | `pwsh -File tool/build_rust.ps1 web` | `bash tool/build_rust.sh web` |

## 桌面

独立构建默认将动态库写入工作区的 `target/debug/`。设置 `CARGO_TARGET_DIR` 可重定向。运行桥接包测试时，环境变量 `FRB_DART_LOAD_EXTERNAL_LIBRARY_NATIVE_LIB_DIR` 可指向包含该库的绝对目录。

| Flutter Runner | 构建与加载位置 |
| --- | --- |
| Windows | CMake 按 Runner 架构构建，在安装阶段将 `mokairos_frb.dll` 复制到 exe 同目录。 |
| Linux | CMake 按 Runner 架构构建，在安装阶段复制到 `bundle/lib/libmokairos_frb.so`。Runner 的 RPATH 包含 `$ORIGIN/lib`。 |
| macOS | Runner 的 Embed Rust Library 阶段为 Xcode 的每个 `ARCHS` 构建，使用 lipo 合并至 `Contents/Frameworks/libmokairos_frb.dylib`，按 Xcode 签名身份签名。桥接门面应从该位置打开 dylib。 |

桌面打包的 Debug 配置使用 Cargo dev，Profile 和 Release 使用 Cargo release。宿主机须具备对应的 Rust target 和链接器。macOS 通用构建需要同时安装 `aarch64-apple-darwin` 和 `x86_64-apple-darwin`。

## Web

先运行 Web 构建脚本，再运行 `flutter build web`。脚本使用 wasm-pack 0.15.1、`wasm32-unknown-unknown` 和已解析的 Cargo 工作区锁文件。检测到未指定日期的 nightly 工具链已安装时，使用 FRB 2.13.0 的 `build-web` 命令，此路径还需 nightly 的 rust-src 和 wasm target。仅安装 stable 时，直接调用 wasm-pack，以使用已安装的标准库。nightly 显式覆盖 FRB 的线程编译参数。stable 清空编译参数，使用 wasm32 目标默认的非共享内存配置。stable 采用 Cargo Release 优化，跳过可选的 Binaryen 二次优化。两条路径在生成绑定前保留目标特性段，并以 no-modules 格式生成以下静态文件。

- `web/pkg/mokairos_frb.js`
- `web/pkg/mokairos_frb_bg.wasm`

官方 `build-web --output` 取 **pkg 的父目录**；wasm-pack 的 `--out-dir` 取 **pkg 本身**。脚本对两者均传绝对路径。隔离验证可传 `-WebRoot tool/<目录>` 或 Bash 的第二个参数来重定向产物。

FRB 加载器按站点相对前缀 `pkg/` 加载 JS，再初始化同名的 `_bg.wasm`。加载由 Dart 门面触发。普通静态服务应以 `application/wasm` 提供 WASM；无 COOP/COEP 时，FRB 2.13.0 的加载器会打印缓冲区共享提示。验证单线程运行时应在此条件下实际调用健康检查与预设接口，并检查返回值。
