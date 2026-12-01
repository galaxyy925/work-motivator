import Foundation

private struct HolidayResponse: Decodable {
    let year: Int
    let days: [RemoteHolidayDay]
}

private struct RemoteHolidayDay: Decodable {
    let name: String
    let date: String
    let isOffDay: Bool
}

enum HolidayStore {
    private static let remoteTemplate = "https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/%d.json"

    static func bundled() -> HolidayCalendar {
        var calendar = HolidayCalendar()
        add(&calendar,
            off: ["2026-01-01", "2026-01-02", "2026-01-03",
                  "2026-02-15", "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19",
                  "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23",
                  "2026-04-04", "2026-04-05", "2026-04-06",
                  "2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05",
                  "2026-06-19", "2026-06-20", "2026-06-21",
                  "2026-09-25", "2026-09-26", "2026-09-27",
                  "2026-10-01", "2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06", "2026-10-07"],
            work: ["2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09", "2026-09-20", "2026-10-10"])
        add(&calendar,
            off: ["2027-01-01", "2027-01-02", "2027-01-03",
                  "2027-02-05", "2027-02-06", "2027-02-07", "2027-02-08", "2027-02-09",
                  "2027-02-10", "2027-02-11", "2027-02-12", "2027-02-13",
                  "2027-04-03", "2027-04-04", "2027-04-05",
                  "2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04", "2027-05-05",
                  "2027-06-09", "2027-09-15",
                  "2027-10-01", "2027-10-02", "2027-10-03", "2027-10-04", "2027-10-05", "2027-10-06", "2027-10-07"],
            work: ["2027-01-31", "2027-02-14", "2027-05-08", "2027-09-26", "2027-10-09"])
        return calendar
    }

    private static func add(_ calendar: inout HolidayCalendar, off: [String], work: [String]) {
        for date in off {
            calendar.days[date] = HolidayDay(name: "法定节假日", isOffDay: true)
        }
        for date in work {
            calendar.days[date] = HolidayDay(name: "调休上班", isOffDay: false)
        }
    }

    static func cached(years: [Int]) -> HolidayCalendar {
        var result = HolidayCalendar()
        for year in years {
            let url = cacheURL(year: year)
            if let data = try? Data(contentsOf: url), let calendar = parse(data) {
                result.merge(calendar)
            }
        }
        return result
    }

    static func refresh(year: Int, completion: @escaping @MainActor @Sendable (HolidayCalendar?) -> Void) {
        guard let url = URL(string: String(format: remoteTemplate, year)) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        URLSession.shared.dataTask(with: url) { data, response, _ in
            guard let data,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let calendar = parse(data) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            try? FileManager.default.createDirectory(at: cacheURL(year: year).deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: cacheURL(year: year), options: .atomic)
            DispatchQueue.main.async { completion(calendar) }
        }.resume()
    }

    private static func parse(_ data: Data) -> HolidayCalendar? {
        guard let response = try? JSONDecoder().decode(HolidayResponse.self, from: data) else { return nil }
        var calendar = HolidayCalendar()
        for day in response.days {
            calendar.days[day.date] = HolidayDay(name: day.name, isOffDay: day.isOffDay)
        }
        return calendar
    }

    private static func cacheURL(year: Int) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("WorkMotivator", isDirectory: true)
            .appendingPathComponent("Holidays", isDirectory: true)
            .appendingPathComponent("\(year).json")
    }
}
