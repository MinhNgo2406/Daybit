import SwiftUI
import WidgetKit
import AppIntents

func day(_ offset: Int = 0, from date: Date = .now) -> Int {
    let calendar = Calendar(identifier: .gregorian)
    let d = calendar.date(byAdding: .day, value: offset, to: date)!
    let parts = calendar.dateComponents([.year,.month,.day], from: d)
    return parts.year! * 10000 + parts.month! * 100 + parts.day!
}

// Lịch mới chỉ áp dụng từ ngày người dùng lưu.
struct Schedule: Codable {
    let from: Int
    let weekdays: Set<Int>
}

struct Habit: Codable, Identifiable {
    var id = UUID()
    var name: String
    var start = day()
    var end = Int.max
    var checks = Set<Int>()
    var symbol: String?
    var tintIndex: Int?
    var period: Int?
    var note: String?
    var reminder: Int?
    var schedules: [Schedule]?

    func weekdays(on key: Int) -> Set<Int> {
        schedules?.last(where: { $0.from <= key })?.weekdays ?? Set(1...7)
    }

    mutating func schedule(_ days: Set<Int>, from key: Int) {
        var history = schedules ?? []
        history.removeAll { $0.from >= key }
        history.append(Schedule(from: key, weekdays: days))
        schedules = history
    }
}

// Chỉ tính các thói quen đã được lọc theo lịch của ngày này.
struct DailyProgress {
    let completed: Int
    let total: Int

    init(habits: [Habit], day: Int) {
        total = habits.count
        completed = habits.filter { $0.checks.contains(day) }.count
    }

    // nil là ngày không có lịch. 0 là có lịch nhưng chưa làm việc nào.
    var fraction: Double? {
        guard total > 0 else { return nil }
        return Double(completed) / Double(total)
    }
}

struct Journal: Codable {
    var items = [Habit]()
    var palette: Int?
    var appearance: Int?

    mutating func reorder(_ ids: [UUID]) {
        let set = Set(ids)
        let subset = items.filter { set.contains($0.id) }
        guard set.count == ids.count, subset.count == ids.count else { return }
        let records = Dictionary(uniqueKeysWithValues: subset.map { ($0.id, $0) })
        var iterator = ids.compactMap { records[$0] }.makeIterator()
        items = items.map { set.contains($0.id) ? iterator.next() ?? $0 : $0 }
    }

    func filtered(by id: UUID?) -> Journal {
        var copy = self
        if let id { copy.items = items.filter { $0.id == id } }
        return copy
    }

    // Một ngày trống hoặc chưa hoàn thành sẽ ngắt chuỗi.
    func longest(through today: Date) -> Int {
        let keys = Set(items.flatMap { $0.checks }).sorted()
        let end = day(from: today)
        let calendar = Calendar(identifier: .gregorian)
        var previous: Int?
        var run = 0
        var best = 0
        for key in keys where key <= end && score(key) == 1 {
            let parts = DateComponents(year: key/10000, month: key/100%100, day: key%100)
            guard let date = calendar.date(from: parts) else { continue }
            run = previous == day(-1, from: date) ? run + 1 : 1
            previous = key
            best = max(best, run)
        }
        return best
    }

    func active(_ date: Int) -> [Habit] {
        let calendar = Calendar(identifier: .gregorian)
        let parts = DateComponents(year: date / 10000, month: date / 100 % 100, day: date % 100)
        guard let value = calendar.date(from: parts) else { return [] }
        let weekday = calendar.component(.weekday, from: value)
        return items.filter {
            $0.start <= date && date < $0.end && $0.weekdays(on: date).contains(weekday)
        }
    }
    func score(_ date: Int) -> Double? {
        DailyProgress(habits: active(date), day: date).fraction
    }
    func streak(_ today: Date) -> Int {
        guard score(day(from: today)) != nil else { return 0 }
        var offset = score(day(from: today)) == 1 ? 0 : -1
        var count = 0
        while score(day(offset, from: today)) == 1 {
            count += 1
            offset -= 1
        }
        return count
    }
    static let defaults: UserDefaults = {
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["DAYBIT_TEST"] {
            let sandbox = UserDefaults(suiteName: "test." + suite)!
            if let language = ProcessInfo.processInfo.environment["DAYBIT_DEMO"] {
                let names = language == "vi" ? ["Đọc 10 trang sách", "Đi bộ 20 phút", "Học tiếng Anh", "Viết nhật ký"] : ["Read 10 pages", "Walk for 20 minutes", "Study English", "Write in my journal"]
                var demo = Journal()
                for (i, name) in names.enumerated() {
                    var habit = Habit(name: name, start: day(-110))
                    habit.symbol = ["book.fill", "figure.walk", "laptopcomputer", "pencil"][i]
                    habit.tintIndex = [1, 0, 2, 5][i]
                    for n in 0...110 where n == 0 ? i < 3 : n < 6 || (n * 17 + i * 7 + n / 5) % 13 > n / 20 {
                        habit.checks.insert(day(-n))
                    }
                    demo.items.append(habit)
                }
                sandbox.set(try? JSONEncoder().encode(demo), forKey: "journal")
            }
            return sandbox
        }
        #endif
        return UserDefaults(suiteName: "group.com.minhngo.daybit")!
    }()
    private static func location() throws -> URL {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.minhngo.daybit") else {
            throw CocoaError(.fileNoSuchFile)
        }
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["DAYBIT_TEST"], let uuid = UUID(uuidString: suite) {
            return root.appendingPathComponent("test-" + uuid.uuidString + ".json")
        }
        #endif
        return root.appendingPathComponent("journal.json")
    }

    private static func load(_ url: URL) throws -> Journal {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            // Tương thích với dữ liệu của phiên bản đầu.
            guard let legacy = defaults.data(forKey: "journal") else { return Journal() }
            data = legacy
        }
        return try JSONDecoder().decode(Journal.self, from: data)
    }

    static func read() throws -> Journal { try load(location()) }

    // Đọc bản mới nhất và ghi nguyên tử trong cùng một lượt để tránh mất dấu tích từ widget.
    @discardableResult
    static func edit(_ change: (inout Journal) -> Void) throws -> Journal {
        var failure: NSError?
        var result: Result<Journal, Error>?
        NSFileCoordinator().coordinate(writingItemAt: try location(), options: [], error: &failure) { url in
            result = Result {
                var journal = try load(url)
                change(&journal)
                try JSONEncoder().encode(journal).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                return journal
            }
        }
        if let failure { throw failure }
        guard let result else { throw CocoaError(.fileWriteUnknown) }
        let journal = try result.get()
        WidgetCenter.shared.reloadAllTimelines()
        return journal
    }

}

