# Work Motivator v1.0.0

首个公开版本，同时发布 macOS 通用版和 Windows 64 位便携版。

## 下载

- `WorkMotivator-v1.0.0-macOS-Universal.zip`
- `WorkMotivator-v1.0.0-Windows-x64.zip`
- `WorkMotivator-v1.0.0-Source.zip`
- `WorkMotivator-Windows-v1.0.0-Source.zip`
- `SHA256SUMS.txt`

源码也可以在仓库的 `macos/` 和 `windows/` 目录中查看。

## 主要功能

- 今日已到账、本月已到账实时累计，金额保留两位小数。
- 月薪/日薪、自定义工时和工作日。
- 默认工作日中午 12:00 餐补 20 元。
- 中国大陆法定节假日与调休自动调整。
- 每月独立带薪/无薪休假天数。
- 今日、本月汉字和数字独立颜色与字号。
- 背景、文字透明度和自定义底部文案。
- 锁定与解锁、拖动、边缘缩放。
- 上下两行、数字下置和左右并排响应式布局。
- 设置与窗口位置自动保存。

## 平台支持

- macOS 13 或更高版本，Apple Silicon 和 Intel。
- 64 位 Windows 10/11，自包含单文件，无需另装 .NET。

macOS 版利用桌面层和台前调度兼容设置；Windows 版使用始终置顶实现锁定。

## 验证

- macOS 工资/配置逻辑 30 项检查通过。
- Windows 工资/配置逻辑 26 项检查通过。
- macOS 原生界面与布局自检通过。
- Windows Avalonia 主窗口和设置窗口启动测试通过。
- 双平台发布包已检查架构、完整性和个人配置排除情况。

## 已知限制

- macOS 和 Windows 安装包均未进行商业代码签名或公证，首次运行可能出现系统安全提示。
- Windows 构建在当前 macOS 环境完成，已通过 PE/架构检查和 Avalonia 界面测试，但尚未在真实 Windows 桌面执行最终鼠标交互回归。

## 安全提示

macOS 首次打开请右键 App 选择“打开”。Windows SmartScreen 请选择“更多信息”→“仍要运行”。介意安全提示时可以审查源码后自行构建。

## 隐私

薪资、休假和外观设置只保存在本机。应用不会上传个人配置，仅联网更新节假日数据。