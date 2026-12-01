import Foundation

struct SalaryConfig: Codable, Equatable {
    var salaryMode: String = "monthly"
    var salary: Double = 10000
    var startTime: String = "09:00"
    var endTime: String = "18:00"
    var workdays: [Int] = [0, 1, 2, 3, 4]
    var corner: String = "top_right"
    var x: Int = -1
    var y: Int = -1
    var configured: Bool = false
    var locked: Bool = true
    var backgroundHex: String = "#101010"
    var backgroundOpacity: Double = 0.90
    var textHex: String = "#FFFFFF"
    var textOpacity: Double = 1.0
    var numberHex: String = "#FF9429"
    var mealEnabled: Bool = true
    var mealAllowance: Double = 20
    var mealTime: String = "12:00"
    var monthlyLeaveDays: [String: Double] = [:]
    var monthlyLeavePaid: [String: Bool] = [:]
    var todayTextSize: Double = 10
    var todayNumberSize: Double = 17
    var monthTextSize: Double = 12
    var monthNumberSize: Double = 19
    var todayTextHex: String = "#FFFFFF"
    var todayNumberHex: String = "#FF9429"
    var monthTextHex: String = "#FFFFFF"
    var monthNumberHex: String = "#FF9429"
    var statusText: String = "今天也在认真积累"
    var statusTextHex: String = "#FFFFFF"
    var panelWidth: Double = 200
    var panelHeight: Double = 180

    init() {}

    enum CodingKeys: String, CodingKey {
        case salaryMode = "salary_mode"
        case salary
        case startTime = "start_time"
        case endTime = "end_time"
        case workdays
        case corner
        case x
        case y
        case configured
        case locked
        case backgroundHex = "background_color"
        case backgroundOpacity = "background_opacity"
        case textHex = "text_color"
        case textOpacity = "text_opacity"
        case numberHex = "number_color"
        case mealEnabled = "meal_enabled"
        case mealAllowance = "meal_allowance"
        case mealTime = "meal_time"
        case monthlyLeaveDays = "monthly_leave_days"
        case monthlyLeavePaid = "monthly_leave_paid"
        case todayTextSize = "today_text_size"
        case todayNumberSize = "today_number_size"
        case monthTextSize = "month_text_size"
        case monthNumberSize = "month_number_size"
        case todayTextHex = "today_text_color"
        case todayNumberHex = "today_number_color"
        case monthTextHex = "month_text_color"
        case monthNumberHex = "month_number_color"
        case statusText = "status_text"
        case statusTextHex = "status_text_color"
        case panelWidth = "panel_width"
        case panelHeight = "panel_height"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        salaryMode = try values.decodeIfPresent(String.self, forKey: .salaryMode) ?? "monthly"
        salary = try values.decodeIfPresent(Double.self, forKey: .salary) ?? 10000
        startTime = try values.decodeIfPresent(String.self, forKey: .startTime) ?? "09:00"
        endTime = try values.decodeIfPresent(String.self, forKey: .endTime) ?? "18:00"
        workdays = try values.decodeIfPresent([Int].self, forKey: .workdays) ?? [0, 1, 2, 3, 4]
        corner = try values.decodeIfPresent(String.self, forKey: .corner) ?? "top_right"
        x = try values.decodeIfPresent(Int.self, forKey: .x) ?? -1
        y = try values.decodeIfPresent(Int.self, forKey: .y) ?? -1
        configured = try values.decodeIfPresent(Bool.self, forKey: .configured) ?? false
        locked = try values.decodeIfPresent(Bool.self, forKey: .locked) ?? true
        backgroundHex = try values.decodeIfPresent(String.self, forKey: .backgroundHex) ?? "#101010"
        backgroundOpacity = try values.decodeIfPresent(Double.self, forKey: .backgroundOpacity) ?? 0.90
        textHex = try values.decodeIfPresent(String.self, forKey: .textHex) ?? "#FFFFFF"
        textOpacity = try values.decodeIfPresent(Double.self, forKey: .textOpacity) ?? 1.0
        numberHex = try values.decodeIfPresent(String.self, forKey: .numberHex) ?? "#FF9429"
        mealEnabled = try values.decodeIfPresent(Bool.self, forKey: .mealEnabled) ?? true
        mealAllowance = try values.decodeIfPresent(Double.self, forKey: .mealAllowance) ?? 20
        mealTime = try values.decodeIfPresent(String.self, forKey: .mealTime) ?? "12:00"
        monthlyLeaveDays = try values.decodeIfPresent([String: Double].self, forKey: .monthlyLeaveDays) ?? [:]
        monthlyLeavePaid = try values.decodeIfPresent([String: Bool].self, forKey: .monthlyLeavePaid) ?? [:]
        todayTextSize = try values.decodeIfPresent(Double.self, forKey: .todayTextSize) ?? 10
        todayNumberSize = try values.decodeIfPresent(Double.self, forKey: .todayNumberSize) ?? 17
        monthTextSize = try values.decodeIfPresent(Double.self, forKey: .monthTextSize) ?? 12
        monthNumberSize = try values.decodeIfPresent(Double.self, forKey: .monthNumberSize) ?? 19
        todayTextHex = try values.decodeIfPresent(String.self, forKey: .todayTextHex) ?? textHex
        todayNumberHex = try values.decodeIfPresent(String.self, forKey: .todayNumberHex) ?? numberHex
        monthTextHex = try values.decodeIfPresent(String.self, forKey: .monthTextHex) ?? textHex
        monthNumberHex = try values.decodeIfPresent(String.self, forKey: .monthNumberHex) ?? numberHex
        statusText = try values.decodeIfPresent(String.self, forKey: .statusText) ?? "今天也在认真积累"
        statusTextHex = try values.decodeIfPresent(String.self, forKey: .statusTextHex) ?? textHex
        panelWidth = try values.decodeIfPresent(Double.self, forKey: .panelWidth) ?? 200
        panelHeight = try values.decodeIfPresent(Double.self, forKey: .panelHeight) ?? 180
    }

