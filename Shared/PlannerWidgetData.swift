import Foundation

extension Calendar {
    /// Григорианский календарь, неделя начинается с понедельника
    static let planner: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ru_RU")
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }()
}

enum Fmt {
    static func string(_ date: Date, _ template: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.calendar = Calendar.planner
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    static func time(_ minutes: Int) -> String {
        let minute = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", minute / 60, minute % 60)
    }
}

enum PlannerWidgetDestination: String {
    case schedule, tasks

    private static let scheme = "dayplanner"

    var widgetKind: String { "DayPlanner." + rawValue }
    var url: URL { URL(string: Self.scheme + "://" + rawValue)! }

    init?(url: URL) {
        guard url.scheme == Self.scheme, let host = url.host else { return nil }
        self.init(rawValue: host)
    }
}

struct PlannerWidgetSnapshot: Codable {
    struct Routine: Codable {
        let title: String
        let icon: String
        let start: Int
        let duration: Int
        let weekdays: [Int]
    }

    struct Task: Codable, Identifiable {
        let id: UUID
        let title: String
        let date: Date
        let isDone: Bool
    }

    let routine: [Routine]
    let tasks: [Task]

    static var fileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "DayPlannerAppGroup") as? String,
              !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appending(path: "planner-widget.json")
    }

    static func load() -> Self? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}
