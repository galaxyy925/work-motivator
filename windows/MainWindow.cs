using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Threading;
using System.Globalization;

namespace WorkMotivator;

public sealed class MainWindow : Window
{
    [Flags]
    private enum ResizeEdges
    {
        None = 0,
        Left = 1,
        Right = 2,
        Top = 4,
        Bottom = 8
    }

    private enum WidgetLayout
    {
        InlineRows,
        StackedRows,
        InlineColumns,
        StackedColumns
    }

    private SalaryConfig _config;
    private readonly HolidayCalendar _holidays;
    private readonly Canvas _canvas;
    private readonly Border _root;
    private readonly TextBlock _brand;
    private readonly TextBlock _todayLabel;
    private readonly TextBlock _todayValue;
    private readonly TextBlock _monthLabel;
    private readonly TextBlock _monthValue;
    private readonly TextBlock _status;
    private readonly Button _settingsButton;
    private readonly Button _lockButton;
    private readonly MenuItem _menuLockButton;
    private readonly MenuItem _exitMenuItem;
    private readonly DispatcherTimer _timer;
    private readonly ContextMenu _menu;
    private SettingsWindow? _settingsWindow;
    private ResizeEdges _resizeEdges;
    private PixelPoint _initialPosition;
    private Size _initialSize;
    private PixelPoint _initialPointer;
    private bool _resizing;
    private bool _opened;
    private bool _closingAfterUnlock;

