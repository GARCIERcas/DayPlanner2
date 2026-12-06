import SwiftUI
import WidgetKit

@main
struct DayPlannerWidgets: WidgetBundle {
    var body: some Widget {
        ScheduleHomeWidget()
        TasksHomeWidget()
    }
}

private struct ScheduleHomeWidget: Widget {
    var body: some WidgetConfiguration {
        homeWidgetConfiguration(for: .schedule)
            .configurationDisplayName("Распорядок на сегодня")
            .description("Текущие и ближайшие пункты распорядка.")
    }
}

private struct TasksHomeWidget: Widget {
    var body: some WidgetConfiguration {
        homeWidgetConfiguration(for: .tasks)
            .configurationDisplayName("Задачи на сегодня")
            .description("Невыполненные задачи и прогресс за сегодня.")
    }
}

@MainActor
private func homeWidgetConfiguration(for destination: PlannerWidgetDestination) -> some WidgetConfiguration {
    StaticConfiguration(kind: destination.widgetKind, provider: PlannerWidgetProvider(destination: destination)) { entry in
        PlannerHomeWidgetView(entry: entry, destination: destination)
            .widgetURL(destination.url)
            .containerBackground(for: .widget) {
                Rectangle().fill(.background)
            }
    }
    .supportedFamilies([.systemSmall, .systemMedium])
}

private struct PlannerHomeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PlannerWidgetEntry
    let destination: PlannerWidgetDestination

    private var rowLimit: Int { family == .systemSmall ? 2 : 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(destination == .schedule ? "Распорядок" : "Задачи",
                  systemImage: destination == .schedule ? "clock" : "checklist")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .widgetAccentable()
                .lineLimit(1)

            Text(Fmt.string(entry.date, "EEE d MMM"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            switch entry.content {
            case .setup:
                status("Откройте «Распорядок», чтобы загрузить данные")
            case .schedule(let rows):
                if rows.isEmpty {
                    status("Нет ближайших пунктов")
                } else {
                    ForEach(rows.prefix(rowLimit).indices, id: \.self) { index in
                        scheduleRow(rows[index])
                    }
                }
            case .tasks(let pending, let done, let total):
                if pending.isEmpty {
                    status(done > 0 ? "Все задачи выполнены" : "На сегодня задач нет")
                } else {
                    ForEach(pending.prefix(rowLimit)) { task in
                        HStack(spacing: 5) {
                            Image(systemName: "circle")
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                            Text(task.title)
                                .lineLimit(1)
                                .privacySensitive()
                        }
                        .font(.caption)
                    }
                }
                if total > 0 {
                    Text("Выполнено: \(done) из \(total)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func scheduleRow(_ row: PlannerWidgetScheduleRow) -> some View {
        let isCurrent = row.start <= entry.date
        return HStack(spacing: 5) {
            Image(systemName: row.icon)
                .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                .accessibilityHidden(true)
            Text(row.timeLabel)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: true, vertical: false)
            Text(row.title)
                .fontWeight(isCurrent ? .semibold : .regular)
                .lineLimit(1)
                .privacySensitive()
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }

    private func status(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(3)
    }
}
