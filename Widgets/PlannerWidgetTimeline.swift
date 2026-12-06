import Foundation
import WidgetKit

struct PlannerWidgetEntry: TimelineEntry {
    enum Content {
        case setup
        case schedule([PlannerWidgetScheduleRow])
        case tasks(pending: [PlannerWidgetSnapshot.Task], done: Int, total: Int)
    }

    let date: Date
    let content: Content
}

struct PlannerWidgetProvider: TimelineProvider {
    let destination: PlannerWidgetDestination

    func placeholder(in context: Context) -> PlannerWidgetEntry {
        let day = Calendar.planner.startOfDay(for: Date())
        let weekdays = Array(1...7)
        let sample = PlannerWidgetSnapshot(
            routine: [
                .init(title: "Завтрак", icon: "fork.knife", start: 480, duration: 30, weekdays: weekdays),
                .init(title: "Работа", icon: "briefcase.fill", start: 540, duration: 240, weekdays: weekdays),
                .init(title: "Прогулка", icon: "figure.walk", start: 780, duration: 40, weekdays: weekdays)
            ],
            tasks: [
                .init(id: UUID(), title: "Купить продукты", date: day, isDone: false),
                .init(id: UUID(), title: "Ответить на письма", date: day, isDone: false),
                .init(id: UUID(), title: "Записаться к врачу", date: day, isDone: true)
            ]
        )
        return entries(for: sample, startingAt: day)[0]
    }

    func getSnapshot(in context: Context, completion: @escaping (PlannerWidgetEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(entries(for: PlannerWidgetSnapshot.load(), startingAt: Date())[0])
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlannerWidgetEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.planner
        let snapshot = PlannerWidgetSnapshot.load()
        let current = entries(for: snapshot, startingAt: now)
        guard let tomorrow = calendar.dateInterval(of: .day, for: now)?.end else {
            completion(Timeline(entries: current, policy: .atEnd))
            return
        }
        let next = entries(for: snapshot, startingAt: tomorrow)
        completion(Timeline(entries: current + next, policy: .after(tomorrow)))
    }

    private func entries(for snapshot: PlannerWidgetSnapshot?, startingAt date: Date) -> [PlannerWidgetEntry] {
        guard let snapshot else { return [PlannerWidgetEntry(date: date, content: .setup)] }
        let calendar = Calendar.planner

        switch destination {
        case .schedule:
            let rows = PlannerWidgetScheduleRow.onDay(containing: date, routine: snapshot.routine, calendar: calendar)
            let changes = Set(rows.flatMap { [$0.start, $0.end] }.filter {
                $0 > date && calendar.isDate($0, inSameDayAs: date)
            })
            return ([date] + changes.sorted()).map { time in
                let upcoming = rows.lazy.filter { $0.end > time }
                return PlannerWidgetEntry(date: time, content: .schedule(Array(upcoming.prefix(3))))
            }
        case .tasks:
            let tasks = snapshot.tasks.filter { calendar.isDate($0.date, inSameDayAs: date) }
            let pending = tasks.filter { !$0.isDone }
            let content = PlannerWidgetEntry.Content.tasks(
                pending: Array(pending.prefix(3)),
                done: tasks.count - pending.count,
                total: tasks.count
            )
            return [PlannerWidgetEntry(date: date, content: content)]
        }
    }
}

struct PlannerWidgetScheduleRow {
    let title: String
    let icon: String
    let timeLabel: String
    let start: Date
    let end: Date

    static func onDay(
        containing date: Date,
        routine: [PlannerWidgetSnapshot.Routine],
        calendar: Calendar
    ) -> [Self] {
        guard let interval = calendar.dateInterval(of: .day, for: date) else { return [] }
        let day = interval.start
        let weekday = calendar.component(.weekday, from: day)
        let previousWeekday = calendar.component(.weekday, from: day.addingTimeInterval(-1))

        func time(_ minute: Int) -> Date? {
            if minute == 1440 { return interval.end }
            return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day)
        }

        var rows: [Self] = []
        for item in routine where (0..<1440).contains(item.start) && (0...1440).contains(item.duration) {
            let endMinute = item.start + item.duration
            // Событие без длительности остаётся текущим пять минут, как в приложении.
            let visibleUntil = item.duration == 0 ? item.start + 5 : endMinute
            if item.weekdays.contains(weekday),
               let start = time(item.start),
               let end = time(min(visibleUntil, 1440)),
               start < end {
                rows.append(Self(title: item.title, icon: item.icon, timeLabel: Fmt.time(item.start), start: start, end: end))
            }
            if endMinute > 1440, item.weekdays.contains(previousWeekday),
               let end = time(endMinute - 1440), day < end {
                rows.append(Self(title: item.title, icon: item.icon, timeLabel: "до " + Fmt.time(endMinute), start: day, end: end))
            }
        }
        return rows.sorted { $0.start < $1.start }
    }
}
