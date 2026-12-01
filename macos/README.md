# Work Motivator

一个运行在 macOS 桌面上的本地工资计时小组件。使用 Swift 和 AppKit 构建，无第三方运行时依赖，支持 Apple 芯片和 Intel Mac。

## 功能

- 今日已到账、本月已到账实时累计，金额保留两位小数。
- 月薪或日薪，自定义上下班时间、每周工作日。
- 默认每个实际出勤日中午 12:00 计入 20 元餐补，可修改。
- 中国大陆法定节假日和调休自动调整，内置 2026、2027 年数据，并尝试自动更新。
- 每月独立填写休假天数，默认带薪，也可切换为无薪。
- 背景、汉字、数字颜色和透明度个性化。
- 今日与本月的汉字、数字分别调整字号和颜色。
- 自定义底部文案及颜色。
- 锁定在桌面层，解锁后才能缩放、最小化或退出。
- 鼠标拖动移动位置，解锁后拖动边缘或四角缩放。
- 根据实际宽高自动切换上下两行、数字下置窄版与左右并排布局。
- 宽度不足时，设置和锁定按钮自动移到品牌名下方；最小宽度按品牌名宽度计算。
- 最小尺寸下自动增加行距和上下安全空白，避免文字、按钮和金额重叠。
- 高度变化时，今日和本月分别在上、下半区垂直居中。
- 宽度不足以同排显示文字和数字时，数字自动移到文字下方。
- 屏幕外窗口在再次启动时自动恢复到可见区域。

## 系统要求

- macOS 13.0 或更高版本。
- Apple Silicon（arm64）或 Intel（x86_64）Mac。

## 下载和安装

在 Releases 页面下载最新通用安装包：

```text
WorkMotivator-v1.0.2-macOS-Universal.zip
```

1. 解压 ZIP。
2. 将“Work Motivator.app”拖入“应用程序”目录，也可以放在其他可执行位置。
3. 首次运行时，如果 macOS 提示无法验证开发者，请在 Finder 中右键 App，选择“打开”，再次确认。
4. 在“工作设置”中填写自己的薪资、工时和假期规则。

当前发布包使用本地 ad-hoc 签名，未进行 Apple Developer ID 签名和公证。源代码和构建过程完全公开，可自行审查并编译。

## 使用说明

- **锁定**：主面板固定在桌面层，可以拖动位置，但不能缩放、最小化或退出。
- **解锁**：点击右上角“解锁”，之后可以缩放、最小化、退出，或重新锁定。
- **移动**：拖动面板空白区域。
- **缩放**：解锁后，将鼠标移到边缘或四角，出现双向箭头后拖动。
- **设置**：点击右上角“设置”，分别进入“工资与假期”和“外观”标签页。
- **右键菜单**：右键面板可打开设置、锁定/解锁、最小化和退出菜单。
- **恢复窗口**：再次运行 App 或 `start.command`，屏幕外窗口会自动恢复到可见区域。

## 工资计算口径

### 工作日和节假日

工作日首先由用户选择的每周工作日决定，再应用中国大陆法定节假日与调休安排：法定节假日休息，调休日上班。没有对应年份数据时，回退为用户选择的每周工作日。

### 月薪与日薪

月薪按节假日调整后的当月应出勤天数分摊。日薪按实际出勤日计算。带薪休假不扣工资；无薪休假按用户填写的天数扣减。由于没有填写具体休假日期，无薪扣款在当月应出勤日中均摊。

### 餐补

默认实际出勤日中午 12:00 计入 20 元，可修改金额、时间或关闭。带薪或无薪休假均不视为实际出勤，因此会相应减少当月餐补天数；餐补同样按月均摊。

### 隐私

薪资、休假和外观配置只保存在：

```text
~/Library/Application Support/WorkMotivator/config.json
```

节假日缓存保存在同一应用支持目录下。应用不会上传工资或个人配置，但会通过 GitHub Raw 下载节假日数据。更新失败不影响内置数据使用。

## 从源码构建

需要 macOS 和包含 Swift 编译器的 Xcode Command Line Tools。

```bash
./build.sh
open "Work Motivator.app"
```

`build.sh` 会分别编译 arm64 和 x86_64，再合成 Universal Binary。

也可以直接双击 `start.command`。如果 App 不存在，脚本会先构建再打开。

## 运行测试

通过已签名 App 运行逻辑测试（推荐）：

```bash
"Work Motivator.app/Contents/MacOS/WorkMotivator" --logic-test
```

也可以构建标准独立测试程序：

```bash
mkdir -p .build
swiftc -parse-as-library SalaryLogic.swift HolidayStore.swift LogicTests.swift LogicTestMain.swift -o .build/logic_tests
.build/logic_tests
```

原生界面自检：

```bash
"Work Motivator.app/Contents/MacOS/WorkMotivator" --self-test
```

## 开源许可

项目代码使用 [MIT License](LICENSE)。节假日机器数据源和许可证见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

## 发布

发布包不包含 `config.json`、个人工资设置、缓存、Python 旧版本或其他本地文件。GitHub Releases 只发布源码和独立构建的 App 安装包。
