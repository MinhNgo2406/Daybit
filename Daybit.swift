import SwiftUI
import UserNotifications

@main struct Daybit: App {
    var body: some Scene {
        WindowGroup { Home() }
    }
}

struct Home: View {
    @Environment(\.scenePhase) var phase
    @State private var book = Journal()
    @State private var storageError = false
    @State private var draft: Habit?
    @State private var showingAll = false
    @State private var warning = false

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { tick in
                let key = day(from: tick.date)
                let list = book.active(key)
                List {
                    Section {
                        if list.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Image(systemName: "calendar.badge.checkmark")
                                    .font(.largeTitle).foregroundStyle(.green)
                                if book.items.contains(where: { $0.end == Int.max }) {
                                    Text("Hôm nay bạn được nghỉ").font(.title2.bold())
                                    Text("Mở danh sách ở góc trên để xem và sửa lịch.").foregroundStyle(.secondary)
                                } else {
                                    Text("Bắt đầu với một việc nhỏ").font(.title2.bold())
                                    Text("Thêm thói quen, chọn ngày lặp lại rồi chạm vào tên để đánh dấu hoàn thành.").foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 8)
                        } else {
                            ProgressCard(
                                date: tick.date,
                                progress: DailyProgress(habits: list, day: key),
                                streak: book.streak(tick.date)
                            )
                        }
                    }
                    Section("Hôm nay") {
                        ForEach(list) { habit in
                            let done = habit.checks.contains(key)
                            HStack {
                                Button {
                                    update(habit.id) { item in
                                        if done { item.checks.remove(key) }
                                        else { item.checks.insert(key) }
                                    }
                                } label: {
                                    Label(habit.name, systemImage: done ? "checkmark.circle.fill" : "circle")
                                        .strikethrough(done).foregroundStyle(done ? Color.green : .primary)
                                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                                }
                                Button { draft = habit } label: { Image(systemName: "ellipsis").padding(8) }.accessibilityLabel("Chỉnh sửa")
                            }.buttonStyle(.plain)
                        }
                        Button { draft = Habit(name: "") } label: {
                            Label("Thêm thói quen", systemImage: "plus.circle.fill")
                        }
                    }
                    Section {
                        NavigationLink {
                            History(book: book, today: tick.date)
                        } label: {
                            Label("Thống kê", systemImage: "chart.bar")
                        }
                    }
                    Section("16 tuần gần đây") {
                        VStack(spacing: 12) {
                            GridMap(journal: book, today: tick.date, weeks: 16)
                            HStack {
                                Text("Chưa có lịch").foregroundStyle(.secondary)
                                Spacer()
                                Text("0%")
                                ForEach(0..<5) { i in
                                    RoundedRectangle(cornerRadius: 3).fill(GridMap(journal: book, today: tick.date, weeks: 16).color(Double(i)/4)).frame(width: 12,height: 12)
                                }
                                Text("100%")
                            }.font(.caption)
                        }.padding(.vertical, 6)
                    }
                }
            }.navigationTitle("Daybit")
            .toolbar {
                Button("Các thói quen", systemImage: "list.bullet") { showingAll = true }
            }
            .navigationDestination(isPresented: $showingAll) {
                List(book.items.filter { $0.end == Int.max }) { habit in
                    Button(habit.name) { draft = habit }
                }
                .overlay {
                    if !book.items.contains(where: { $0.end == Int.max }) {
                        ContentUnavailableView {
                            Label("Chưa có lịch", systemImage: "calendar")
                        } actions: {
                            Button("Thêm thói quen") { draft = Habit(name: "") }
                        }
                    }
                }.navigationTitle("Các thói quen")
            }
            .onChange(of: phase, initial: true) { _, value in
                if value == .active {
                    do { book = try Journal.read() } catch { storageError = true }
                    Task { try? await Reminders.shared.refresh() }
                }
            }
            .sheet(item: $draft) { item in
                Editor(item: item, existing: book.items.contains { $0.id == item.id }) { edited in
                    do {
                        book = try Journal.edit { book in
                            if let i = book.items.firstIndex(where: { $0.id == edited.id }) {
                                book.items[i].schedules = edited.schedules
                                book.items[i].name = edited.name
                                book.items[i].end = edited.end
                                book.items[i].reminder = edited.reminder
                            } else {
                                var fresh = edited
                                fresh.start = day()
                                book.items.append(fresh)
                            }
                        }
                    } catch {
                        draft = nil
                        storageError = true
                        return
                    }
                    draft = nil
                    Task { await schedule(edited) }
                }
            }
            .alert("Không thể truy cập dữ liệu. Hãy mở lại ứng dụng.", isPresented: $storageError) {}
            .alert("Không thể đặt lời nhắc. Kiểm tra quyền thông báo trong Cài đặt.", isPresented: $warning) {}
        }
    }
    func update(_ id: UUID, change: (inout Habit) -> Void) {
        do {
            book = try Journal.edit { book in
                guard let i = book.items.firstIndex(where: { $0.id == id }) else { return }
                change(&book.items[i])
            }
        } catch { storageError = true; return }
        Task { try? await Reminders.shared.refresh() }
    }
    func schedule(_ item: Habit) async {
        do {
            try await Reminders.shared.refresh(request: item.reminder != nil && item.end == Int.max)
        } catch { warning = true }
    }
}

