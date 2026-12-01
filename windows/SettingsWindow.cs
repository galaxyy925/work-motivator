using Avalonia;
using Avalonia.Controls;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Styling;
using System.Globalization;

namespace WorkMotivator;

public sealed class SettingsWindow : Window
{
    private readonly MainWindow _owner;
    private readonly SalaryConfig _original;
    private readonly Func<Task> _refreshHolidays;
    private readonly Action<SalaryConfig> _save;
    private ComboBox _mode = null!;
    private TextBox _salary = null!;
    private TextBox _start = null!;
    private TextBox _end = null!;
    private TextBox _mealAmount = null!;
    private TextBox _mealTime = null!;
    private CheckBox _mealEnabled = null!;
    private TextBox _leaveDays = null!;
    private ComboBox _leavePaid = null!;
    private ComboBox _corner = null!;
    private CheckBox _locked = null!;
    private TextBox _backgroundColor = null!;
    private TextBox _textColor = null!;
    private TextBox _todayTextColor = null!;
    private TextBox _todayNumberColor = null!;
    private TextBox _monthTextColor = null!;
    private TextBox _monthNumberColor = null!;
    private TextBox _statusText = null!;
    private TextBox _statusColor = null!;
    private Slider _backgroundOpacity = null!;
    private Slider _textOpacity = null!;
    private Slider _todayTextSize = null!;
    private Slider _todayNumberSize = null!;
    private Slider _monthTextSize = null!;
    private Slider _monthNumberSize = null!;
    private TextBlock _holidayStatus = null!;
    private TextBlock _error = null!;
    private readonly List<CheckBox> _workdayBoxes = new();

    public SettingsWindow(MainWindow owner, SalaryConfig config, HolidayCalendar holidays, Func<Task> refreshHolidays, Action<SalaryConfig> save)
    {
        _owner = owner;
        _original = config;
        _refreshHolidays = refreshHolidays;
        _save = save;
        Title = "工作设置";
        Width = 560;
        Height = 650;
        CanResize = false;
        ShowInTaskbar = false;
        Topmost = true;
        WindowStartupLocation = WindowStartupLocation.CenterOwner;
        RequestedThemeVariant = ThemeVariant.Default;
        var isDark = (Application.Current?.ActualThemeVariant ?? ThemeVariant.Light) == ThemeVariant.Dark;
        Background = new SolidColorBrush(isDark ? Color.Parse("#202020") : Colors.White);

        var tabs = new TabControl();
        tabs.Items.Add(CreateSalaryTab());
        tabs.Items.Add(CreateAppearanceTab());

        _error = new TextBlock
        {
            Foreground = Brushes.Firebrick,
            TextWrapping = TextWrapping.Wrap,
            Height = 34,
            VerticalAlignment = VerticalAlignment.Center
        };
        var cancel = new Button { Content = "取消", Width = 100, Height = 34 };
        cancel.Click += (_, _) => Close();
        var saveButton = new Button { Content = "保存并应用", Width = 130, Height = 34, IsDefault = true };
        saveButton.Click += (_, _) => Save();
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Spacing = 10 };
        buttons.Children.Add(cancel);
        buttons.Children.Add(saveButton);

