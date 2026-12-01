namespace WorkMotivator;

public sealed class HolidayDay
{
    public string Name { get; init; } = "";
    public bool IsOffDay { get; init; }
}

public sealed class HolidayCalendar
{
    public Dictionary<string, HolidayDay> Days { get; } = new();

    public void Merge(HolidayCalendar other)
    {
        foreach (var pair in other.Days) Days[pair.Key] = pair.Value;
    }

    public HolidayDay? Status(DateTime date) => Days.GetValueOrDefault(SalaryEngine.DateKey(date));

    public HashSet<int> AvailableYears => Days.Keys
        .Select(key => int.TryParse(key[..4], out var year) ? year : 0)
        .Where(year => year > 0)
        .ToHashSet();

    public static HolidayCalendar Empty => new();
}

public sealed class EarningsSnapshot
{
    public double Today { get; init; }
    public double Month { get; init; }
    public double ProjectedMonth { get; init; }
    public double PerSecond { get; init; }
    public double TodayProgress { get; init; }
    public double MonthProgress { get; init; }
    public bool IsWorkday { get; init; }
    public bool IsWorking { get; init; }
    public double SecondsToStart { get; init; }
    public double SecondsToEnd { get; init; }
}

public static class SalaryEngine
{
    public static bool TryMinutes(string value, out int minutes)
    {
        minutes = 0;
        var parts = value.Split(':');
        if (parts.Length != 2 || !int.TryParse(parts[0], out var hour) || !int.TryParse(parts[1], out var minute)
            || hour is < 0 or > 23 || minute is < 0 or > 59) return false;
        minutes = hour * 60 + minute;
        return true;
    }

    public static string DateKey(DateTime date) => date.ToString("yyyy-MM-dd");
    public static string MonthKey(DateTime date) => date.ToString("yyyy-MM");

    public static bool IsWorkday(SalaryConfig config, DateTime day, HolidayCalendar? holidays = null)
    {
        var holiday = holidays?.Status(day);
        if (holiday is not null) return !holiday.IsOffDay;
        var mondayBased = ((int)day.DayOfWeek + 6) % 7;
        return config.Workdays.Contains(mondayBased);
    }

    public static int DaysInMonth(DateTime date) => DateTime.DaysInMonth(date.Year, date.Month);

    public static int WorkdaysInMonth(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
        => Enumerable.Range(1, DaysInMonth(date))
            .Count(day => IsWorkday(config, new DateTime(date.Year, date.Month, day), holidays));

    public static double LeaveDays(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
        => Math.Min(config.LeaveDays(MonthKey(date)), WorkdaysInMonth(config, date, holidays));

    public static double BaseProjection(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
    {
        var payable = WorkdaysInMonth(config, date, holidays);
        if (payable == 0) return 0;
        var unpaid = config.LeavePaid(MonthKey(date)) ? 0 : LeaveDays(config, date, holidays);
        var paidDays = payable - unpaid;
        return config.SalaryMode == "monthly"
            ? config.Salary * paidDays / payable
            : config.Salary * paidDays;
    }

    public static double ProjectedMonth(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
    {
        var payable = WorkdaysInMonth(config, date, holidays);
        var actual = payable - LeaveDays(config, date, holidays);
        var meal = config.MealEnabled ? config.MealAllowance * actual : 0;
        return BaseProjection(config, date, holidays) + meal;
    }

    public static double DailyRate(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
    {
        var payable = WorkdaysInMonth(config, date, holidays);
        return payable == 0 ? 0 : BaseProjection(config, date, holidays) / payable;
    }

    public static double MealUnit(SalaryConfig config, DateTime date, HolidayCalendar? holidays = null)
    {
        if (!config.MealEnabled) return 0;
        var payable = WorkdaysInMonth(config, date, holidays);
        if (payable == 0) return 0;
        var actual = payable - LeaveDays(config, date, holidays);
        return config.MealAllowance * actual / payable;
    }

    public static (DateTime Start, DateTime End) ShiftBounds(SalaryConfig config, DateTime day)
    {
        TryMinutes(config.StartTime, out var startMinutes);
        TryMinutes(config.EndTime, out var endMinutes);
        var beginning = day.Date;
        return (beginning.AddMinutes(startMinutes), beginning.AddMinutes(endMinutes));
    }

    public static double WorkedFraction(SalaryConfig config, DateTime day, DateTime now, HolidayCalendar? holidays = null)
    {
        if (!IsWorkday(config, day, holidays)) return 0;
        var (start, end) = ShiftBounds(config, day);
        if (now <= start) return 0;
        if (now >= end) return 1;
        return (now - start).TotalSeconds / (end - start).TotalSeconds;
    }

    public static double MealFraction(SalaryConfig config, DateTime day, DateTime now, HolidayCalendar? holidays = null)
    {
        if (!config.MealEnabled || !IsWorkday(config, day, holidays) || !TryMinutes(config.MealTime, out var minutes)) return 0;
        return now >= day.Date.AddMinutes(minutes) ? 1 : 0;
    }

    public static EarningsSnapshot Calculate(SalaryConfig config, DateTime now, HolidayCalendar? holidays = null)
    {
        var rate = DailyRate(config, now, holidays);
        var meal = MealUnit(config, now, holidays);
        var todayFraction = WorkedFraction(config, now, now, holidays);
        var todayMealFraction = MealFraction(config, now, now, holidays);
        var monthAmount = 0.0;
        for (var dayNumber = 1; dayNumber <= now.Day; dayNumber++)
        {
            var date = new DateTime(now.Year, now.Month, dayNumber);
            monthAmount += rate * WorkedFraction(config, date, now, holidays);
            monthAmount += meal * MealFraction(config, date, now, holidays);
        }
        var (start, end) = ShiftBounds(config, now);
        var workday = IsWorkday(config, now, holidays);
        var working = workday && now >= start && now < end;
        var shiftSeconds = (end - start).TotalSeconds;
        var projection = ProjectedMonth(config, now, holidays);
        return new EarningsSnapshot
        {
            Today = rate * todayFraction + meal * todayMealFraction,
            Month = monthAmount,
            ProjectedMonth = projection,
            PerSecond = working ? rate / shiftSeconds : 0,
            TodayProgress = todayFraction,
            MonthProgress = projection == 0 ? 0 : Math.Min(monthAmount / projection, 1),
            IsWorkday = workday,
            IsWorking = working,
            SecondsToStart = Math.Max((start - now).TotalSeconds, 0),
            SecondsToEnd = Math.Max((end - now).TotalSeconds, 0)
        };
    }
}