    static func load(from url: URL) -> SalaryConfig {
        do {
            let data = try Data(contentsOf: url)
            var config = try JSONDecoder().decode(SalaryConfig.self, from: data)
            config.backgroundOpacity = max(0.85, config.backgroundOpacity)
            config.panelWidth = max(120, config.panelWidth)
            config.panelHeight = max(120, config.panelHeight)
            try config.validate()
            return config
        } catch {
            return SalaryConfig()
        }
    }

    func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }

    func validate() throws {
        guard salaryMode == "monthly" || salaryMode == "daily" else {
            throw SalaryError.invalid("计薪方式不正确")
        }
        guard salary > 0, salary.isFinite else {
            throw SalaryError.invalid("薪资金额必须大于 0")
        }
        guard let start = SalaryEngine.minutes(from: startTime),
              let end = SalaryEngine.minutes(from: endTime), end > start else {
            throw SalaryError.invalid("时间请使用 HH:MM，且下班时间要晚于上班时间")
        }
        guard !workdays.isEmpty, Set(workdays).count == workdays.count,
              workdays.allSatisfy({ (0...6).contains($0) }) else {
            throw SalaryError.invalid("请至少选择一个有效且不重复的工作日")
        }
        guard (0.85...1).contains(backgroundOpacity), (0.2...1).contains(textOpacity) else {
            throw SalaryError.invalid("背景透明度需为 85%–100%，文字透明度需为 20%–100%")
        }
        guard mealAllowance >= 0, mealAllowance.isFinite, SalaryEngine.minutes(from: mealTime) != nil else {
            throw SalaryError.invalid("餐补金额或到账时间不正确")
        }
        guard monthlyLeaveDays.values.allSatisfy({ $0 >= 0 && $0 <= 31 && $0.isFinite }) else {
            throw SalaryError.invalid("每月休假天数需在 0–31 天之间，可使用 0.5 天")
        }
        guard (8...22).contains(todayTextSize), (8...22).contains(monthTextSize),
              (12...30).contains(todayNumberSize), (12...30).contains(monthNumberSize) else {
            throw SalaryError.invalid("字体大小超出可用范围")
        }
        guard statusText.count <= 40 else {
            throw SalaryError.invalid("下方文案最多填写 40 个字符")
        }
        guard (40...500).contains(panelWidth), (40...360).contains(panelHeight) else {
            throw SalaryError.invalid("面板尺寸超出可用范围")
        }
    }
}

