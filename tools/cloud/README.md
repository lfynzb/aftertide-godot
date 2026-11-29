# 云端构建：归途·雾岸

这组工具只准备依赖、在临时工程副本执行检查并导出两个平台的 ZIP；不负责创建私有仓库、开通云端环境或证明任务已在云端运行。只有云端独立成功运行并回传结果后，才能确认本机可关机。

## 固定版本与启动命令

当前游戏基线为 4.2.2，编辑器与导出模板固定为 **Godot 4.5.1 stable official f62fdbde1**。不要混用新版导出模板。

在已取得私有仓库的 Linux x86_64 云端任务中执行：

```sh
python3 tools/cloud/setup.py
python3 tools/cloud/build.py
```

只运行发布检查、不导出：

```sh
python3 tools/cloud/build.py --tests-only
```

默认输出到 `builds/cloud/<UTC 时间>/`，每次使用新目录，不覆盖旧发布包。可用 `--output /绝对路径/新目录` 指定交付目录。

本机已有对应编辑器与模板时，也可检查同一套构建流程：

```sh
python3 tools/cloud/build.py \
  --godot .tools/Godot.app/Contents/MacOS/Godot \
  --templates .tools/export_templates \
  --output /tmp/homeward-cloud-native-validation
```

## 所需环境

- Python 3.10+ 标准库，无需 pip 依赖。
- Linux x86_64，可执行官方 Godot Linux 二进制，支持 `--headless`。
- 下载依赖时能访问 GitHub 官方 `godotengine/godot-builds` 发布页、GitHub release 下载域名。
- 建议保留数 GB 可用空间；官方全平台模板下载体积较大，安装后仅使用 macOS ZIP 与 Windows x64 release runner。
- 若需要实际界面截图和帧率检查，另需可用显示服务与 OpenGL（例如 Xvfb/Mesa）。无头检查不等于渲染性能检查。

安装器核验官方 SHA-512 清单；模板包另与现有发行版记录的 SHA-512 固定值核对。源码、素材和设计参考需在私有仓库中完整可用；云端不能依赖本机路径、隧道或共享目录。

## 存档保护

- 保持 `application/config/name = 归途：雾岸` 与 `SAVE_GENERATION = v40_r2`。构建脚本在运行前验证这两项。
- 不复制、上传、执行或清理任何用户的 `Library` / `AppData` 正式存档。
- 只复制 `assets`、`scripts`、`tests`、`project.godot` 与 `main.tscn` 到临时工程；保留三槽合成测试夹具。
- 每个测试在实例加入场景前设置 `save_directory_override`，Linux 另使用独立 XDG 目录；Godot 编辑器设置也使用临时 portable 模式。
- 导出预设仅在临时工程内生成，原 `project.godot` 与 `export_presets.cfg` 不变。
- Universal 2 要求的 S3TC/BPTC 和 ETC2/ASTC 纹理导入选项仅在临时工程开启，不改工作副本或存档路径。
- 不调用旧打包脚本的历史版本清理逻辑；旧应用、旧 ZIP、正式进度都保留。
- `test_profiles40.gd` 记录的是历史清档更新的旧预期，与当前迁移政策不一致，不能盲目运行所有旧测试。

默认检查采用 4.2.2 已发布的七个回归套件，另加 Windows 原子写入/恢复测试 `test_save_io40`。后续改版应增加真实的 4.2.2 → 新版三槽继承验证，并针对新版 UI 调整布局测试；不能通过删除检查掩盖功能退化。

## 产物与验证

- `归途雾岸-<版本>-macOS.zip`：官方 Universal 2 app，包含 Intel x86_64 与 Apple Silicon arm64；由 Godot 内置签名器做 ad-hoc 签名。
- `归途雾岸-<版本>-Windows.zip`：官方 Windows x64 release runner，与 macOS 使用逐字节相同的游戏 PCK。
- `build-report.json`：输入文件校验、测试结果、构建结果与限制说明。
- `SHA256SUMS.txt`：两个最终 ZIP 的 SHA-256。
- `logs/`：每步日志。

独立复核：

```sh
python3 tools/cloud/verify.py /路径/macOS.zip /路径/Windows.zip --report /路径/verify.json
```

验证会检查 ZIP CRC、安全路径、Mac 可执行权限、Universal 2 架构、两架构签名结构、Windows PE 架构与同名 PCK、跨平台 PCK 一致性。

`local-validation.json` 记录了 2026-11-17 使用当前 4.2.2 基线完成的本机验证：8 个回归套件共 7,120 项检查通过，两个 ZIP 成功导出，Mac 内置 ad-hoc 签名通过本机 `codesign --verify --deep --strict`。这只验证构建工具本身，不能替代后续真正的 Linux 云端执行和新版内容验收。

**签名结构检查不等于 Apple 公证，也不等于 Mac/Windows 实机运行验收。** Linux 可生成 ad-hoc 签名 app；Apple Developer ID 签名、公证需要正式凭据。普通下载的 Mac ZIP 可能受到 Gatekeeper 检查。最终发布前在 Mac 使用 `codesign --verify --deep --strict` 并做实际启动与界面/性能检查，Windows 也应独立启动验证。不要把云端无头通过报告成平台实机全部通过。

## 官方依据

- [Godot 4.5 macOS 导出：Universal 2、ZIP、内置 ad-hoc 签名](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_macos.html)
- [Godot 4.5 命令行：无头导入、脚本测试与导出](https://docs.godotengine.org/en/4.5/tutorials/editor/command_line_tutorial.html)
- [官方 4.5.1 发布资源](https://github.com/godotengine/godot-builds/releases/tag/4.5.1-stable)

上传仓库时排除 `.tools`、`.godot`、`builds`、`backups` 和真实存档；保留 `tests/fixtures/migration42` 等合成测试数据。此目录的 `.gdignore` 避免构建工具作为游戏资源导入。
