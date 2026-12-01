using Avalonia;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Styling;
using Avalonia.Themes.Fluent;
using Avalonia.Threading;

namespace WorkMotivator;

public sealed class App : Application
{
    public override void Initialize()
    {
        Styles.Add(new FluentTheme());
    }

    public override void OnFrameworkInitializationCompleted()
    {
        if (ApplicationLifetime is IClassicDesktopStyleApplicationLifetime desktop)
        {
            var config = SalaryConfig.Load();
            var holidays = HolidayStore.Bundled();
            var window = new MainWindow(config, holidays);
            desktop.MainWindow = window;
            window.Show();
            if (Environment.GetCommandLineArgs().Contains("--self-test"))
            {
                _ = Task.Run(async () =>
                {
                    await Task.Delay(1200);
                    await Dispatcher.UIThread.InvokeAsync(() =>
                    {
                        window.OpenSettingsForTest();
                        var headerWrap = window.ValidateHeaderWrap();
                        Console.WriteLine($"WIN_UI_SELF_TEST main={window.ClientSize.Width}x{window.ClientSize.Height} settings={window.SettingsVisible} holidays={holidays.AvailableYears.Count} headerWrap={headerWrap}");
                        window.CloseForTest();
                    });
                });
            }
        }
        base.OnFrameworkInitializationCompleted();
    }
}