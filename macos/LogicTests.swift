import Foundation

enum LogicTests {
    static var checks = 0

    static func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        SalaryEngine.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write("测试失败：\(message)\n".data(using: .utf8)!)
        exit(1)
    }

    static func expect(_ actual: Double, _ expected: Double, _ name: String, tolerance: Double = 0.000001) {
        checks += 1
        guard abs(actual - expected) <= tolerance else {
            fail("\(name)：实际 \(actual)，预期 \(expected)")
        }
    }

    static func runAll() {
        FileHandle.standardError.write("开始执行 macOS 逻辑测试\n".data(using: .utf8)!)
        var monthly = SalaryConfig()
        monthly.salary = 22000
        monthly.configured = true
        monthly.mealEnabled = false

        let aprilDays = SalaryEngine.workdaysInMonth(monthly, containing: makeDate(2026, 4, 1, 12))
        FileHandle.standardError.write("基础工作日完成\n".data(using: .utf8)!)
        checks += 1
        if aprilDays != 22 { fail("2026 年 4 月应有 22 个工作日") }

        var result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 1, 12))
        FileHandle.standardError.write("首日计算完成\n".data(using: .utf8)!)
        expect(result.today, 1000.0 / 3, "首日中午今日工资")
        expect(result.month, 1000.0 / 3, "首日中午本月工资")
        expect(result.todayProgress, 1.0 / 3, "今日工时进度")

        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 2, 12))
        expect(result.today, 1000.0 / 3, "次日中午今日工资")
        expect(result.month, 1000 + 1000.0 / 3, "累计前一工作日")

        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 2, 8))
        expect(result.today, 0, "上班前今日工资")
        expect(result.month, 1000, "上班前保留此前工资")

        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 2, 19))
        expect(result.today, 1000, "下班后整日工资")
        expect(result.month, 2000, "下班后本月工资")

        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 4, 12))
        expect(result.today, 0, "周末不累计今日工资")
        expect(result.month, 3000, "周末保留此前工资")

        var daily = SalaryConfig()
        daily.salaryMode = "daily"
        daily.salary = 500
        daily.mealEnabled = false
        result = SalaryEngine.calculate(daily, now: makeDate(2026, 4, 2, 13, 30))
        expect(result.today, 250, "日薪半天工资")
        expect(result.month, 750, "日薪本月工资")
        expect(result.projectedMonth, 11000, "日薪本月预计")

        var weekend = SalaryConfig()
        weekend.salaryMode = "daily"
        weekend.salary = 600
        weekend.startTime = "10:00"
        weekend.endTime = "16:00"
        weekend.workdays = [5, 6]
        weekend.mealEnabled = false
        result = SalaryEngine.calculate(weekend, now: makeDate(2026, 4, 4, 13))
        expect(result.today, 300, "自定义工作日和工时")

        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 5, 1, 12))
        let mayDays = SalaryEngine.workdaysInMonth(monthly, containing: makeDate(2026, 5, 1, 12))
        expect(result.month, 22000.0 / Double(mayDays) / 3, "跨月重新计算")

        var meal = SalaryConfig()
        meal.salaryMode = "daily"
        meal.salary = 500
        result = SalaryEngine.calculate(meal, now: makeDate(2026, 4, 1, 11, 59))
        expect(result.today, 500.0 * 179.0 / 540.0, "中午前仅累计工资")
        result = SalaryEngine.calculate(meal, now: makeDate(2026, 4, 1, 12))
        expect(result.today, 500.0 / 3 + 20, "工作日中午默认餐补20元")
        result = SalaryEngine.calculate(meal, now: makeDate(2026, 4, 2, 13, 30))
        expect(result.today, 270, "日薪与餐补同时累计")
        expect(result.month, 790, "本月累计包含前一日餐补")

        var holidays = HolidayCalendar()
        holidays.days["2026-04-01"] = HolidayDay(name: "测试节假日", isOffDay: true)
        holidays.days["2026-04-04"] = HolidayDay(name: "调休上班", isOffDay: false)
        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 1, 12), holidays: holidays)
        expect(result.today, 0, "法定节假日不累计出勤工资")
        result = SalaryEngine.calculate(monthly, now: makeDate(2026, 4, 4, 12), holidays: holidays)
        expect(result.today, 1000.0 / 3, "调休周末按工作日累计")

        var leave = monthly
        leave.monthlyLeaveDays["2026-04"] = 2
        expect(SalaryEngine.projectedMonth(leave, containing: makeDate(2026, 4, 1, 12)), 22000, "默认带薪休假不扣月薪")
        result = SalaryEngine.calculate(leave, now: makeDate(2026, 4, 1, 12))
        expect(result.today, 1000.0 / 3, "带薪休假保持正常日薪")
        leave.monthlyLeavePaid["2026-04"] = false
        expect(SalaryEngine.projectedMonth(leave, containing: makeDate(2026, 4, 1, 12)), 20000, "无薪休假按日扣减月薪")
        result = SalaryEngine.calculate(leave, now: makeDate(2026, 4, 1, 12))
        expect(result.today, 20000.0 / 22 / 3, "休假扣款按月均摊")

        let bundled = HolidayStore.bundled()
        checks += 1
        if bundled.dayStatus(for: makeDate(2026, 5, 1, 12))?.isOffDay != true { fail("内置2026劳动节") }
        checks += 1
        if bundled.dayStatus(for: makeDate(2026, 5, 9, 12))?.isOffDay != false { fail("内置2026调休工作日") }

        var appearance = SalaryConfig()
        appearance.backgroundHex = "#234567"
        appearance.backgroundOpacity = 0.90
        appearance.textHex = "#F8F8F8"
        appearance.textOpacity = 0.85
        appearance.numberHex = "#FF8800"
        appearance.statusText = "自定义测试文案"
        appearance.statusTextHex = "#ABCDEF"
        appearance.panelWidth = 260
        appearance.panelHeight = 160
        let testConfigURL = FileManager.default.temporaryDirectory.appendingPathComponent("salary-widget-tests.json")
        try! appearance.save(to: testConfigURL)
        checks += 1
        if SalaryConfig.load(from: testConfigURL) != appearance { fail("外观配置保存后应完整读取") }
        try? FileManager.default.removeItem(at: testConfigURL)

        print("原生工资计算与配置测试通过：\(checks) 项检查")
    }
}
