# Work Motivator

一个运行在桌面上的工资实时到账小组件，支持 macOS 和 64 位 Windows。

它不打卡、不考勤，只把月薪或日薪按实际工作时间换算，实时显示“今日已到账”和“本月已到账”。所有薪资、休假和外观配置只保存在本机。

## 下载

前往 [Releases](https://github.com/galaxyy925/work-motivator/releases/latest) 下载最新版本：

| 平台 | 文件 | 说明 |
| --- | --- | --- |
| macOS 13+ | `WorkMotivator-v1.0.0-macOS-Universal.zip` | 同时支持 Apple 芯片和 Intel Mac |
| Windows 10/11 x64 | `WorkMotivator-v1.0.0-Windows-x64.zip` | 免安装单文件，无需安装 .NET |
| 源码 | `WorkMotivator-v1.0.0-Source.zip` / `WorkMotivator-Windows-v1.0.0-Source.zip` | 双平台完整源码 |
| 校验 | `SHA256SUMS.txt` | 所有发布包的 SHA-256 |

安装包未进行 Apple / Microsoft 商业签名：

- macOS 首次打开：在 Finder 中右键 App，选择“打开”。
- Windows SmartScreen：点击“更多信息”→“仍要运行”。

也可以直接审查源码并自行编译。

## 功能

- 今日已到账、本月已到账实时累计，保留两位小数。
- 月薪或日薪，自定义上下班时间和每周工作日。
- 默认每个实际出勤日中午 12:00 计入 20 元餐补，可修改或关闭。
- 中国大陆法定节假日和调休自动调整，内置 2026、2027 数据并支持联网更新。
- 每月独立填写休假天数，默认带薪，也可切换为无薪。
- 今日与本月汉字、数字分别设置颜色和字号。
- 背景颜色、背景透明度、通用文字颜色、文字透明度。
- 自定义底部文案及颜色。
- 锁定/解锁、拖动移动、边缘与四角缩放。
- 根据宽高自动切换上下两行、数字下置窄版和左右并排布局。
- 高度变化时，今日和本月分别在上、下半区居中。
- 窗口位置、尺寸和个性化设置自动保存。
- 屏幕外窗口在再次启动时自动恢复到可见区域。

## 平台差异

macOS 版使用桌面层和台前调度兼容设置。Windows 没有等价的台前调度机制，因此 Windows 版使用“始终置顶”实现锁定效果。两端锁定后都禁止缩放和退出，解锁后可调整大小或退出。

## 工资计算口径

- 法定节假日休息，调休日上班；没有对应年份数据时回退为每周工作日设置。
- 月薪按节假日调整后的当月应出勤天数分摊，日薪按实际出勤日计算。
- 带薪休假不扣工资；无薪休假按当月应出勤天数均摊扣减。
- 餐补按实际出勤天数计算，带薪或无薪休假都会减少当月餐补天数。
- 由于只填写休假天数而不填写具体日期，无薪扣款和餐补调整按整月均摊。

## 安装与操作

macOS：

1. 解压 ZIP，将 `Work Motivator.app` 拖入“应用程序”。
2. 首次右键 App 选择“打开”。
3. 点击右上角“设置”填写工资和工时。

Windows：

1. 解压 ZIP，双击 `WorkMotivator.exe`。
2. SmartScreen 提示时选择“更多信息”→“仍要运行”。
3. 点击右上角“设置”填写工资和工时。

锁定后只能拖动位置。解锁后可缩放；右键菜单可退出。详细操作见各平台目录中的 README 和快速指南。

## 配置与隐私

macOS：

```text
~/Library/Application Support/WorkMotivator/config.json
```

Windows：

```text
%APPDATA%\WorkMotivator\config.json
```

旧版“牛马打气站”配置会自动迁移到新目录，原文件保留。薪资和休假配置不会上传。应用仅联网下载节假日数据，更新失败时继续使用内置数据。

## 源码结构

```text
.
├── macos/                  # Swift + AppKit 源码、构建脚本与测试
├── windows/                # C# + Avalonia 源码、构建脚本与测试
├── LICENSE                 # MIT
├── THIRD_PARTY_LICENSES.md # 节假日数据、Avalonia 等许可证
├── SHA256SUMS.txt
└── RELEASE_NOTES.md
```

## 构建

macOS，需要 Xcode Command Line Tools：

```bash
cd macos
./build.sh
open "Work Motivator.app"
```

Windows，需要 .NET 8 SDK：

```powershell
cd windows
dotnet run --project WorkMotivator.csproj
```

完整测试和发布命令见 [`macos/README.md`](macos/README.md) 与 [`windows/README.md`](windows/README.md)。

## 验证

- macOS 工资/配置逻辑：30 项检查。
- Windows 工资/配置逻辑：26 项检查。
- macOS 原生界面与布局自检通过。
- Windows Avalonia 主窗口、设置窗口启动冒烟测试通过。
- 发布文件已检查架构、ZIP 完整性，并确认不含个人配置。
- 当前 Windows 构建环境不是 Windows，真实 Windows 桌面的最终鼠标操作仍建议在上线后补测。

## 许可证

项目代码使用 [MIT License](LICENSE)。第三方组件和数据来源见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。