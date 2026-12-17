import WidgetKit
import SwiftUI

struct Entry: TimelineEntry {
    var date = Date()
    var journal = (try? Journal.read()) ?? Journal()
}
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry() }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let tomorrow = Calendar.current.startOfDay(for: Calendar.current.date(byAdding: .day, value: 1, to: .now)!)
        completion(Timeline(entries: [Entry()], policy: .after(tomorrow)))
    }
}
@main struct DaybitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Daybit", provider: Provider()) { entry in
            WidgetView(entry: entry)
        }
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .configurationDisplayName("Daybit")
        .description("Xem tiến độ và đánh dấu việc hôm nay.")
    }
}

private struct WidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        let key = day(from: entry.date)
        let list = entry.journal.active(key)
        let remaining = list.filter { !$0.checks.contains(key) }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Daybit").bold()
                Spacer()
                Text(entry.journal.score(key)?.formatted(.percent.precision(.fractionLength(0))) ?? "—")
                    .foregroundStyle(.green).bold()
            }
            if family == .systemSmall {
                GridMap(journal: entry.journal, today: entry.date, weeks: 10)
            } else {
                let layout = family == .systemLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    GridMap(journal: entry.journal, today: entry.date, weeks: family == .systemLarge ? 16 : 10)
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(remaining.prefix(family == .systemLarge ? 5 : 3)) { habit in
                            Button(intent: Check(habit, key)) {
                                Label(habit.name, systemImage: "circle").lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.plain).privacySensitive()
                        }
                        if list.isEmpty { Text("Chưa có lịch") }
                        else if remaining.isEmpty { Text("Đã xong ✓") }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }.font(.subheadline).containerBackground(.background, for: .widget)
    }
}
