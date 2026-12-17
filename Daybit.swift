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
        TabView {
            todayTab.tabItem { Label("Hôm nay", systemImage: "checkmark.circle") }
            NavigationStack {
                TimelineView(.everyMinute) { tick in
                    ActivityScreen(book: book, today: tick.date)
                }
            }.tabItem { Label("Hoạt động", systemImage: "calendar") }
            NavigationStack {
                TimelineView(.everyMinute) { tick in
                    History(book: book, today: tick.date)
                }
            }.tabItem { Label("Thống kê", systemImage: "chart.bar") }
            NavigationStack {
                Form {
                    Section("Giao diện") {
                        Picker("Chế độ", selection: preference(\.appearance)) {
                            Text("Theo hệ thống").tag(0)
                            Text("Sáng").tag(1)
                            Text("Tối").tag(2)
                        }
                        Swatches(selection: preference(\.palette))
                    }
                    Section("Dữ liệu") {
                        Text("Dữ liệu lưu trên thiết bị này. Ngày không có lịch sẽ ngắt chuỗi.")
                        LabeledContent("Phiên bản", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    }
                }.navigationTitle("Cài đặt")
            }.tabItem { Label("Cài đặt", systemImage: "gearshape") }
        }
        .preferredColorScheme(book.appearance == 1 ? .light : book.appearance == 2 ? .dark : nil)
        .onChange(of: phase, initial: true) { _, value in
            if value == .active {
                do { book = try Journal.read() } catch { storageError = true }
                Task { try? await Reminders.shared.refresh() }
            }
        }
        .alert("Không thể truy cập dữ liệu. Hãy mở lại ứng dụng.", isPresented: $storageError) {}
    }

    private func preference(_ path: WritableKeyPath<Journal, Int?>) -> Binding<Int> {
        Binding(get: { book[keyPath: path] ?? 0 }, set: { value in
            do { book = try Journal.edit { $0[keyPath: path] = value } }
            catch { storageError = true }
        })
    }

    private var todayTab: some View {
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
                    ForEach(0..<4, id: \.self) { period in
                        let group = list.filter { ($0.period ?? 0) == period }
                        if !group.isEmpty {
                            Section(periodNames[period]) {
                                ForEach(group) { habit in
                                    row(habit, key: key)
                                }
                                .onMove { source, target in
                                    var order = group
                                    order.move(fromOffsets: source, toOffset: target)
                                    do {
                                        book = try Journal.edit { journal in
                                            journal.reorder(order.map(\.id))
                                        }
                                    } catch { storageError = true }
                                }
                            }
                        }
                    }
                    Section {
                        Button { draft = Habit(name: "") } label: {
                            Label("Thêm thói quen", systemImage: "plus.circle.fill")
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
                EditButton()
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
            .sheet(item: $draft) { item in
                Editor(item: item, existing: book.items.contains { $0.id == item.id }) { edited in
                    do {
                        book = try Journal.edit { book in
                            if let i = book.items.firstIndex(where: { $0.id == edited.id }) {
                                book.items[i].symbol = edited.symbol
                                book.items[i].tintIndex = edited.tintIndex
                                book.items[i].period = edited.period
                                book.items[i].note = edited.note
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
            .alert("Không thể đặt lời nhắc. Kiểm tra quyền thông báo trong Cài đặt.", isPresented: $warning) {}
        }
    }
    private func row(_ habit: Habit, key: Int) -> some View {
        let done = habit.checks.contains(key)
        let color = habitColor(habit.tintIndex)
        return HStack {
            Button {
                update(habit.id) { item in
                    if done { item.checks.remove(key) }
                    else { item.checks.insert(key) }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: habit.symbol ?? "star.fill")
                        .foregroundStyle(color).frame(width: 36, height: 36)
                        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading) {
                        Text(habit.name).strikethrough(done).foregroundStyle(done ? Color.secondary : .primary)
                        if let note = habit.note, !note.isEmpty {
                            Text(note).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.title2).foregroundStyle(done ? color : .secondary)
                }.contentShape(Rectangle())
            }.accessibilityLabel(habit.name).accessibilityAddTraits(done ? .isSelected : [])
            Button { draft = habit } label: { Image(systemName: "ellipsis").frame(width: 40, height: 44) }
                .accessibilityLabel("Chỉnh sửa").accessibilityIdentifier("editHabit")
        }.buttonStyle(.plain)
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
                DisclosureGroup("Cá nhân hóa") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6)) {
                        ForEach(habitSymbols, id: \.self) { symbol in
                            Button { item.symbol = symbol } label: {
                                Image(systemName: symbol).frame(width: 36, height: 40)
                                    .background((item.symbol ?? "star.fill") == symbol ? habitColor(item.tintIndex).opacity(0.22) : .clear, in: RoundedRectangle(cornerRadius: 9))
                            }.buttonStyle(.plain).accessibilityIdentifier("icon." + symbol)
                        }
                    }
                    Swatches(selection: Binding(get: { item.tintIndex ?? 0 }, set: { item.tintIndex = $0 }))
                    Picker("Thời điểm", selection: Binding(get: { item.period ?? 0 }, set: { item.period = $0 })) {
                        ForEach(0..<4, id: \.self) { i in Text(periodNames[i]).tag(i) }
                    }
                    TextField("Ghi chú", text: Binding(get: { item.note ?? "" }, set: { item.note = $0 }), axis: .vertical)
                }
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

private let periodNames: [LocalizedStringKey] = ["Cả ngày", "Buổi sáng", "Buổi chiều", "Buổi tối"]
private let habitSymbols = ["star.fill", "book.fill", "figure.walk", "drop.fill", "moon.fill", "sun.max.fill",
                            "heart.fill", "leaf.fill", "pencil", "music.note", "dumbbell.fill", "laptopcomputer"]

private struct Swatches: View {
    @Binding var selection: Int
    private let names: [LocalizedStringKey] = ["Xanh lá", "Xanh dương", "Cam", "Tím", "Hồng", "Xanh ngọc"]
    var body: some View {
        VStack(alignment: .leading) {
            Text("Màu sắc").font(.subheadline)
            HStack {
                ForEach(habitColors.indices, id: \.self) { i in
                    Button { selection = i } label: {
                        Circle().fill(habitColors[i]).frame(width: 30, height: 30)
                            .overlay { if selection == i { Image(systemName: "checkmark").bold().foregroundStyle(.white) } }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }.buttonStyle(.plain).accessibilityLabel(Text(names[i]))
                        .accessibilityIdentifier("color.\(i)").accessibilityAddTraits(selection == i ? .isSelected : [])
                }
            }
        }
    }
}

private struct ActivityScreen: View {
    let book: Journal
    let today: Date
    @State private var selected: UUID?
    @State private var pickedYear: Int?
    @State private var date: Date?
    @State private var export: UIImage?
    private var currentYear: Int { day(from: today) / 10000 }
    private var year: Int { pickedYear ?? currentYear }
    private var journal: Journal { book.filtered(by: selected) }
    private var title: String { book.items.first { $0.id == selected }?.name ?? String(localized: "Tất cả") }
    private var focus: Date {
        date ?? (year == currentYear ? today : Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: 12, day: 31))!)
    }

    var body: some View {
        List {
            Section {
                Picker("Thói quen", selection: $selected) {
                    Text("Tất cả").tag(nil as UUID?)
                    ForEach(book.items) { habit in Text(habit.name).tag(Optional(habit.id)) }
                }.accessibilityIdentifier("habitFilter")
                HStack {
                    Button { pickedYear = year - 1; date = nil } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Năm trước").accessibilityIdentifier("previousYear").disabled(year <= 1)
                    Spacer()
                    Text(String(year)).font(.headline).accessibilityIdentifier("year")
                    Spacer()
                    Button { pickedYear = year + 1; date = nil } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Năm sau").accessibilityIdentifier("nextYear").disabled(year >= currentYear)
                }.buttonStyle(.borderless)
                HStack(alignment: .top) {
                    VStack(spacing: 3) {
                        Color.clear.frame(height: 18)
                        ForEach([1,2,3,4,5,6,0], id: \.self) { index in
                            Text(Calendar.autoupdatingCurrent.shortWeekdaySymbols[index])
                                .font(.caption2).foregroundStyle(.secondary).frame(height: 24)
                        }
                    }.fixedSize()
                    ScrollView(.horizontal, showsIndicators: false) {
                        YearGrid(journal: journal, year: year, today: today, selection: focus, size: 24) { date = $0 }
                    }.defaultScrollAnchor(.trailing).id(year)
                }
                Text("Vuốt ngang để xem cả năm. Chạm một ô để xem ngày đó.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                let key = day(from: focus)
                let list = journal.active(key)
                if list.isEmpty { Text("Chưa có lịch").foregroundStyle(.secondary) }
                ForEach(list) { habit in
                    Label {
                        Text(habit.name)
                    } icon: {
                        Image(systemName: habit.checks.contains(key) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(habitColor(habit.tintIndex))
                    }
                }
            } header: {
                Text(focus, format: .dateTime.day().month(.wide).year()).accessibilityIdentifier("focusDate")
            }
            Section("Toàn bộ lịch sử") {
                LabeledContent("Chuỗi hiện tại", value: String(journal.streak(today)))
                LabeledContent("Chuỗi dài nhất", value: String(journal.longest(through: today)))
            }
        }
        .navigationTitle("Hoạt động")
        .toolbar {
            Button("Xuất ảnh", systemImage: "square.and.arrow.up") {
                let card = VStack(alignment: .leading, spacing: 18) {
                    Text("Daybit  ·  " + String(year)).font(.largeTitle.bold())
                    Text(title).font(.title2)
                    YearGrid(journal: journal, year: year, today: today, selection: nil, size: 14) { _ in }
                }.padding(36).background(Color.white).environment(\.colorScheme, .light)
                let renderer = ImageRenderer(content: card)
                renderer.scale = 2
                export = renderer.uiImage
            }.accessibilityIdentifier("export")
        }
        .sheet(isPresented: Binding(get: { export != nil }, set: { if !$0 { export = nil } })) {
            if let export {
                VStack(spacing: 24) {
                    Image(uiImage: export).resizable().scaledToFit()
                    ShareLink(item: Image(uiImage: export), preview: SharePreview("Daybit", image: Image(uiImage: export))) {
                        Label("Chia sẻ", systemImage: "square.and.arrow.up")
                    }.buttonStyle(.borderedProminent)
                }.padding().presentationDetents([.medium, .large])
            }
        }
    }
}

private struct YearGrid: View {
    let journal: Journal
    let year: Int
    let today: Date
    let selection: Date?
    let size: CGFloat
    let choose: (Date) -> Void
    private let calendar = Calendar(identifier: .gregorian)

    var body: some View {
        let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1))!
        let leading = (calendar.component(.weekday, from: start) + 5) % 7
        let days = calendar.range(of: .day, in: .year, for: start)!.count
        // Khi xem năm hiện tại, neo mép phải vào tuần này. Ảnh xuất vẫn đủ năm.
        let visible = selection != nil && calendar.component(.year, from: today) == year
            ? calendar.ordinality(of: .day, in: .year, for: today) ?? days : days
        let weeks = (leading + visible + 6) / 7
        let map = GridMap(journal: journal, today: today, weeks: weeks)
        HStack(alignment: .top, spacing: 3) {
            ForEach(0..<weeks, id: \.self) { column in
                VStack(spacing: 3) {
                    let offset = column * 7 - leading
                    let monday = calendar.date(byAdding: .day, value: max(0, offset), to: start)!
                    let first = calendar.component(.day, from: monday)
                    Text(offset <= 0 || (first <= 7 && calendar.component(.month, from: monday) > 1) ? String(calendar.component(.month, from: monday)) : "")
                        .font(.caption2).frame(width: size, height: 18)
                    ForEach(0..<7, id: \.self) { row in
                        cell(offset + row, start: start, count: days, map: map)
                    }
                }
            }
        }
    }

    @ViewBuilder func cell(_ offset: Int, start: Date, count: Int, map: GridMap) -> some View {
        if offset >= 0, offset < count, let value = calendar.date(byAdding: .day, value: offset, to: start), value <= today {
            let key = day(from: value)
            let score = journal.score(key)
            let selected = selection.map { calendar.isDate($0, inSameDayAs: value) } ?? false
            RoundedRectangle(cornerRadius: 4)
                .fill(map.color(score)).frame(width: size, height: size)
                .overlay { if selected { RoundedRectangle(cornerRadius: 4).stroke(.primary, lineWidth: 2) } }
                .onTapGesture { choose(value) }
                .accessibilityLabel(value.formatted(date: .abbreviated, time: .omitted))
                .accessibilityValue(score?.formatted(.percent) ?? String(localized: "Chưa có lịch"))
                .accessibilityIdentifier("day-\(key)").accessibilityAddTraits(.isButton)
                .accessibilityAction { choose(value) }
        } else { Color.clear.frame(width: size, height: size) }
    }
}
