using System.Net.Http.Json;
using System.Text.Json.Serialization;

namespace WorkMotivator;

file sealed class HolidayResponse
{
    [JsonPropertyName("year")] public int Year { get; set; }
    [JsonPropertyName("days")] public List<RemoteHolidayDay> Days { get; set; } = new();
}

file sealed class RemoteHolidayDay
{
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("date")] public string Date { get; set; } = "";
    [JsonPropertyName("isOffDay")] public bool IsOffDay { get; set; }
}

public static class HolidayStore
{
    private static readonly HttpClient Client = CreateClient();
    private static readonly string CacheDirectory = Path.Combine(SalaryConfig.DataDirectory, "Holidays");

    private static HttpClient CreateClient()
    {
        var client = new HttpClient { Timeout = TimeSpan.FromSeconds(12) };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("WorkMotivator/1.0");
        return client;
    }

    public static HolidayCalendar Bundled()
    {
        var calendar = new HolidayCalendar();
        Add(calendar,
            new[]
            {
                "2026-01-01", "2026-01-02", "2026-01-03",
                "2026-02-15", "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19",
                "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23",
                "2026-04-04", "2026-04-05", "2026-04-06",
                "2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05",
                "2026-06-19", "2026-06-20", "2026-06-21",
                "2026-09-25", "2026-09-26", "2026-09-27",
                "2026-10-01", "2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06", "2026-10-07"
            },
            new[] { "2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09", "2026-09-20", "2026-10-10" });
        Add(calendar,
            new[]
            {
                "2027-01-01", "2027-01-02", "2027-01-03",
                "2027-02-05", "2027-02-06", "2027-02-07", "2027-02-08", "2027-02-09",
                "2027-02-10", "2027-02-11", "2027-02-12", "2027-02-13",
                "2027-04-03", "2027-04-04", "2027-04-05",
                "2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04", "2027-05-05",
                "2027-06-09", "2027-09-15",
                "2027-10-01", "2027-10-02", "2027-10-03", "2027-10-04", "2027-10-05", "2027-10-06", "2027-10-07"
            },
            new[] { "2027-01-31", "2027-02-14", "2027-05-08", "2027-09-26", "2027-10-09" });
        return calendar;
    }

    private static void Add(HolidayCalendar calendar, IEnumerable<string> offDays, IEnumerable<string> workDays)
    {
        foreach (var date in offDays) calendar.Days[date] = new HolidayDay { Name = "法定节假日", IsOffDay = true };
        foreach (var date in workDays) calendar.Days[date] = new HolidayDay { Name = "调休上班", IsOffDay = false };
    }

    public static HolidayCalendar LoadCached(IEnumerable<int> years)
    {
        var result = new HolidayCalendar();
        foreach (var year in years)
        {
            var path = Path.Combine(CacheDirectory, $"{year}.json");
            try
            {
                if (!File.Exists(path)) continue;
                var parsed = Parse(File.ReadAllText(path));
                if (parsed is not null) result.Merge(parsed);
            }
            catch
            {
                // Ignore a corrupt cache and keep using bundled data.
            }
        }
        return result;
    }

    public static async Task<HolidayCalendar?> RefreshAsync(int year)
    {
        try
        {
            var url = $"https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json";
            var json = await Client.GetStringAsync(url);
            var calendar = Parse(json);
            if (calendar is null) return null;
            Directory.CreateDirectory(CacheDirectory);
            File.WriteAllText(Path.Combine(CacheDirectory, $"{year}.json"), json);
            return calendar;
        }
        catch
        {
            return null;
        }
    }

    private static HolidayCalendar? Parse(string json)
    {
        try
        {
            var response = System.Text.Json.JsonSerializer.Deserialize<HolidayResponse>(json);
            if (response is null) return null;
            var calendar = new HolidayCalendar();
            foreach (var day in response.Days)
                calendar.Days[day.Date] = new HolidayDay { Name = day.Name, IsOffDay = day.IsOffDay };
            return calendar;
        }
        catch
        {
            return null;
        }
    }
}