    public MainWindow(SalaryConfig config, HolidayCalendar holidays)
    {
        _config = config;
        _holidays = holidays;
        Title = "Work Motivator";
        Width = Math.Max(120, config.PanelWidth);
        Height = Math.Max(90, config.PanelHeight);
        SystemDecorations = SystemDecorations.None;
        CanResize = false;
        ShowInTaskbar = false;
        Topmost = true;
        Background = Brushes.Transparent;
        TransparencyLevelHint = new[] { WindowTransparencyLevel.Transparent, WindowTransparencyLevel.Blur };
        WindowStartupLocation = WindowStartupLocation.Manual;

        _canvas = new Canvas();
        _root = new Border
        {
            Background = Brushes.Black,
            CornerRadius = new CornerRadius(10),
            ClipToBounds = true,
            Child = _canvas
        };
        Content = _root;

        _brand = CreateText("Work Motivator", 10, FontWeight.SemiBold);
        _todayLabel = CreateText("今日已到账", config.TodayTextSize, FontWeight.Normal);
        _todayValue = CreateText("¥0.00", config.TodayNumberSize, FontWeight.Bold, true);
        _monthLabel = CreateText("本月已到账", config.MonthTextSize, FontWeight.Medium);
        _monthValue = CreateText("¥0.00", config.MonthNumberSize, FontWeight.Bold, true);
        _status = CreateText(config.StatusText, 9, FontWeight.Normal);
        _status.TextAlignment = TextAlignment.Center;

        _settingsButton = CreateButton("设置", OpenSettings);
        _lockButton = CreateButton(config.Locked ? "解锁" : "锁定", ToggleLock);
        EnsureUsableSize();
        _canvas.Children.Add(_brand);
        _canvas.Children.Add(_todayLabel);
        _canvas.Children.Add(_todayValue);
        _canvas.Children.Add(_monthLabel);
        _canvas.Children.Add(_monthValue);
        _canvas.Children.Add(_status);

        ApplyAppearance();
        ApplyResponsiveLayout();
        _menu = new ContextMenu();
        var settingsItem = new MenuItem { Header = "工作设置" };
        settingsItem.Click += (_, _) => OpenSettings();
        _menuLockButton = new MenuItem { Header = config.Locked ? "解锁窗口" : "锁定窗口" };
        _menuLockButton.Click += (_, _) => ToggleLock();
        _exitMenuItem = new MenuItem { Header = "退出", IsEnabled = !config.Locked };
        _exitMenuItem.Click += (_, _) => Quit();
        _menu.Items.Add(settingsItem);
        _menu.Items.Add(_menuLockButton);
        _menu.Items.Add(new Separator());
        _menu.Items.Add(_exitMenuItem);
        _root.ContextMenu = _menu;

        _root.PointerPressed += RootPointerPressed;
        _root.PointerMoved += RootPointerMoved;
        _root.PointerReleased += RootPointerReleased;
        _root.PointerExited += (_, _) => { if (!_resizing) Cursor = Cursor.Default; };
        SizeChanged += (_, _) => ApplyResponsiveLayout();
        PositionChanged += (_, _) => PersistGeometrySoon();
        Closing += HandleClosing;
        Opened += HandleOpened;

        _timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) };
        _timer.Tick += (_, _) => UpdateAmounts();
        _timer.Start();
        UpdateAmounts();
        _ = RefreshHolidaysAsync();
    }

    public string HolidayStatusText
    {
        get
        {
            var years = string.Join("、", _holidays.AvailableYears.Order());
            return string.IsNullOrEmpty(years) ? "未获取节假日数据" : $"已加载：{years}，包含调休";
        }
    }

    private TextBlock CreateText(string text, double fontSize, FontWeight weight, bool numeric = false) => new()
    {
        Text = text,
        FontSize = fontSize,
        FontWeight = weight,
        FontFamily = numeric ? new FontFamily("Consolas") : FontFamily.Default,
        TextWrapping = TextWrapping.NoWrap,
        TextTrimming = TextTrimming.CharacterEllipsis,
        VerticalAlignment = VerticalAlignment.Center
    };

    private Button CreateButton(string title, Action action)
    {
        var button = new Button
        {
            Content = title,
            FontSize = 8,
            Padding = new Thickness(0),
            MinWidth = 0,
            MinHeight = 0,
            HorizontalContentAlignment = HorizontalAlignment.Center,
            VerticalContentAlignment = VerticalAlignment.Center,
            BorderThickness = new Thickness(0),
            CornerRadius = new CornerRadius(4)
        };
        button.Click += (_, _) => action();
        _canvas.Children.Add(button);
        return button;
    }

    private void OpenSettings()
    {
        if (_settingsWindow is { IsVisible: true })
        {
            _settingsWindow.Activate();
            return;
        }
        _settingsWindow = new SettingsWindow(this, _config.Clone(), _holidays, RefreshHolidaysAsync, ApplyConfig);
        _settingsWindow.Closed += (_, _) => _settingsWindow = null;
        _settingsWindow.ShowDialog(this);
    }

    private void ApplyConfig(SalaryConfig config)
    {
        _config = config;
        _config.Save();
        Width = Math.Max(120, _config.PanelWidth);
        Height = Math.Max(90, _config.PanelHeight);
        EnsureUsableSize();
        ApplyAppearance();
        ApplyResponsiveLayout();
        ApplyLockState();
        UpdateAmounts();
    }

    private void ToggleLock()
    {
        _config.Locked = !_config.Locked;
        _config.Save();
        ApplyLockState();
    }

    private void ApplyLockState()
    {
        Topmost = true;
        _lockButton.Content = _config.Locked ? "解锁" : "锁定";
        _menuLockButton.Header = _config.Locked ? "解锁窗口" : "锁定窗口";
        _exitMenuItem.IsEnabled = !_config.Locked;
        Cursor = Cursor.Default;
        ApplyAppearance();
    }

    private void ApplyAppearance()
    {
        var bg = ParseColor(_config.BackgroundHex, Colors.Black);
        _root.Background = new SolidColorBrush(Color.FromArgb(
            (byte)Math.Round(Math.Clamp(_config.BackgroundOpacity, 0.85, 1) * 255), bg.R, bg.G, bg.B));
        var general = ParseColor(_config.TextHex, Colors.White);
        _brand.Foreground = new SolidColorBrush(general);
        _status.Foreground = new SolidColorBrush(ParseColor(_config.StatusTextHex, general));
        _todayLabel.Foreground = new SolidColorBrush(ParseColor(_config.TodayTextHex, general));
        _monthLabel.Foreground = new SolidColorBrush(ParseColor(_config.MonthTextHex, general));
        _todayValue.Foreground = new SolidColorBrush(ParseColor(_config.TodayNumberHex, Colors.Orange));
        _monthValue.Foreground = new SolidColorBrush(ParseColor(_config.MonthNumberHex, Colors.Orange));
        _todayLabel.FontSize = _config.TodayTextSize;
        _monthLabel.FontSize = _config.MonthTextSize;
        _todayValue.FontSize = _config.TodayNumberSize;
        _monthValue.FontSize = _config.MonthNumberSize;
        _brand.Opacity = _config.TextOpacity;
        _status.Opacity = _config.TextOpacity;
        _todayLabel.Opacity = _config.TextOpacity;
        _monthLabel.Opacity = _config.TextOpacity;
        _todayValue.Opacity = _config.TextOpacity;
        _monthValue.Opacity = _config.TextOpacity;
        var buttonBackground = new SolidColorBrush(Color.FromArgb(30, general.R, general.G, general.B));
        foreach (var button in new[] { _settingsButton, _lockButton })
        {
            button.Background = buttonBackground;
            button.Foreground = new SolidColorBrush(general);
            button.Opacity = _config.TextOpacity;
        }
        _status.Text = _config.StatusText;
    }

    private static Color ParseColor(string value, Color fallback)
        => Color.TryParse(value, out var color) ? color : fallback;

    private double TextWidth(string text, double size, FontWeight weight)
    {
        var block = CreateText(text, size, weight);
        block.Measure(Size.Infinity);
        return Math.Ceiling(block.DesiredSize.Width);
    }

    private static double FontHeight(double size) => Math.Ceiling(size * 1.35 + 7);

    private const double LabelNumberGap = 10;
    private const double BottomReserved = 52;

    private double BrandMinimumWidth
        => 26 + TextWidth("Work Motivator", 10, FontWeight.SemiBold);

    private (bool Wrapped, double ContentOffset) HeaderMetrics(double width)
    {
        var brandWidth = TextWidth("Work Motivator", 10, FontWeight.SemiBold);
        var requiredWidth = 22 + brandWidth + 4 + 8 + 30 + 4 + 30;
        var wrapped = width < requiredWidth;
        return (wrapped, wrapped ? 48 : 28);
    }

    private Size StackedColumnsMinimum(double? width = null)
    {
        var left = Math.Max(TextWidth("今日已到账", _config.TodayTextSize, FontWeight.Normal),
            TextWidth(_todayValue.Text ?? "¥0.00", _config.TodayNumberSize, FontWeight.Bold));
        var right = Math.Max(TextWidth("本月已到账", _config.MonthTextSize, FontWeight.Medium),
            TextWidth(_monthValue.Text ?? "¥0.00", _config.MonthNumberSize, FontWeight.Bold));
        var labelHeight = Math.Max(FontHeight(_config.TodayTextSize), FontHeight(_config.MonthTextSize));
        var numberHeight = Math.Max(FontHeight(_config.TodayNumberSize), FontHeight(_config.MonthNumberSize));
        var headerOffset = HeaderMetrics(width ?? Width).ContentOffset;
        return new Size(22 + left + 12 + right, Math.Max(120, headerOffset + labelHeight + LabelNumberGap + numberHeight + 36));
    }

    private Size InlineColumnsMinimum(double? width = null)
    {
        var label = Math.Max(60, Math.Max(TextWidth("今日已到账", _config.TodayTextSize, FontWeight.Normal),
            TextWidth("本月已到账", _config.MonthTextSize, FontWeight.Medium)));
        var todayNumber = Math.Max(60, TextWidth(_todayValue.Text ?? "¥0.00", _config.TodayNumberSize, FontWeight.Bold) + 8);
        var monthNumber = Math.Max(60, TextWidth(_monthValue.Text ?? "¥0.00", _config.MonthNumberSize, FontWeight.Bold) + 8);
        var leftSection = label + 8 + todayNumber;
        var rightSection = label + 8 + monthNumber;
        var todayHeight = Math.Max(FontHeight(_config.TodayTextSize), FontHeight(_config.TodayNumberSize));
        var monthHeight = Math.Max(FontHeight(_config.MonthTextSize), FontHeight(_config.MonthNumberSize));
        var headerOffset = HeaderMetrics(width ?? Width).ContentOffset;
        return new Size(22 + leftSection + 12 + rightSection, Math.Max(90, headerOffset + Math.Max(todayHeight, monthHeight) + 18));
    }

    private Size InlineMinimum(double? width = null)
    {
        var label = Math.Max(60, Math.Max(TextWidth("今日已到账", _config.TodayTextSize, FontWeight.Normal),
            TextWidth("本月已到账", _config.MonthTextSize, FontWeight.Medium)));
        var number = Math.Max(60, Math.Max(TextWidth(_todayValue.Text ?? "¥0.00", _config.TodayNumberSize, FontWeight.Bold),
            TextWidth(_monthValue.Text ?? "¥0.00", _config.MonthNumberSize, FontWeight.Bold)) + 8);
        var todayHeight = Math.Max(FontHeight(_config.TodayTextSize), FontHeight(_config.TodayNumberSize));
        var monthHeight = Math.Max(FontHeight(_config.MonthTextSize), FontHeight(_config.MonthNumberSize));
        var headerOffset = HeaderMetrics(width ?? Width).ContentOffset;
        return new Size(22 + label + 8 + number, Math.Max(100, headerOffset + todayHeight + 4 + monthHeight + 18));
    }

    private Size StackedMinimum(double? width = null)
    {
        var labelHeight = Math.Max(FontHeight(_config.TodayTextSize), FontHeight(_config.MonthTextSize));
        var numberHeight = Math.Max(FontHeight(_config.TodayNumberSize), FontHeight(_config.MonthNumberSize));
        var headerOffset = HeaderMetrics(width ?? BrandMinimumWidth).ContentOffset;
        return new Size(BrandMinimumWidth, Math.Max(110, headerOffset + 2 * (labelHeight + LabelNumberGap + numberHeight) + 20));
    }

    private WidgetLayout LayoutMode(Size size)
    {
        var stackedColumns = StackedColumnsMinimum(size.Width);
        var inlineColumns = InlineColumnsMinimum(size.Width);
        var stackedRows = StackedMinimum(size.Width);
        var inlineRows = InlineMinimum(size.Width);
        if (size.Width >= stackedColumns.Width && size.Height >= stackedColumns.Height)
            return WidgetLayout.StackedColumns;
        if (size.Width >= inlineColumns.Width && size.Height >= inlineColumns.Height)
            return WidgetLayout.InlineColumns;
        if (size.Width >= stackedRows.Width && size.Height >= stackedRows.Height)
            return WidgetLayout.StackedRows;
        if (size.Width >= inlineRows.Width)
            return WidgetLayout.InlineRows;
        return WidgetLayout.StackedRows;
    }

    private Size MinimumSizeFor(Size size) => LayoutMode(size) switch
    {
        WidgetLayout.StackedColumns => StackedColumnsMinimum(size.Width),
        WidgetLayout.InlineColumns => InlineColumnsMinimum(size.Width),
        WidgetLayout.StackedRows => StackedMinimum(size.Width),
        _ => InlineMinimum(size.Width)
    };

    private Size[] MinimumCandidates(double width) => new[]
    {
        StackedColumnsMinimum(width),
        InlineColumnsMinimum(width),
        StackedMinimum(width),
        InlineMinimum(width)
    };

    private double MinimumHeightForWidth(double width)
    {
        var heights = MinimumCandidates(width)
            .Where(candidate => candidate.Width <= width + 0.5)
            .Select(candidate => candidate.Height)
            .ToArray();
        return heights.Length > 0 ? heights.Min() : StackedMinimum(width).Height;
    }

    private double MinimumWidthForHeight(double height, double width)
    {
        var widths = MinimumCandidates(width)
            .Where(candidate => candidate.Height <= height + 0.5)
            .Select(candidate => candidate.Width)
            .ToArray();
        return widths.Length > 0 ? widths.Min() : Math.Max(BrandMinimumWidth, StackedMinimum(width).Width);
    }

    private Size FeasibleMinimumSize(Size proposed)
    {
        var absoluteWidth = Math.Max(BrandMinimumWidth, StackedMinimum(BrandMinimumWidth).Width);
        var absoluteHeight = InlineColumnsMinimum(400).Height;
        var width = Math.Max(absoluteWidth, proposed.Width);
        var height = Math.Max(absoluteHeight, proposed.Height);
        for (var i = 0; i < 3; i++)
        {
            height = Math.Max(height, MinimumHeightForWidth(width));
            width = Math.Max(width, MinimumWidthForHeight(height, width));
        }
        return new Size(width, height);
    }

    private void EnsureUsableSize()
    {
        var minimum = FeasibleMinimumSize(new Size(Width, Height));
        Width = Math.Max(minimum.Width, Width);
        Height = Math.Max(minimum.Height, Height);
    }

    private void ApplyResponsiveLayout()
    {
        var size = new Size(Math.Max(0, Width), Math.Max(0, Height));
        _canvas.Width = size.Width;
        _canvas.Height = size.Height;
        _root.Width = size.Width;
        _root.Height = size.Height;
        var header = HeaderMetrics(size.Width);
        SetFrame(_brand, 11, size.Height - 22, header.Wrapped ? BrandMinimumWidth - 22 : Math.Max(40, size.Width - 90), 14);
        if (header.Wrapped)
        {
            SetFrame(_settingsButton, 11, size.Height - 40, 30, 15);
            SetFrame(_lockButton, 45, size.Height - 40, 30, 15);
        }
        else
        {
            SetFrame(_settingsButton, size.Width - 73, size.Height - 22, 30, 15);
            SetFrame(_lockButton, size.Width - 38, size.Height - 22, 30, 15);
        }
        SetFrame(_status, 10, 3, size.Width - 20, 14);

        var mode = LayoutMode(size);
        var statusTop = 17.0;
        var headerBottom = size.Height - header.ContentOffset;
        var todayLabelHeight = FontHeight(_config.TodayTextSize);
        var monthLabelHeight = FontHeight(_config.MonthTextSize);
        var todayNumberHeight = FontHeight(_config.TodayNumberSize);
        var monthNumberHeight = FontHeight(_config.MonthNumberSize);

        if (mode == WidgetLayout.StackedColumns)
        {
            var leftHalfWidth = (size.Width - 34) / 2;
            var rightX = 11 + leftHalfWidth + 12;
            var labelHeight = Math.Max(todayLabelHeight, monthLabelHeight);
            var numberHeight = Math.Max(todayNumberHeight, monthNumberHeight);
            var blockHeight = labelHeight + LabelNumberGap + numberHeight;
            var blockBottom = statusTop + Math.Max(2, (headerBottom - statusTop - blockHeight) / 2);
            var labelY = blockBottom + numberHeight + LabelNumberGap;
            SetTextAlignment(TextAlignment.Center);
            SetFrame(_todayLabel, 11, labelY, leftHalfWidth, labelHeight);
            SetFrame(_todayValue, 11, blockBottom, leftHalfWidth, numberHeight);
            SetFrame(_monthLabel, rightX, labelY, leftHalfWidth, labelHeight);
            SetFrame(_monthValue, rightX, blockBottom, leftHalfWidth, numberHeight);
        }
        else if (mode == WidgetLayout.InlineColumns)
        {
            var leftHalfWidth = (size.Width - 34) / 2;
            var rightX = 11 + leftHalfWidth + 12;
            var labelWidth = Math.Max(60, Math.Max(
                TextWidth("今日已到账", _config.TodayTextSize, FontWeight.Normal),
                TextWidth("本月已到账", _config.MonthTextSize, FontWeight.Medium)));
            var todayNumberWidth = Math.Max(60, TextWidth(_todayValue.Text ?? "¥0.00", _config.TodayNumberSize, FontWeight.Bold) + 8);
            var monthNumberWidth = Math.Max(60, TextWidth(_monthValue.Text ?? "¥0.00", _config.MonthNumberSize, FontWeight.Bold) + 8);
            var leftSectionWidth = labelWidth + 8 + todayNumberWidth;
            var rightSectionWidth = labelWidth + 8 + monthNumberWidth;
            var leftX = 11 + Math.Max(0, (leftHalfWidth - leftSectionWidth) / 2);
            var actualRightX = rightX + Math.Max(0, (leftHalfWidth - rightSectionWidth) / 2);
            var todayValueX = leftX + labelWidth + 8;
            var monthValueX = actualRightX + labelWidth + 8;
            var todayRowHeight = Math.Max(todayLabelHeight, todayNumberHeight);
            var monthRowHeight = Math.Max(monthLabelHeight, monthNumberHeight);
            var rowHeight = Math.Max(todayRowHeight, monthRowHeight);
            var rowBottom = statusTop + Math.Max(2, (headerBottom - statusTop - rowHeight) / 2);
            SetTextAlignment(TextAlignment.Left);
            SetFrame(_todayLabel, leftX, rowBottom + (rowHeight - todayLabelHeight) / 2, labelWidth, todayLabelHeight);
            SetFrame(_todayValue, todayValueX, rowBottom + (rowHeight - todayNumberHeight) / 2, todayNumberWidth, todayNumberHeight);
            SetFrame(_monthLabel, actualRightX, rowBottom + (rowHeight - monthLabelHeight) / 2, labelWidth, monthLabelHeight);
            SetFrame(_monthValue, monthValueX, rowBottom + (rowHeight - monthNumberHeight) / 2, monthNumberWidth, monthNumberHeight);
        }
        else if (mode == WidgetLayout.StackedRows)
        {
            var contentX = 11.0;
            var contentWidth = size.Width - 22;
            var labelHeight = Math.Max(todayLabelHeight, monthLabelHeight);
            var numberHeight = Math.Max(todayNumberHeight, monthNumberHeight);
            var blockHeight = labelHeight + LabelNumberGap + numberHeight;
            var midpoint = (headerBottom + statusTop) / 2;
            var monthBlockBottom = (statusTop + midpoint) / 2 - blockHeight / 2;
            var todayBlockBottom = (midpoint + headerBottom) / 2 - blockHeight / 2;
            SetTextAlignment(TextAlignment.Center);
            SetFrame(_todayLabel, contentX, todayBlockBottom + numberHeight + LabelNumberGap, contentWidth, labelHeight);
            SetFrame(_todayValue, contentX, todayBlockBottom, contentWidth, numberHeight);
            SetFrame(_monthLabel, contentX, monthBlockBottom + numberHeight + LabelNumberGap, contentWidth, labelHeight);
            SetFrame(_monthValue, contentX, monthBlockBottom, contentWidth, numberHeight);
        }
        else
        {
            var labelWidth = Math.Max(60, Math.Max(
                TextWidth("今日已到账", _config.TodayTextSize, FontWeight.Normal),
                TextWidth("本月已到账", _config.MonthTextSize, FontWeight.Medium)));
            var todayNumberWidth = Math.Max(60, TextWidth(_todayValue.Text ?? "¥0.00", _config.TodayNumberSize, FontWeight.Bold) + 8);
            var monthNumberWidth = Math.Max(60, TextWidth(_monthValue.Text ?? "¥0.00", _config.MonthNumberSize, FontWeight.Bold) + 8);
            var numberWidth = Math.Max(todayNumberWidth, monthNumberWidth);
            var pairWidth = labelWidth + 8 + numberWidth;
            var groupX = Math.Max(11, (size.Width - pairWidth) / 2);
            var valueX = groupX + labelWidth + 8;
            var valueWidth = numberWidth;
            var todayRowHeight = Math.Max(todayLabelHeight, todayNumberHeight);
            var monthRowHeight = Math.Max(monthLabelHeight, monthNumberHeight);
            var midpoint = (headerBottom + statusTop) / 2;
            var monthRowBottom = (statusTop + midpoint) / 2 - monthRowHeight / 2;
            var todayRowBottom = (midpoint + headerBottom) / 2 - todayRowHeight / 2;
            SetTextAlignment(TextAlignment.Left);
            SetFrame(_todayLabel, groupX, todayRowBottom + (todayRowHeight - todayLabelHeight) / 2, labelWidth, todayLabelHeight);
            SetFrame(_todayValue, valueX, todayRowBottom + (todayRowHeight - todayNumberHeight) / 2, valueWidth, todayNumberHeight);
            SetFrame(_monthLabel, groupX, monthRowBottom + (monthRowHeight - monthLabelHeight) / 2, labelWidth, monthLabelHeight);
            SetFrame(_monthValue, valueX, monthRowBottom + (monthRowHeight - monthNumberHeight) / 2, valueWidth, monthNumberHeight);
        }
    }

    private void SetTextAlignment(TextAlignment alignment)
    {
        _todayLabel.TextAlignment = alignment;
        _monthLabel.TextAlignment = alignment;
        _todayValue.TextAlignment = alignment;
        _monthValue.TextAlignment = alignment;
    }

    private void SetFrame(Control control, double x, double bottomY, double width, double height)
    {
        Canvas.SetLeft(control, x);
        Canvas.SetTop(control, Math.Max(0, _canvas.Height - bottomY - height));
        control.Width = Math.Max(0, width);
        control.Height = Math.Max(0, height);
    }

    private void UpdateAmounts()
    {
        var snapshot = SalaryEngine.Calculate(_config, DateTime.Now, _holidays);
        _todayValue.Text = $"¥{snapshot.Today.ToString("F2", CultureInfo.InvariantCulture)}";
        _monthValue.Text = $"¥{snapshot.Month.ToString("F2", CultureInfo.InvariantCulture)}";
        _status.Text = _config.StatusText;
    }

    private void HandleOpened(object? sender, EventArgs e)
    {
        _opened = true;
        PositionWindow();
        ApplyLockState();
        if (!_config.Configured)
            Dispatcher.UIThread.Post(OpenSettings, DispatcherPriority.Background);
    }

    private void PositionWindow()
    {
        var screen = Screens.Primary ?? Screens.All.FirstOrDefault();
        if (screen is null) return;
        var area = screen.WorkingArea;
        var scale = screen.Scaling;
        var pixelWidth = (int)Math.Round(Width * scale);
        var pixelHeight = (int)Math.Round(Height * scale);
        int x;
        int y;
        if (_config.Corner == "custom" && _config.X >= 0 && _config.Y >= 0)
        {
            x = _config.X;
            y = _config.Y;
        }
        else
        {
            x = _config.Corner switch
            {
                "top_left" => area.X + 18,
                "bottom_left" => area.X + 18,
                "bottom_right" => area.Right - pixelWidth - 18,
                _ => area.Right - pixelWidth - 18
            };
            y = _config.Corner switch
            {
                "bottom_left" or "bottom_right" => area.Bottom - pixelHeight - 18,
                _ => area.Y + 18
            };
        }
        x = Math.Clamp(x, area.X, Math.Max(area.X, area.Right - pixelWidth));
        y = Math.Clamp(y, area.Y, Math.Max(area.Y, area.Bottom - pixelHeight));
        Position = new PixelPoint(x, y);
        if (_config.Corner == "custom" && (_config.X != x || _config.Y != y))
        {
            _config.X = x;
            _config.Y = y;
            _config.Save();
        }
    }

    private void PersistGeometrySoon()
    {
        if (!_opened) return;
        _config.X = Position.X;
        _config.Y = Position.Y;
        _config.PanelWidth = Width;
        _config.PanelHeight = Height;
        _config.Corner = "custom";
        _config.Save();
    }

    private ResizeEdges EdgesAt(Point point)
    {
        const double margin = 12;
        var edges = ResizeEdges.None;
        if (point.X <= margin) edges |= ResizeEdges.Left;
        if (point.X >= Width - margin) edges |= ResizeEdges.Right;
        if (point.Y <= margin) edges |= ResizeEdges.Top;
        if (point.Y >= Height - margin) edges |= ResizeEdges.Bottom;
        return edges;
    }

    private void UpdateCursor(Point point)
    {
        if (_config.Locked)
        {
            Cursor = Cursor.Default;
            return;
        }
        var edges = EdgesAt(point);
        Cursor = edges switch
        {
            ResizeEdges.Left | ResizeEdges.Top => new Cursor(StandardCursorType.TopLeftCorner),
            ResizeEdges.Right | ResizeEdges.Top => new Cursor(StandardCursorType.TopRightCorner),
            ResizeEdges.Left | ResizeEdges.Bottom => new Cursor(StandardCursorType.BottomLeftCorner),
            ResizeEdges.Right | ResizeEdges.Bottom => new Cursor(StandardCursorType.BottomRightCorner),
            ResizeEdges.Left or ResizeEdges.Right => new Cursor(StandardCursorType.SizeWestEast),
            ResizeEdges.Top or ResizeEdges.Bottom => new Cursor(StandardCursorType.SizeNorthSouth),
            _ => Cursor.Default
        };
    }

    private void RootPointerMoved(object? sender, PointerEventArgs e)
    {
        var point = e.GetPosition(this);
        UpdateCursor(point);
        if (!_resizing || _config.Locked) return;
        var current = this.PointToScreen(point);
        var dx = (current.X - _initialPointer.X) / RenderScaling;
        var dy = (current.Y - _initialPointer.Y) / RenderScaling;
        var width = _initialSize.Width;
        var height = _initialSize.Height;
        if (_resizeEdges.HasFlag(ResizeEdges.Right)) width = _initialSize.Width + dx;
        if (_resizeEdges.HasFlag(ResizeEdges.Left)) width = _initialSize.Width - dx;
        if (_resizeEdges.HasFlag(ResizeEdges.Bottom)) height = _initialSize.Height + dy;
        if (_resizeEdges.HasFlag(ResizeEdges.Top)) height = _initialSize.Height - dy;
        width = Math.Clamp(width, 40, 500);
        height = Math.Clamp(height, 40, 360);
        var minimum = FeasibleMinimumSize(new Size(width, height));
        width = Math.Min(500, Math.Max(minimum.Width, width));
        height = Math.Min(360, Math.Max(minimum.Height, height));
        if (_resizeEdges.HasFlag(ResizeEdges.Left))
            Position = new PixelPoint(_initialPosition.X + (int)Math.Round((_initialSize.Width - width) * RenderScaling), Position.Y);
        if (_resizeEdges.HasFlag(ResizeEdges.Top))
            Position = new PixelPoint(Position.X, _initialPosition.Y + (int)Math.Round((_initialSize.Height - height) * RenderScaling));
        Width = width;
        Height = height;
        e.Handled = true;
    }

    private void RootPointerPressed(object? sender, PointerPressedEventArgs e)
    {
        var point = e.GetPosition(this);
        var properties = e.GetCurrentPoint(this).Properties;
        if (properties.IsRightButtonPressed) return;
        if (!properties.IsLeftButtonPressed) return;
        if (!_config.Locked)
        {
            var edges = EdgesAt(point);
            if (edges != ResizeEdges.None)
            {
                _resizeEdges = edges;
                _resizing = true;
                _initialPosition = Position;
                _initialSize = new Size(Width, Height);
                _initialPointer = this.PointToScreen(point);
                e.Pointer.Capture(_root);
                e.Handled = true;
                return;
            }
        }
        BeginMoveDrag(e);
    }

    private void RootPointerReleased(object? sender, PointerReleasedEventArgs e)
    {
        if (!_resizing) return;
        _resizing = false;
        _resizeEdges = ResizeEdges.None;
        e.Pointer.Capture(null);
        PersistGeometrySoon();
    }

    private void HandleClosing(object? sender, WindowClosingEventArgs e)
    {
        if (_config.Locked && !_closingAfterUnlock)
        {
            e.Cancel = true;
            return;
        }
        _config.Save();
    }

    private async Task RefreshHolidaysAsync()
    {
        var year = DateTime.Now.Year;
        var results = await Task.WhenAll(HolidayStore.RefreshAsync(year), HolidayStore.RefreshAsync(year + 1));
        await Dispatcher.UIThread.InvokeAsync(() =>
        {
            foreach (var result in results)
                if (result is not null) _holidays.Merge(result);
            _settingsWindow?.UpdateHolidayStatus(HolidayStatusText);
            UpdateAmounts();
        });
    }

    public void Quit()
    {
        if (_config.Locked) return;
        _closingAfterUnlock = true;
        Close();
    }

    internal bool SettingsVisible => _settingsWindow?.IsVisible == true;

    internal void OpenSettingsForTest() => OpenSettings();

    internal void CloseForTest()
    {
        _closingAfterUnlock = true;
        Close();
    }

    internal bool ValidateHeaderWrap()
    {
        var originalWidth = Width;
        var originalHeight = Height;
        Width = BrandMinimumWidth;
        Height = 180;
        ApplyResponsiveLayout();
        var settingsTop = Canvas.GetTop(_settingsButton);
        var brandTop = Canvas.GetTop(_brand);
        var wrapped = HeaderMetrics(Width).Wrapped
            && settingsTop > brandTop
            && Canvas.GetTop(_lockButton) == settingsTop
            && Canvas.GetLeft(_lockButton) + _lockButton.Width <= Width;
        Width = originalWidth;
        Height = originalHeight;
        ApplyResponsiveLayout();
        return wrapped;
    }
}