        var bottom = new StackPanel { Spacing = 8, Margin = new Thickness(20, 8, 20, 16) };
        bottom.Children.Add(_error);
        bottom.Children.Add(buttons);
        var dock = new DockPanel();
        DockPanel.SetDock(bottom, Dock.Bottom);
        dock.Children.Add(bottom);
        dock.Children.Add(tabs);
        Content = dock;
        UpdateHolidayStatus(owner.HolidayStatusText);
    }

    private TabItem CreateSalaryTab()
    {
        var stack = new StackPanel { Spacing = 12, Margin = new Thickness(22) };
        stack.Children.Add(Heading("工资与工时"));
        _mode = new ComboBox { ItemsSource = new[] { "月薪", "日薪" }, SelectedIndex = _original.SalaryMode == "monthly" ? 0 : 1, Width = 180 };
        stack.Children.Add(Row("计薪方式", _mode));
        _salary = Input(FormatNumber(_original.Salary));
        stack.Children.Add(Row("薪资金额（元）", _salary));
        _start = Input(_original.StartTime);
        _end = Input(_original.EndTime);
        stack.Children.Add(Row("上班时间 / 下班时间", TwoControls(_start, _end)));
        var days = new WrapPanel { Orientation = Orientation.Horizontal, ItemWidth = 68 };
        var names = new[] { "周一", "周二", "周三", "周四", "周五", "周六", "周日" };
        for (var index = 0; index < names.Length; index++)
        {
            var box = new CheckBox { Content = names[index], IsChecked = _original.Workdays.Contains(index) };
            _workdayBoxes.Add(box);
            days.Children.Add(box);
        }
        stack.Children.Add(Row("每周工作日", days));
        _mealEnabled = new CheckBox { Content = "工作日餐补", IsChecked = _original.MealEnabled };
        _mealAmount = Input(FormatNumber(_original.MealAllowance));
        _mealAmount.Width = 80;
        _mealTime = Input(_original.MealTime);
        _mealTime.Width = 80;
        var meal = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        meal.Children.Add(_mealEnabled);
        meal.Children.Add(_mealAmount);
        meal.Children.Add(new TextBlock { Text = "元，到账", VerticalAlignment = VerticalAlignment.Center });
        meal.Children.Add(_mealTime);
        stack.Children.Add(Row("餐补", meal));
        var monthKey = SalaryEngine.MonthKey(DateTime.Now);
        _leaveDays = Input(FormatNumber(_original.LeaveDays(monthKey)));
        _leaveDays.Width = 80;
        _leavePaid = new ComboBox { ItemsSource = new[] { "带薪休假", "无薪休假" }, SelectedIndex = _original.LeavePaid(monthKey) ? 0 : 1, Width = 120 };
        var leave = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        leave.Children.Add(_leaveDays);
        leave.Children.Add(new TextBlock { Text = "天", VerticalAlignment = VerticalAlignment.Center });
        leave.Children.Add(_leavePaid);
        stack.Children.Add(Row($"本月休假（{monthKey}）", leave));
        stack.Children.Add(new TextBlock { Text = "节假日：中国大陆（含调休）", FontWeight = FontWeight.SemiBold });
        _holidayStatus = new TextBlock { Foreground = Brushes.DimGray };
        var refresh = new Button { Content = "更新节假日", Width = 110, Height = 30 };
        refresh.Click += async (_, _) =>
        {
            refresh.IsEnabled = false;
            await _refreshHolidays();
            UpdateHolidayStatus(_owner.HolidayStatusText);
            refresh.IsEnabled = true;
        };
        var holidayRow = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 12 };
        holidayRow.Children.Add(_holidayStatus);
        holidayRow.Children.Add(refresh);
        stack.Children.Add(holidayRow);
        stack.Children.Add(new TextBlock
        {
            Text = "带薪休假不扣工资；无薪休假按应出勤天数均摊。餐补只按实际出勤天数计算。",
            Foreground = Brushes.DimGray,
            TextWrapping = TextWrapping.Wrap
        });
        return Tab("工资与假期", stack);
    }

    private TabItem CreateAppearanceTab()
    {
        var stack = new StackPanel { Spacing = 10, Margin = new Thickness(22) };
        stack.Children.Add(Heading("个性化"));
        var cornerNames = new[] { "top_right", "top_left", "bottom_right", "bottom_left", "custom" };
        var cornerIndex = Array.IndexOf(cornerNames, _original.Corner);
        _corner = new ComboBox
        {
            ItemsSource = new[] { "右上角", "左上角", "右下角", "左下角", "拖动的位置" },
            SelectedIndex = cornerIndex >= 0 ? cornerIndex : 0,
            Width = 180
        };
        stack.Children.Add(Row("窗口位置", _corner));
        _locked = new CheckBox { Content = "锁定在桌面（始终置顶，禁止缩放和退出）", IsChecked = _original.Locked };
        stack.Children.Add(_locked);
        _backgroundColor = ColorInput(_original.BackgroundHex);
        _backgroundOpacity = MakeSlider(0.85, 1, _original.BackgroundOpacity);
        stack.Children.Add(Row("背景颜色", ColorWithOpacity(_backgroundColor, _backgroundOpacity)));
        _textColor = ColorInput(_original.TextHex);
        _textOpacity = MakeSlider(0.2, 1, _original.TextOpacity);
        stack.Children.Add(Row("通用文字颜色", ColorWithOpacity(_textColor, _textOpacity)));
        _todayTextColor = ColorInput(_original.TodayTextHex);
        _todayTextSize = MakeSlider(8, 22, _original.TodayTextSize);
        stack.Children.Add(Row("今日汉字颜色 / 字号", ColorWithSlider(_todayTextColor, _todayTextSize)));
        _todayNumberColor = ColorInput(_original.TodayNumberHex);
        _todayNumberSize = MakeSlider(12, 30, _original.TodayNumberSize);
        stack.Children.Add(Row("今日数字颜色 / 字号", ColorWithSlider(_todayNumberColor, _todayNumberSize)));
        _monthTextColor = ColorInput(_original.MonthTextHex);
        _monthTextSize = MakeSlider(8, 22, _original.MonthTextSize);
        stack.Children.Add(Row("本月汉字颜色 / 字号", ColorWithSlider(_monthTextColor, _monthTextSize)));
        _monthNumberColor = ColorInput(_original.MonthNumberHex);
        _monthNumberSize = MakeSlider(12, 30, _original.MonthNumberSize);
        stack.Children.Add(Row("本月数字颜色 / 字号", ColorWithSlider(_monthNumberColor, _monthNumberSize)));
        _statusText = Input(_original.StatusText);
        _statusText.Width = 300;
        stack.Children.Add(Row("下方自定义文案", _statusText));
        _statusColor = ColorInput(_original.StatusTextHex);
        stack.Children.Add(Row("下方文案颜色", _statusColor));
        stack.Children.Add(new TextBlock
        {
            Text = "颜色使用 #RRGGBB 格式。解锁后可拖动窗口，并拖动边缘或四角调整大小。",
            Foreground = Brushes.DimGray,
            TextWrapping = TextWrapping.Wrap
        });
        var scroll = new ScrollViewer { Content = stack, VerticalScrollBarVisibility = Avalonia.Controls.Primitives.ScrollBarVisibility.Auto };
        return Tab("外观", scroll);
    }

    private static TabItem Tab(string title, Control content) => new() { Header = title, Content = content };

    private static TextBlock Heading(string text) => new()
    {
        Text = text,
        FontSize = 20,
        FontWeight = FontWeight.SemiBold,
        Margin = new Thickness(0, 0, 0, 8)
    };

    private static StackPanel Row(string label, Control control)
    {
        var panel = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 10 };
        panel.Children.Add(new TextBlock { Text = label, Width = 170, VerticalAlignment = VerticalAlignment.Center });
        panel.Children.Add(control);
        return panel;
    }

    private static TextBox Input(string value) => new() { Text = value, Width = 300, Height = 30 };

    private static StackPanel TwoControls(Control left, Control right)
    {
        left.Width = 135;
        right.Width = 135;
        var panel = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        panel.Children.Add(left);
        panel.Children.Add(new TextBlock { Text = "至", VerticalAlignment = VerticalAlignment.Center });
        panel.Children.Add(right);
        return panel;
    }

    private static TextBox ColorInput(string value) => new() { Text = value, Width = 120, Height = 30 };

    private static Slider MakeSlider(double minimum, double maximum, double value) => new()
    {
        Minimum = minimum,
        Maximum = maximum,
        Value = value,
        Width = 160,
        TickFrequency = 1,
        IsSnapToTickEnabled = minimum >= 8
    };

    private static StackPanel ColorWithOpacity(TextBox color, Slider slider)
    {
        var panel = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        var percent = new TextBlock { Width = 45, VerticalAlignment = VerticalAlignment.Center };
        void Refresh() => percent.Text = $"{slider.Value:P0}";
        slider.PropertyChanged += (_, e) => { if (e.Property == Slider.ValueProperty) Refresh(); };
        Refresh();
        panel.Children.Add(color);
        panel.Children.Add(new TextBlock { Text = "透明度", VerticalAlignment = VerticalAlignment.Center });
        panel.Children.Add(slider);
        panel.Children.Add(percent);
        return panel;
    }

    private static StackPanel ColorWithSlider(TextBox color, Slider slider)
    {
        var panel = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 8 };
        var value = new TextBlock { Width = 50, VerticalAlignment = VerticalAlignment.Center };
        void Refresh() => value.Text = $"{slider.Value:0} pt";
        slider.PropertyChanged += (_, e) => { if (e.Property == Slider.ValueProperty) Refresh(); };
        Refresh();
        panel.Children.Add(color);
        panel.Children.Add(slider);
        panel.Children.Add(value);
        return panel;
    }

    private static string FormatNumber(double value) => value.ToString("0.##", CultureInfo.InvariantCulture);

    private void Save()
    {
        try
        {
            var updated = _original.Clone();
            updated.SalaryMode = _mode.SelectedIndex == 0 ? "monthly" : "daily";
            updated.Salary = ParseNumber(_salary.Text, "薪资金额");
            updated.StartTime = _start.Text?.Trim() ?? "";
            updated.EndTime = _end.Text?.Trim() ?? "";
            updated.Workdays = _workdayBoxes.Select((box, index) => (box, index)).Where(pair => pair.box.IsChecked == true).Select(pair => pair.index).ToList();
            updated.MealEnabled = _mealEnabled.IsChecked == true;
            updated.MealAllowance = ParseNumber(_mealAmount.Text, "餐补金额");
            updated.MealTime = _mealTime.Text?.Trim() ?? "";
            var monthKey = SalaryEngine.MonthKey(DateTime.Now);
            updated.MonthlyLeaveDays[monthKey] = ParseNumber(_leaveDays.Text, "休假天数");
            updated.MonthlyLeavePaid[monthKey] = _leavePaid.SelectedIndex == 0;
            var corners = new[] { "top_right", "top_left", "bottom_right", "bottom_left", "custom" };
            updated.Corner = corners[Math.Clamp(_corner.SelectedIndex, 0, corners.Length - 1)];
            updated.Locked = _locked.IsChecked == true;
            updated.BackgroundHex = ValidateColor(_backgroundColor.Text, "背景颜色");
            updated.BackgroundOpacity = _backgroundOpacity.Value;
            updated.TextHex = ValidateColor(_textColor.Text, "通用文字颜色");
            updated.TextOpacity = _textOpacity.Value;
            updated.TodayTextHex = ValidateColor(_todayTextColor.Text, "今日汉字颜色");
            updated.TodayNumberHex = ValidateColor(_todayNumberColor.Text, "今日数字颜色");
            updated.MonthTextHex = ValidateColor(_monthTextColor.Text, "本月汉字颜色");
            updated.MonthNumberHex = ValidateColor(_monthNumberColor.Text, "本月数字颜色");
            updated.TodayTextSize = _todayTextSize.Value;
            updated.TodayNumberSize = _todayNumberSize.Value;
            updated.MonthTextSize = _monthTextSize.Value;
            updated.MonthNumberSize = _monthNumberSize.Value;
            updated.StatusText = _statusText.Text ?? "";
            updated.StatusTextHex = ValidateColor(_statusColor.Text, "下方文案颜色");
            updated.Configured = true;
            updated.Validate();
            _save(updated);
            Close();
        }
        catch (Exception exception)
        {
            _error.Text = exception.Message;
        }
    }

    private static double ParseNumber(string? value, string name)
    {
        if (double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var number) ||
            double.TryParse(value, NumberStyles.Float, CultureInfo.CurrentCulture, out number))
            return number;
        throw new ArgumentException($"{name}格式不正确");
    }

    private static string ValidateColor(string? value, string name)
    {
        if (string.IsNullOrWhiteSpace(value) || !Color.TryParse(value.Trim(), out _))
            throw new ArgumentException($"{name}请使用 #RRGGBB 格式");
        return value.Trim().ToUpperInvariant();
    }

    public void UpdateHolidayStatus(string text) => _holidayStatus.Text = text;
}