struct Editor: View {
    @State var item: Habit
    @State private var confirming = false
    @State private var days: Set<Int>
    init(item: Habit, existing: Bool, save: @escaping (Habit) -> Void) {
        _item = State(initialValue: item)
        _days = State(initialValue: item.weekdays(on: day()))
        self.existing = existing
        self.save = save
    }
    let existing: Bool
    let save: (Habit) -> Void
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form {
                TextField("Ví dụ: Đọc sách 10 phút", text: $item.name)
                Section("Lặp lại") {
                    ForEach([2,3,4,5,6,7,1], id: \.self) { weekday in
                        Button {
                            if !days.insert(weekday).inserted { days.remove(weekday) }
                        } label: {
                            HStack {
                                Text(Calendar.autoupdatingCurrent.weekdaySymbols[weekday - 1]).foregroundStyle(.primary)
                                Spacer()
                                if days.contains(weekday) { Image(systemName: "checkmark") }
                            }.contentShape(Rectangle())
                        }.accessibilityAddTraits(days.contains(weekday) ? .isSelected : [])
                    }
                }
                Toggle("Nhắc theo lịch", isOn: Binding(get: { item.reminder != nil }, set: { item.reminder = $0 ? 480 : nil }))
                if let minutes = item.reminder {
                    DatePicker("Giờ nhắc", selection: Binding(get: {
                        Calendar.current.date(bySettingHour: minutes/60, minute: minutes%60, second: 0, of: .now) ?? .now
                    }, set: { date in
                        item.reminder = Calendar.current.component(.hour, from: date)*60 + Calendar.current.component(.minute, from: date)
                    }), displayedComponents: .hourAndMinute)
                }
                if existing {
                    Section {
                        Button("Ngừng theo dõi", role: .destructive) { confirming = true }
                            .confirmationDialog("Ngừng theo dõi", isPresented: $confirming, titleVisibility: .visible) {
                                Button("Xác nhận", role: .destructive) { item.end = day(); save(item) }
                            }
                    } footer: { Text("Bỏ khỏi hôm nay và giữ lịch sử các ngày trước.") }
                }
            }.navigationTitle(existing ? String(localized: "Sửa thói quen") : String(localized: "Thói quen mới"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        item.schedule(days, from: day())
                        item.name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        save(item)
                    }.disabled(days.isEmpty || item.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

// MARK: - Thẻ tiến độ trên màn hình Home
private struct ProgressCard: View {
    let date: Date
    let progress: DailyProgress
    let streak: Int

    var body: some View {
        // HStack đặt phần chữ và vòng tròn cạnh nhau.
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide))
                Group {
                    if progress.total == 0 { Text("Chưa có lịch") }
                    else { Text("\(progress.completed)/\(progress.total) hoàn thành") }
                }.font(.title2.bold())
                Label("\(streak) ngày liên tiếp", systemImage: "flame.fill")
                    .foregroundStyle(.orange)
            }
            Spacer()
            ProgressRing(fraction: progress.fraction ?? 0)
        }
        .padding(.vertical, 8)
    }
}

private struct ProgressRing: View {
    let fraction: Double

    var body: some View {
        // ZStack xếp nền, cung tiến độ và số phần trăm lên nhau.
        ZStack {
            Circle()
                .stroke(.green.opacity(0.15), lineWidth: 8)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(.green, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                .bold()
        }
        .frame(width: 76, height: 76)
    }
}

// Dữ liệu riêng cho Xcode Preview. Không đọc hoặc ghi nhật ký thật.
#Preview("Thử đánh dấu thói quen") {
    ProgressDemo()
}

private struct ProgressDemo: View {
    @State private var habits = ["Đọc sách", "Đi bộ", "Học Swift", "Tưới cây"]
        .map { Habit(name: $0) }

    var body: some View {
        let key = day()
        List {
            Section {
                ProgressCard(date: .now, progress: DailyProgress(habits: habits, day: key),
                             streak: habits.allSatisfy { $0.checks.contains(key) } ? 1 : 0)
            }
            Section("Hôm nay") {
                ForEach(habits.indices, id: \.self) { index in
                    let done = habits[index].checks.contains(key)
                    Button {
                        if done { habits[index].checks.remove(key) }
                        else { habits[index].checks.insert(key) }
                    } label: {
                        Label(habits[index].name, systemImage: done ? "checkmark.circle.fill" : "circle")
                    }
                }
            }
        }
    }
}

private struct History: View {
    let book: Journal
    let today: Date
    @State private var days = 7

    var body: some View {
        let dates = (0..<days).compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: today) }
        let scores = dates.compactMap { book.score(day(from: $0)) }
        List {
            Picker("Khoảng thời gian", selection: $days) {
                Text("7 ngày").tag(7)
                Text("30 ngày").tag(30)
            }.pickerStyle(.segmented)
            Section {
                LabeledContent("Trung bình mỗi ngày", value: scores.isEmpty ? "—" : (scores.reduce(0,+) / Double(scores.count)).formatted(.percent.precision(.fractionLength(0))))
                LabeledContent("Ngày hoàn thành hết", value: String(scores.filter { $0 == 1 }.count))
            } footer: { Text("Chỉ tính những ngày có lịch.") }
            Section("Lịch sử") {
                ForEach(dates, id: \.self) { date in
                    let key = day(from: date)
                    let items = book.active(key)
                    if !items.isEmpty {
                        DisclosureGroup {
                            ForEach(items) { habit in
                                Label(habit.name, systemImage: habit.checks.contains(key) ? "checkmark.circle.fill" : "circle")
                            }
                        } label: {
                            HStack {
                                Text(date, format: .dateTime.weekday().day().month())
                                Spacer()
                                Text((book.score(key) ?? 0).formatted(.percent.precision(.fractionLength(0))))
                            }
                        }
                    }
                }
                if scores.isEmpty { Text("Chưa có lịch").foregroundStyle(.secondary) }
            }
        }.navigationTitle("Thống kê")
    }
}