struct Check: AppIntent {
    static var title: LocalizedStringResource = "Đánh dấu thói quen"
    @Parameter(title: "ID") var id: String
    @Parameter(title: "Ngày") var date: Int
    init() {}
    init(_ habit: Habit, _ key: Int) { id = habit.id.uuidString; date = key }
    func perform() async throws -> some IntentResult {
        try Journal.edit { journal in
            guard date == day(), journal.active(date).contains(where: { $0.id.uuidString == id }),
                  let i = journal.items.firstIndex(where: { $0.id.uuidString == id }) else { return }
            journal.items[i].checks.insert(date)
        }
        try? await Reminders.shared.refresh()
        return .result()
    }
}

let habitColors: [Color] = [.green, .blue, .orange, .purple, .pink, .teal]

func habitColor(_ index: Int?) -> Color {
    guard let index, habitColors.indices.contains(index) else { return .green }
    return habitColors[index]
}

struct GridMap: View {
    let journal: Journal
    let today: Date
    let weeks: Int
    var body: some View {
        let weekday = (Calendar.current.component(.weekday, from: today) + 5) % 7
        HStack(spacing: 3) {
            ForEach(0..<weeks, id: \.self) { column in
                VStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { row in
                        let offset = (column - weeks + 1) * 7 + row - weekday
                        let key = day(offset, from: today)
                        let score = journal.score(key)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(offset > 0 ? Color.clear : color(score))
                            .aspectRatio(1, contentMode: .fit)
                            .accessibilityLabel(String(key) + " " + (score?.formatted(.percent) ?? String(localized: "Không có lịch")))
                    }
                }
            }
        }
    }
    func color(_ score: Double?) -> Color {
        guard let score else { return .secondary.opacity(0.12) }
        return score == 0 ? .secondary.opacity(0.37) : habitColor(journal.palette).opacity(0.25 + score * 0.75)
    }
}

import UserNotifications

// Chỉ lên lịch cho các lần chưa hoàn thành, theo thứ tự thời gian.
extension Journal {
    func upcoming(after now: Date, limit: Int = 64) -> [(Habit, Date)] {
        let enabled = items.filter { $0.reminder != nil && $0.end == Int.max }
        guard !enabled.isEmpty else { return [] }
        let calendar = Calendar(identifier: .gregorian)
        var result = [(Habit, Date)]()
        for offset in 0...448 {
            let key = day(offset, from: now)
            guard let date = calendar.date(byAdding: .day, value: offset, to: now) else { continue }
            let weekday = calendar.component(.weekday, from: date)
            for item in enabled where item.start <= key && !item.checks.contains(key) && item.weekdays(on: key).contains(weekday) {
                guard let minutes = item.reminder,
                      let fire = calendar.date(bySettingHour: minutes/60, minute: minutes%60, second: 0, of: date),
                      fire > now else { continue }
                result.append((item, fire))
            }
            if result.count >= limit { break }
        }
        return Array(result.sorted { $0.1 < $1.1 }.prefix(limit))
    }
}

actor Reminders {
    static let shared = Reminders()
    private var generation = 0
    func refresh(request: Bool = false) async throws {
        #if DEBUG
        if ProcessInfo.processInfo.environment["DAYBIT_TEST"] != nil { return }
        #endif
        let center = UNUserNotificationCenter.current()
        if request {
            guard try await center.requestAuthorization(options: [.alert,.sound]) else {
                throw CocoaError(.userCancelled)
            }
        }
        generation += 1
        let current = generation
        let pending = await center.pendingNotificationRequests()
        guard current == generation else { return }
        let book = try Journal.read()
        let upcoming = book.upcoming(after: .now)
        func identifier(_ item: Habit, _ date: Date) -> String {
            item.id.uuidString + "-" + String(day(from: date))
        }
        let wanted = Set(upcoming.map { identifier($0.0, $0.1) })
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { !wanted.contains($0) })
        let calendar = Calendar(identifier: .gregorian)
        for (item, date) in upcoming {
            guard current == generation else { return }
            let id = identifier(item, date)
            if let old = pending.first(where: { $0.identifier == id }),
               old.content.title == item.name,
               (old.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() == date { continue }
            let content = UNMutableNotificationContent()
            content.title = item.name
            content.sound = .default
            let parts = calendar.dateComponents([.year,.month,.day,.hour,.minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
