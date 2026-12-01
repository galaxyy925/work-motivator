using System.Text.Json;
using System.Text.Json.Serialization;

namespace WorkMotivator;

public sealed class SalaryConfig
{
    [JsonPropertyName("salary_mode")] public string SalaryMode { get; set; } = "monthly";
    [JsonPropertyName("salary")] public double Salary { get; set; } = 10000;
    [JsonPropertyName("start_time")] public string StartTime { get; set; } = "09:00";
    [JsonPropertyName("end_time")] public string EndTime { get; set; } = "18:00";
    [JsonPropertyName("workdays")] public List<int> Workdays { get; set; } = new() { 0, 1, 2, 3, 4 };
    [JsonPropertyName("corner")] public string Corner { get; set; } = "top_right";
    [JsonPropertyName("x")] public int X { get; set; } = -1;
    [JsonPropertyName("y")] public int Y { get; set; } = -1;
    [JsonPropertyName("configured")] public bool Configured { get; set; }
    [JsonPropertyName("locked")] public bool Locked { get; set; } = true;
    [JsonPropertyName("background_color")] public string BackgroundHex { get; set; } = "#101010";
    [JsonPropertyName("background_opacity")] public double BackgroundOpacity { get; set; } = 0.90;
    [JsonPropertyName("text_color")] public string TextHex { get; set; } = "#FFFFFF";
    [JsonPropertyName("text_opacity")] public double TextOpacity { get; set; } = 1.0;
    [JsonPropertyName("number_color")] public string NumberHex { get; set; } = "#FF9429";
    [JsonPropertyName("meal_enabled")] public bool MealEnabled { get; set; } = true;
    [JsonPropertyName("meal_allowance")] public double MealAllowance { get; set; } = 20;
    [JsonPropertyName("meal_time")] public string MealTime { get; set; } = "12:00";
    [JsonPropertyName("monthly_leave_days")] public Dictionary<string, double> MonthlyLeaveDays { get; set; } = new();
    [JsonPropertyName("monthly_leave_paid")] public Dictionary<string, bool> MonthlyLeavePaid { get; set; } = new();
    [JsonPropertyName("today_text_size")] public double TodayTextSize { get; set; } = 10;
    [JsonPropertyName("today_number_size")] public double TodayNumberSize { get; set; } = 17;
    [JsonPropertyName("month_text_size")] public double MonthTextSize { get; set; } = 12;
    [JsonPropertyName("month_number_size")] public double MonthNumberSize { get; set; } = 19;
    [JsonPropertyName("today_text_color")] public string TodayTextHex { get; set; } = "#FFFFFF";
    [JsonPropertyName("today_number_color")] public string TodayNumberHex { get; set; } = "#FF9429";
    [JsonPropertyName("month_text_color")] public string MonthTextHex { get; set; } = "#FFFFFF";
    [JsonPropertyName("month_number_color")] public string MonthNumberHex { get; set; } = "#FF9429";
    [JsonPropertyName("status_text")] public string StatusText { get; set; } = "今天也在认真积累";
    [JsonPropertyName("status_text_color")] public string StatusTextHex { get; set; } = "#FFFFFF";
    [JsonPropertyName("panel_width")] public double PanelWidth { get; set; } = 200;
    [JsonPropertyName("panel_height")] public double PanelHeight { get; set; } = 180;

    [JsonIgnore] public static string DataDirectory =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "WorkMotivator");

    [JsonIgnore] public static string ConfigPath => Path.Combine(DataDirectory, "config.json");

    private static string LegacyConfigPath =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "牛马打气站", "config.json");

    public static SalaryConfig Load()
    {
        try
        {
            if (!File.Exists(ConfigPath) && File.Exists(LegacyConfigPath))
            {
                Directory.CreateDirectory(DataDirectory);
                File.Copy(LegacyConfigPath, ConfigPath, true);
            }
            if (!File.Exists(ConfigPath)) return new SalaryConfig();
            var config = JsonSerializer.Deserialize<SalaryConfig>(File.ReadAllText(ConfigPath));
            if (config is null) return new SalaryConfig();
            config.BackgroundOpacity = Math.Max(0.85, config.BackgroundOpacity);
            config.PanelWidth = Math.Max(120, config.PanelWidth);
            config.PanelHeight = Math.Max(120, config.PanelHeight);
            config.Validate();
            return config;
        }
        catch
        {
            return new SalaryConfig();
        }
    }

    public void Save()
    {
        Directory.CreateDirectory(DataDirectory);
        var json = JsonSerializer.Serialize(this, new JsonSerializerOptions { WriteIndented = true });
        var temp = ConfigPath + ".tmp";
        File.WriteAllText(temp, json);
        File.Move(temp, ConfigPath, true);
    }

    public void Validate()
    {
        if (SalaryMode is not ("monthly" or "daily")) throw new ArgumentException("计薪方式不正确");
        if (!(Salary > 0) || double.IsNaN(Salary) || double.IsInfinity(Salary)) throw new ArgumentException("薪资金额必须大于 0");
        if (!SalaryEngine.TryMinutes(StartTime, out var start) || !SalaryEngine.TryMinutes(EndTime, out var end) || end <= start)
            throw new ArgumentException("时间请使用 HH:MM，且下班时间要晚于上班时间");
        if (Workdays.Count == 0 || Workdays.Distinct().Count() != Workdays.Count || Workdays.Any(day => day is < 0 or > 6))
            throw new ArgumentException("请至少选择一个有效的工作日");
        if (BackgroundOpacity is < 0.85 or > 1 || TextOpacity is < 0.2 or > 1)
            throw new ArgumentException("透明度超出可用范围");
        if (MealAllowance < 0 || !SalaryEngine.TryMinutes(MealTime, out _))
            throw new ArgumentException("餐补金额或到账时间不正确");
        if (MonthlyLeaveDays.Values.Any(value => value < 0 || value > 31))
            throw new ArgumentException("每月休假天数需在 0–31 天之间");
        if (TodayTextSize is < 8 or > 22 || MonthTextSize is < 8 or > 22 ||
            TodayNumberSize is < 12 or > 30 || MonthNumberSize is < 12 or > 30)
            throw new ArgumentException("字体大小超出可用范围");
        if (StatusText.Length > 40) throw new ArgumentException("下方文案最多填写 40 个字符");
        if (PanelWidth is < 40 or > 500 || PanelHeight is < 40 or > 360)
            throw new ArgumentException("面板尺寸超出可用范围");
    }

    public double LeaveDays(string monthKey) => MonthlyLeaveDays.GetValueOrDefault(monthKey);
    public bool LeavePaid(string monthKey) => MonthlyLeavePaid.GetValueOrDefault(monthKey, true);

    public SalaryConfig Clone()
        => JsonSerializer.Deserialize<SalaryConfig>(JsonSerializer.Serialize(this))!;
}