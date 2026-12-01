# Work Motivator Windows 版

Windows 10/11 64 位桌面工资计时小组件，基于 .NET 8 和 Avalonia。与 macOS 版使用同一套工资、餐补、休假和节假日计算规则。

## 功能

- 今日已到账、本月已到账实时累计，金额保留两位小数。
- 月薪或日薪，自定义上下班时间和每周工作日。
- 默认每个实际出勤日中午 12:00 计入 20 元餐补，可修改或关闭。
- 中国大陆法定节假日和调休自动调整。
- 每月独立休假天数，默认带薪，可切换无薪。
- 今日、本月汉字和数字分别设置颜色和字号。
- 背景颜色和透明度、通用文字颜色、文字透明度。
- 自定义底部文案及颜色。
- 锁定状态禁止缩放和退出；解锁后可调整大小或退出。
- 拖动空白区域移动；解锁后拖动边缘或四角调整大小。
- 根据宽高自动切换上下两行、数字下置窄版和左右并排布局。
- 宽度不足时，设置和锁定按钮自动移到品牌名下方；最小宽度按品牌名宽度计算。
- 最小尺寸下自动增加行距和上下安全空白，避免文字、按钮和金额重叠。
- 窗口位置、尺寸和个人设置自动保存。

## 系统要求

- 64 位 Windows 10 或 Windows 11。
- x64 处理器。
- 单文件自包含版本无需安装 .NET 运行时。

## 运行

1. 解压 `WorkMotivator-v1.0.2-Windows-x64.zip`。
2. 双击 `WorkMotivator.exe`。
3. 如果 Windows SmartScreen 提示“Windows 已保护你的电脑”，点击“更多信息”→“仍要运行”。
4. 首次启动会自动打开设置，填写薪资、工时、餐补和休假规则。

发布文件未进行 Windows 代码签名，因此可能出现 SmartScreen 提示。源代码和构建脚本完全公开，可以自行审查和构建。

## 操作

- **锁定**：窗口始终置顶，禁止缩放和退出。
- **解锁**：点击右上角“解锁”，之后可以缩放，或右键选择退出。
- **移动**：拖动小组件空白区域。
- **缩放**：解锁后，鼠标移到边缘或四角，显示缩放图标后拖动。
- **设置**：点击右上角“设置”，或右键选择“工作设置”。
- **退出**：解锁后右键小组件，选择“退出”。

Windows 版使用“始终置顶”代替 macOS 桌面层和台前调度行为。

## 配置位置

```text
%APPDATA%\WorkMotivator\config.json
```

节假日缓存位于：

```text
%APPDATA%\WorkMotivator\Holidays\
```

工资和休假配置只保存在本机。应用不会上传个人配置，但会通过 GitHub Raw 下载中国大陆节假日数据。

## 工资计算

- 法定节假日休息，调休日上班；没有对应年份数据时回退为每周工作日设置。
- 月薪按节假日调整后的应出勤天数分摊，日薪按实际出勤日计算。
- 带薪休假不扣工资；无薪休假按当月应出勤天数均摊扣减。
- 餐补默认实际出勤日中午 12:00 计入 20 元，带薪或无薪休假都会减少实际出勤餐补天数。

## 从源码构建

需要 .NET 8 SDK。

```powershell
dotnet restore
dotnet run --project WorkMotivator.csproj
```

运行 Windows 逻辑测试：

```powershell
dotnet run --project Tests/WorkMotivator.LogicTests.csproj
```

发布 win-x64 自包含单文件：

```powershell
dotnet publish WorkMotivator.csproj -c Release -r win-x64 --self-contained true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
  -p:DebugType=None -o publish/win-x64
```

## 验证说明

- Windows 核心工资与配置测试：26 项通过。
- Avalonia 主窗口和设置窗口已在 macOS 构建机上实际启动冒烟测试。
- 发布产物已确认是 PE32+ x86-64 GUI 单文件。
- 当前构建环境不是 Windows，因此未在真实 Windows 桌面上执行最终鼠标操作回归；发布前建议在 Windows 10/11 各运行一次基本操作。

## 许可

项目代码使用 MIT License。节假日数据来源和许可证见 `THIRD_PARTY_LICENSES.md`。