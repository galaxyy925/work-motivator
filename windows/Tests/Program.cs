using System.Text.Json;
using WorkMotivator;

var checks = 0;

void Check(bool condition, string message)
{
    checks++;
    if (!condition) throw new Exception(message);
}

void Expect(double actual, double expected, string message, double tolerance = 0.000001)
    => Check(Math.Abs(actual - expected) <= tolerance, $"{message}: 实际 {actual}，预期 {expected}");

DateTime MakeDate(int year, int month, int day, int hour, int minute = 0)
    => new(year, month, day, hour, minute, 0);

var monthly = new SalaryConfig { Salary = 22000, Configured = true, MealEnabled = false };
Check(SalaryEngine.WorkdaysInMonth(monthly, MakeDate(2026, 4, 1, 12)) == 22, "2026 年 4 月应有 22 个工作日");

var result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 1, 12));
Expect(result.Today, 1000.0 / 3, "首日中午今日工资");
Expect(result.Month, 1000.0 / 3, "首日中午本月工资");
Expect(result.TodayProgress, 1.0 / 3, "今日工时进度");

result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 2, 12));
Expect(result.Month, 1000 + 1000.0 / 3, "累计前一工作日");
result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 2, 8));
Expect(result.Today, 0, "上班前今日工资");
Expect(result.Month, 1000, "上班前保留此前工资");
result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 2, 19));
Expect(result.Today, 1000, "下班后整日工资");
Expect(result.Month, 2000, "下班后本月工资");
result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 4, 12));
Expect(result.Today, 0, "周末不累计");
Expect(result.Month, 3000, "周末保留此前工资");

var daily = new SalaryConfig { SalaryMode = "daily", Salary = 500, MealEnabled = false };
result = SalaryEngine.Calculate(daily, MakeDate(2026, 4, 2, 13, 30));
Expect(result.Today, 250, "日薪半天工资");
Expect(result.Month, 750, "日薪本月工资");
Expect(result.ProjectedMonth, 11000, "日薪本月预计");

var weekend = new SalaryConfig
{
    SalaryMode = "daily", Salary = 600, StartTime = "10:00", EndTime = "16:00",
    Workdays = new List<int> { 5, 6 }, MealEnabled = false
};
result = SalaryEngine.Calculate(weekend, MakeDate(2026, 4, 4, 13));
Expect(result.Today, 300, "自定义工作日和工时");

var meal = new SalaryConfig { SalaryMode = "daily", Salary = 500 };
result = SalaryEngine.Calculate(meal, MakeDate(2026, 4, 1, 11, 59));
Expect(result.Today, 500.0 * 179.0 / 540.0, "午餐前仅累计工资");
result = SalaryEngine.Calculate(meal, MakeDate(2026, 4, 1, 12));
Expect(result.Today, 500.0 / 3 + 20, "中午计入默认餐补");
result = SalaryEngine.Calculate(meal, MakeDate(2026, 4, 2, 13, 30));
Expect(result.Today, 270, "日薪与餐补同时累计");
Expect(result.Month, 790, "本月包含前一日餐补");

var holidays = new HolidayCalendar();
holidays.Days["2026-04-01"] = new HolidayDay { Name = "测试节假日", IsOffDay = true };
holidays.Days["2026-04-04"] = new HolidayDay { Name = "调休上班", IsOffDay = false };
result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 1, 12), holidays);
Expect(result.Today, 0, "法定节假日不累计");
result = SalaryEngine.Calculate(monthly, MakeDate(2026, 4, 4, 12), holidays);
Expect(result.Today, 1000.0 / 3, "调休周末累计工资");

var leave = new SalaryConfig { Salary = 22000, MealEnabled = false };
leave.MonthlyLeaveDays["2026-04"] = 2;
Expect(SalaryEngine.ProjectedMonth(leave, MakeDate(2026, 4, 1, 12)), 22000, "默认带薪休假");
leave.MonthlyLeavePaid["2026-04"] = false;
Expect(SalaryEngine.ProjectedMonth(leave, MakeDate(2026, 4, 1, 12)), 20000, "无薪休假扣减");

var bundled = HolidayStore.Bundled();
Check(bundled.Status(MakeDate(2026, 5, 1, 12))?.IsOffDay == true, "内置劳动节");
Check(bundled.Status(MakeDate(2026, 5, 9, 12))?.IsOffDay == false, "内置调休工作日");

var appearance = new SalaryConfig
{
    BackgroundHex = "#234567", BackgroundOpacity = 0.90, TextHex = "#F8F8F8", TextOpacity = 0.85,
    NumberHex = "#FF8800", StatusText = "自定义测试文案", StatusTextHex = "#ABCDEF",
    PanelWidth = 260, PanelHeight = 160
};
var json = JsonSerializer.Serialize(appearance);
var roundTrip = JsonSerializer.Deserialize<SalaryConfig>(json)!;
Check(roundTrip.BackgroundHex == appearance.BackgroundHex && roundTrip.PanelWidth == 260 && roundTrip.StatusText == appearance.StatusText,
    "配置序列化往返");
roundTrip.Validate();

Console.WriteLine($"Windows 工资计算与配置测试通过：{checks} 项检查");