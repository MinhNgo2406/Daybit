#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
file=$(mktemp -d)/main.swift
trap 'rm -f "$file"; rmdir "$(dirname "$file")"' EXIT
echo 'import Foundation'  > "$file"
sed -n '/^func day(/,/^    static let defaults/{ /static let defaults/d;p;}' Shared.swift >> "$file"
echo '}' >> "$file"
sed -n '/^extension Journal {/,/^}/p' Shared.swift >> "$file"
cat >> "$file" <<'SWIFT'
let cal = Calendar(identifier: .gregorian)
let monday = cal.date(from: DateComponents(year: 2026, month: 12, day: 14))!
var habit = Habit(name: "Test", start: 20261214)
habit.checks = [20261214, 20261216]
habit.schedule([2,3], from: 20261214)
habit.schedule([4], from: 20261215)
let book = Journal(items: [habit])
assert(book.score(20261214) == 1)
assert(book.score(20261215) == nil)
assert(book.streak(cal.date(byAdding: .day, value: 1, to: monday)!) == 0)
assert(book.streak(cal.date(byAdding: .day, value: 2, to: monday)!) == 1)
assert(book.score(20261221) == nil)
var sample = (1...4).map { Habit(name: String($0), start: 20261214) }
for count in 0...4 {
    let progress = DailyProgress(habits: sample, day: 20261214)
    assert(progress.completed == count && progress.total == 4)
    assert(progress.fraction == Double(count) / 4)
    assert(Journal(items: sample).score(20261214) == progress.fraction)
    if count < 4 { sample[count].checks.insert(20261214) }
}
sample[0].checks.remove(20261214)
assert(Journal(items: sample).score(20261214) == 0.75)
var reminder = Habit(name: "Test", start: 20261214, reminder: 480)
reminder.schedule([2,4], from: 20261214)
reminder.checks.insert(20261214)
let queue = Journal(items: [reminder]).upcoming(after: monday)
assert(queue.count == 64)
assert(day(from: queue[0].1) == 20261216)
assert(day(from: queue[1].1) == 20261221)
reminder.end = 20261214
assert(Journal(items: [reminder]).upcoming(after: monday).isEmpty)
let data = try JSONEncoder().encode(book)
let decoded = try JSONDecoder().decode(Journal.self, from: data)
assert(decoded.score(20261214) == 1 && decoded.score(20261215) == nil)
assert(decoded.items[0].checks == habit.checks)
let sunday = cal.date(byAdding: .day, value: 6, to: monday)!
assert(day(1, from: sunday) == 20261221)
let yearEnd = cal.date(from: DateComponents(year: 2026, month: 12, day: 31))!
assert(day(1, from: yearEnd) == 20270101)
let leap = cal.date(from: DateComponents(year: 2028, month: 3, day: 1))!
assert(day(-1, from: leap) == 20280229)
var changed = habit
changed.schedule([2], from: 20261215)
changed.schedule([3], from: 20261215)
assert(changed.weekdays(on: 20261215) == [3])
assert(changed.weekdays(on: 20261214) == [2,3])
changed.end = 20261216
assert(Journal(items: [changed]).active(20261216).isEmpty)
assert(Journal(items: [changed]).score(20261214) == 1)
let legacy = #"{"items":[{"id":"65B23184-4482-46B9-B125-5B32CC708126","name":"Read","start":20261201,"end":9223372036854775807,"checks":[20261214]}]}"#
let old = try JSONDecoder().decode(Journal.self, from: Data(legacy.utf8))
assert(old.items.first?.symbol == nil && old.score(20261214) == 1)
var first = Habit(name: "Read", start: 20261230, checks: [20261230,20261231,20270101,20270103])
first.symbol = "book.fill"
first.note = "one page"
first.period = 1
var other = Habit(name: "Walk", start: 20261230, checks: [20261231,20270101])
other.period = 2
var third = Habit(name: "Water", start: 20261230, checks: [20261231,20270101])
third.period = 1
var journal = Journal(items: [first, other, third])
let jan = cal.date(byAdding: .day, value: 3, to: yearEnd)!
assert(journal.longest(through: jan) == 2)
assert(journal.filtered(by: first.id).longest(through: jan) == 3)
assert(journal.filtered(by: first.id).streak(jan) == 1)
assert(journal.filtered(by: other.id).streak(jan) == 0)
assert(journal.filtered(by: first.id).longest(through: yearEnd) == 2)
journal.reorder([third.id, first.id])
assert(journal.items.map { $0.id } == [third.id, other.id, first.id])
assert(journal.items[2].checks == first.checks)
journal.palette = 3
let saved = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(journal))
assert(saved.items[2].note == first.note && saved.palette == 3 && saved.items[2].period == 1)
print("OK")
SWIFT
swift -module-cache-path /private/tmp/daybitModules "$file"