enum SalaryError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let message): return message
        }
    }
}

struct HolidayDay: Codable, Equatable, Sendable {
    let name: String
    let isOffDay: Bool
}

struct HolidayCalendar: Equatable, Sendable {
    var days: [String: HolidayDay] = [:]

    static let empty = HolidayCalendar()

    mutating func merge(_ other: HolidayCalendar) {
        days.merge(other.days) { _, new in new }
    }

    func dayStatus(for date: Date) -> HolidayDay? {
        days[SalaryEngine.dateKey(for: date)]
    }

    var availableYears: Set<Int> {
        Set(days.keys.compactMap { Int($0.prefix(4)) })
    }
}

struct EarningsSnapshot {
    let today: Double
    let month: Double
    let projectedMonth: Double
    let perSecond: Double
    let todayProgress: Double
    let monthProgress: Double
    let isWorkday: Bool
    let isWorking: Bool
    let secondsToStart: Double
    let secondsToEnd: Double
}

enum SalaryEngine {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static func minutes(from value: String) -> Int? {
        let parts = value.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute) else {
            return nil
        }
        return hour * 60 + minute
    }

    static func dateKey(for date: Date) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year!, components.month!, components.day!)
    }

    static func monthKey(for date: Date) -> String {
        String(dateKey(for: date).prefix(7))
    }

    static func isWorkday(_ config: SalaryConfig, _ day: Date, holidays: HolidayCalendar = .empty) -> Bool {
        if let holiday = holidays.dayStatus(for: day) {
            return !holiday.isOffDay
        }
        let weekday = calendar.component(.weekday, from: day)
        let mondayBased = (weekday + 5) % 7
        return config.workdays.contains(mondayBased)
    }

    static func startOfDay(_ day: Date) -> Date {
        calendar.startOfDay(for: day)
    }

    static func day(_ number: Int, inSameMonthAs reference: Date) -> Date {
        var components = calendar.dateComponents([.year, .month], from: reference)
        components.day = number
        components.hour = 0
        components.minute = 0
        components.second = 0
        return calendar.date(from: components)!
    }

    static func daysInMonth(containing date: Date) -> Int {
        calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    static func workdaysInMonth(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Int {
        (1...daysInMonth(containing: date)).reduce(0) { result, dayNumber in
            result + (isWorkday(config, day(dayNumber, inSameMonthAs: date), holidays: holidays) ? 1 : 0)
        }
    }

    static func leaveDays(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Double {
        let payableDays = workdaysInMonth(config, containing: date, holidays: holidays)
        return min(config.monthlyLeaveDays[monthKey(for: date)] ?? 0, Double(payableDays))
    }

    static func isPaidLeave(_ config: SalaryConfig, containing date: Date) -> Bool {
        config.monthlyLeavePaid[monthKey(for: date)] ?? true
    }

    static func baseProjection(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Double {
        let payableDays = workdaysInMonth(config, containing: date, holidays: holidays)
        guard payableDays > 0 else { return 0 }
        let unpaidDays = isPaidLeave(config, containing: date) ? 0 : leaveDays(config, containing: date, holidays: holidays)
        let paidDays = Double(payableDays) - unpaidDays
        if config.salaryMode == "monthly" {
            return config.salary * paidDays / Double(payableDays)
        }
        return config.salary * paidDays
    }

    static func projectedMonth(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Double {
        let payableDays = workdaysInMonth(config, containing: date, holidays: holidays)
        let actualDays = Double(payableDays) - leaveDays(config, containing: date, holidays: holidays)
        let meal = config.mealEnabled ? config.mealAllowance * actualDays : 0
        return baseProjection(config, containing: date, holidays: holidays) + meal
    }

    static func dailyRate(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Double {
        let payableDays = workdaysInMonth(config, containing: date, holidays: holidays)
        guard payableDays > 0 else { return 0 }
        return baseProjection(config, containing: date, holidays: holidays) / Double(payableDays)
    }

    static func mealUnit(_ config: SalaryConfig, containing date: Date, holidays: HolidayCalendar = .empty) -> Double {
        guard config.mealEnabled else { return 0 }
        let payableDays = workdaysInMonth(config, containing: date, holidays: holidays)
        guard payableDays > 0 else { return 0 }
        let actualDays = Double(payableDays) - leaveDays(config, containing: date, holidays: holidays)
        return config.mealAllowance * actualDays / Double(payableDays)
    }

    static func shiftBounds(_ config: SalaryConfig, day: Date) -> (start: Date, end: Date) {
        let startMinutes = minutes(from: config.startTime) ?? 540
        let endMinutes = minutes(from: config.endTime) ?? 1080
        let beginning = startOfDay(day)
        return (
            beginning.addingTimeInterval(TimeInterval(startMinutes * 60)),
            beginning.addingTimeInterval(TimeInterval(endMinutes * 60))
        )
    }

    static func workedFraction(_ config: SalaryConfig, day: Date, now: Date, holidays: HolidayCalendar = .empty) -> Double {
        guard isWorkday(config, day, holidays: holidays) else { return 0 }
        let bounds = shiftBounds(config, day: day)
        if now <= bounds.start { return 0 }
        if now >= bounds.end { return 1 }
        return now.timeIntervalSince(bounds.start) / bounds.end.timeIntervalSince(bounds.start)
    }

    static func mealFraction(_ config: SalaryConfig, day: Date, now: Date, holidays: HolidayCalendar = .empty) -> Double {
        guard config.mealEnabled, isWorkday(config, day, holidays: holidays),
              let mealMinutes = minutes(from: config.mealTime) else { return 0 }
        let mealDate = startOfDay(day).addingTimeInterval(TimeInterval(mealMinutes * 60))
        return now >= mealDate ? 1 : 0
    }

    static func calculate(_ config: SalaryConfig, now: Date, holidays: HolidayCalendar = .empty) -> EarningsSnapshot {
        let rate = dailyRate(config, containing: now, holidays: holidays)
        let meal = mealUnit(config, containing: now, holidays: holidays)
        let todayNumber = calendar.component(.day, from: now)
        let todayFraction = workedFraction(config, day: now, now: now, holidays: holidays)
        let todayMealFraction = mealFraction(config, day: now, now: now, holidays: holidays)
        var monthAmount = 0.0
        for dayNumber in 1...todayNumber {
            let date = day(dayNumber, inSameMonthAs: now)
            monthAmount += rate * workedFraction(config, day: date, now: now, holidays: holidays)
            monthAmount += meal * mealFraction(config, day: date, now: now, holidays: holidays)
        }
        let bounds = shiftBounds(config, day: now)
        let workday = isWorkday(config, now, holidays: holidays)
        let working = workday && now >= bounds.start && now < bounds.end
        let shiftSeconds = bounds.end.timeIntervalSince(bounds.start)
        let projection = projectedMonth(config, containing: now, holidays: holidays)
        return EarningsSnapshot(
            today: rate * todayFraction + meal * todayMealFraction,
            month: monthAmount,
            projectedMonth: projection,
            perSecond: working ? rate / shiftSeconds : 0,
            todayProgress: todayFraction,
            monthProgress: projection == 0 ? 0 : min(monthAmount / projection, 1),
            isWorkday: workday,
            isWorking: working,
            secondsToStart: max(bounds.start.timeIntervalSince(now), 0),
            secondsToEnd: max(bounds.end.timeIntervalSince(now), 0)
        )
    }
}
