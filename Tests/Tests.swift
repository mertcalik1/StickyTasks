// Command-line tests for StickyTasks' model logic. Run with ./test.sh.
// test.sh compiles this file together with Sources/main.swift (minus its app start-up).

import Foundation

var failures = 0

func check(_ label: String, _ ok: Bool) {
    print(ok ? "  PASS" : "  FAIL", label)
    if !ok { failures += 1 }
}

func titles(_ items: [String]) -> [String] { SmartSort.ordered(items, title: { $0 }) }

print("Smart Sort")
check("numbered names sort, others stay", titles(["Ödev 2", "Midterm", "Ödev 1", "Final"]) == ["Ödev 1", "Midterm", "Ödev 2", "Final"])
check("numbers compare as numbers", titles(["Week 10", "Week 2", "Week 1"]) == ["Week 1", "Week 2", "Week 10"])
check("case-insensitive", titles(["Ödev 2", "ödev 1"]) == ["ödev 1", "Ödev 2"])
check("spaces/punctuation ignored", titles(["(Grup) Ödev 2", "(Grup)Ödev 1 "]) == ["(Grup)Ödev 1 ", "(Grup) Ödev 2"])
check("different names never move", titles(["Quiz 2", "Ödev 1"]) == ["Quiz 2", "Ödev 1"])
check("multi-part numbers", titles(["Chapter 2.3", "Chapter 2.1", "Chapter 1.9"]) == ["Chapter 1.9", "Chapter 2.1", "Chapter 2.3"])
var sorted = Board()
sorted.sections = [
    TaskSection(title: "Hafta 3"),
    TaskSection(title: "Hafta 1", items: [
        TaskItem(title: "Soru 5"),
        TaskItem(title: "Soru 2", children: [TaskItem(title: "b 2"), TaskItem(title: "b 1")]),
    ]),
]
sorted.applySmartSort()
check("headings, tasks and subtasks all sort",
      sorted.sections.map(\.title) == ["Hafta 1", "Hafta 3"]
      && sorted.sections[0].items.map(\.title) == ["Soru 2", "Soru 5"]
      && sorted.sections[0].items[0].children.map(\.title) == ["b 1", "b 2"])

print("Text export / import")
func shape(_ b: Board) -> [[String]] {
    b.sections.map { s in
        var out = [s.title]
        func walk(_ items: [TaskItem], _ depth: Int) {
            for i in items { out.append("\(depth)|\(i.title)|\(i.note)|\(i.done)"); walk(i.children, depth + 1) }
        }
        walk(s.items, 0)
        return out
    }
}
let sample = Sample.boards[0]
let roundTrip = TextFormat.parse(TextFormat.export(sample), fallbackName: "x")
check("round trip keeps name", roundTrip.name == sample.name)
check("round trip keeps every task, note, tick and level", shape(roundTrip) == shape(sample))
let plain = TextFormat.parse("Groceries:\nmilk\n  2 litres\n* eggs — 12\n[x] bread\nWork:\n- email Ali", fallbackName: "Pasted")
check("plain list: headings, subtasks, notes, ticks",
      shape(plain) == [["Groceries", "0|milk||false", "1|2 litres||false", "0|eggs|12|false", "0|bread||true"],
                       ["Work", "0|email Ali||false"]])
check("no # line → fallback name", plain.name == "Pasted")
var tricky = Board()
tricky.sections = [TaskSection(title: "Notes — week 3", items: [
    TaskItem(title: "A — B"),
    TaskItem(title: "Plan", note: "x — y"),
    TaskItem(title: "Dash—no spaces", note: "%30"),
    TaskItem(title: "[x] looks done"),
    TaskItem(title: "Ends with colon:"),
])]
let trickyBack = TextFormat.parse(TextFormat.export(tricky), fallbackName: "x")
check("em dash in a title survives a round trip", shape(trickyBack) == shape(tricky))
check("export file name drops / and :", TextFormat.fileName(for: "Proje/Ödev: 2") == "Proje-Ödev- 2.md")
check("empty name exports as Sticker.md", TextFormat.fileName(for: "  ") == "Sticker.md")

print("Line editing (Delete, Tab, Shift-Tab)")
let a = TaskItem(title: "A"), empty = TaskItem(title: "", note: "%30"), c = TaskItem(title: "C")
var lines = Board()
lines.sections = [TaskSection(title: "H", items: [a, empty, c]), TaskSection(title: "", items: [])]
check("line order", lines.lineOrder == [lines.sections[0].id, a.id, empty.id, c.id, lines.sections[1].id])
check("emptied task with a note can be deleted", lines.canRemoveLine(empty.id))
check("task with text can't be deleted", !lines.canRemoveLine(a.id))
lines.removeLine(empty.id)
check("delete removes the line", lines.sections[0].items.map(\.id) == [a.id, c.id])
check("empty heading can be deleted", lines.canRemoveLine(lines.sections[1].id))
lines.indentTask(c.id)
check("Tab makes a subtask", lines.sections[0].items.count == 1 && lines.sections[0].items[0].children.map(\.id) == [c.id])
check("first line can't be indented", !lines.indentTask(a.id))
check("task with subtasks can't be deleted", !lines.canRemoveLine(a.id))
lines.outdentTask(c.id)
check("Shift-Tab moves it back out", lines.sections[0].items.map(\.id) == [a.id, c.id])

print("Caret column on ↑/↓")
// Lines of length 10, 3 and 12; start at column 8 in the first and press ↓ twice.
var column = CaretColumn.target(caret: 8, length: 10, sticky: nil)
check("first move keeps the column", column == 8)
check("short line puts caret at its end", CaretColumn.place(column, length: 3) == 3)
column = CaretColumn.target(caret: 3, length: 3, sticky: column)
check("next move remembers the original column", column == 8)
check("longer line gets the original column back", CaretColumn.place(column, length: 12) == 8)
check("caret moved by hand starts a new column", CaretColumn.target(caret: 1, length: 3, sticky: 8) == 1)
check("caret at start stays at start", CaretColumn.place(CaretColumn.target(caret: 0, length: 5, sticky: nil), length: 9) == 0)
check("Delete's 'end of line' marker", CaretColumn.place(.max, length: 7) == 7)

print("Held keys (auto-repeat)")
check("fresh repeat is used", !KeyRepeat.isStale(isRepeat: true, age: 0.005))
check("repeat that waited in the queue is dropped", KeyRepeat.isStale(isRepeat: true, age: 0.2))
check("a real key press is never dropped, however late", !KeyRepeat.isStale(isRepeat: false, age: 2))
// Simulate holding ↓ for 1 s at 30 repeats/s while each move takes 80 ms, then releasing:
// every repeat that waited longer than maxAge is dropped, so nothing runs on after release.
var busyUntil = 0.0, moves = 0, lastMove = 0.0
for n in 0..<30 {
    let sent = Double(n) / 30
    let handled = max(sent, busyUntil)
    if n == 0 || !KeyRepeat.isStale(isRepeat: true, age: handled - sent) {
        moves += 1; busyUntil = handled + 0.08; lastMove = handled
    }
}
check("cursor stops right after the key is released (last move by 1.0 s)", lastMove <= 1.0)
check("still moves several lines while held", moves >= 5)

print("Small stickers")
let narrow = StickerLayout.noteWidth(rowWidth: 180, fontSize: 13, checkboxes: true)
check("narrow sticker: task text keeps room for 5 characters", 180 - (13 + 3 + 16 + 18) - narrow.max >= 13 * 5 - 0.001)
check("narrow sticker: note shrinks below its usual width", narrow.min < 13 * 6.5)
let tiny = StickerLayout.noteWidth(rowWidth: 60, fontSize: 13, checkboxes: true)
check("very narrow sticker: note gives up all its space", tiny.min == 0 && tiny.max == 0)
let wide = StickerLayout.noteWidth(rowWidth: 400, fontSize: 13, checkboxes: true)
check("wide sticker: note keeps its usual column and room to grow", wide.min == 13 * 6.5 && wide.max == 13 * 20)
check("dragging a collapsed sticker taller opens it", StickerLayout.expandsOnResize(height: 300, collapsedHeight: 40))
check("a tiny drag keeps it collapsed", !StickerLayout.expandsOnResize(height: 50, collapsedHeight: 40))

check("expand after a collapsed sticker was dragged a bit taller gives full height",
      StickerLayout.expandedHeight(current: 60, remembered: 475) == 475)
check("expand from the title bar uses the remembered height", StickerLayout.expandedHeight(current: 40, remembered: 520) == 520)
check("expand never opens smaller than the open minimum", StickerLayout.expandedHeight(current: 40, remembered: 90) == 150)
check("expand keeps an already open-sized window", StickerLayout.expandedHeight(current: 300, remembered: 475) == nil)
check("collapse doesn't remember a tiny height", StickerLayout.heightToRemember(current: 60) == nil)
check("collapse remembers a normal height", StickerLayout.heightToRemember(current: 475) == 475)

let barDrag = StickerLayout.clampedSize(width: 120, height: 12)
check("shrinking stops exactly at the collapsed bar's size", barDrag.width == 220 && barDrag.height == 40)
let openDrag = StickerLayout.clampedSize(width: 300, height: 60)
check("an open sticker can be dragged down toward the bar", openDrag.width == 300 && openDrag.height == 60)
let bigger = StickerLayout.clampedSize(width: 400, height: 500)
check("making it bigger is never limited", bigger.width == 400 && bigger.height == 500)
check("dragged down to the bar → becomes the bar", StickerLayout.snapsToBar(height: 40) && StickerLayout.snapsToBar(height: 58))
check("a short open sticker stays open", !StickerLayout.snapsToBar(height: 120))
check("a short open sticker keeps its size at launch", StickerLayout.expandedHeight(current: 100, remembered: 475) == nil)
check("after snapping, ⌄ reopens to the height before the drag",
      StickerLayout.heightToRemember(current: 475) == 475 && StickerLayout.expandedHeight(current: 40, remembered: 475) == 475)

print("Folding subtasks")
let parent = TaskItem(title: "Ödevler", children: [TaskItem(title: "Ödev 1"), TaskItem(title: "Ödev 2")])
let after = TaskItem(title: "Final")
var folding = Board()
folding.sections = [TaskSection(title: "H", items: [parent, after])]
check("open task: ↑/↓ visit its subtasks", folding.lineOrder.count == 5)
folding.sections[0].items[0].collapsed = true
check("folded task: ↑/↓ skip its hidden subtasks", folding.lineOrder == [folding.sections[0].id, parent.id, after.id])
folding.indentTask(after.id)
check("Tab into a folded task unfolds it so the line stays visible",
      !folding.sections[0].items[0].collapsed && folding.sections[0].items[0].children.last?.id == after.id)
check("a task knows what's under it", parent.contains(parent.children[1].id) && !parent.contains(after.id))
var nested = TaskItem(title: "Proje", children: [TaskItem(title: "a", children: [TaskItem(title: "a1")]), TaskItem(title: "b")])
check("open task shows no hint", nested.foldedHint == nil)
nested.collapsed = true
check("folded task counts every hidden subtask", nested.foldedHint == "3 subtasks")
nested.children = [TaskItem(title: "only")]
check("one hidden subtask reads '1 subtask'", nested.foldedHint == "1 subtask")
let oldTask = #"{"id":"44444444-4444-4444-4444-444444444444","title":"t","note":"","done":false,"children":[]}"#
check("tasks saved before folding existed still load",
      (try? JSONDecoder().decode(TaskItem.self, from: Data(oldTask.utf8)))?.collapsed == false)

print("Long lines and Return")
check("a line break in a title becomes a space", oneLine("İlk satır\nikinci satır") == "İlk satır ikinci satır")
var ret = Board()
let r1 = TaskItem(title: "one"), r2 = TaskItem(title: "two")
ret.sections = [TaskSection(title: "H", collapsed: true, items: [r1, r2])]
let afterOne = ret.insertLine(after: r1.id)
check("Return on a task adds an empty line right below it",
      ret.sections[0].items.map(\.id) == [r1.id, afterOne!, r2.id] && ret.sections[0].items[1].title.isEmpty)
let top = ret.insertLine(after: ret.sections[0].id)
check("Return on a heading adds a line at the top and opens the heading",
      ret.sections[0].items.first?.id == top && !ret.sections[0].collapsed)
let child = TaskItem(title: "c")
ret.sections[0].items[0].children = [child]
let afterChild = ret.insertLine(after: child.id)
check("Return on a subtask stays at the same level", ret.sections[0].items[0].children.map(\.id) == [child.id, afterChild!])
let longTitle = TaskItem(title: String(repeating: "uzun başlık ", count: 20) + "son")
var longBoard = Board(); longBoard.sections = [TaskSection(title: "H", items: [longTitle])]
check("long titles survive text export/import", TextFormat.parse(TextFormat.export(longBoard), fallbackName: "x").sections[0].items[0].title == longTitle.title)

print("Clicking the app icon")
let ids3 = [UUID(), UUID(), UUID()]
check("open stickers just come forward, nothing new opens",
      Reopen.stickerToShow(visible: [true, false, false], ids: ids3, lastActive: ids3[2]) == nil)
check("all hidden: only the sticker used last comes back",
      Reopen.stickerToShow(visible: [false, false, false], ids: ids3, lastActive: ids3[1]) == ids3[1])
check("all hidden, none used yet: just the first one",
      Reopen.stickerToShow(visible: [false, false, false], ids: ids3, lastActive: nil) == ids3[0])
check("a deleted 'last used' sticker falls back to the first",
      Reopen.stickerToShow(visible: [false, false, false], ids: ids3, lastActive: UUID()) == ids3[0])

print("Saved data compatibility")
let old = #"[{"id":"11111111-1111-1111-1111-111111111111","name":"Old","color":"blue","wide":true,"fontSize":13,"sections":[]}]"#
let decoded = try? JSONDecoder().decode([Board].self, from: Data(old.utf8))
check("old boards.json without new fields still loads", decoded?.first?.name == "Old")
check("old Wide Spacing becomes kerning", (decoded?.first?.kern ?? 0) > 0)
var styled = Board()
styled.bold = true; styled.fontSize = 20; styled.color = .pink; styled.customFontName = "Avenir"
var target = Board()
target.copyAppearance(from: styled)
check("Copy/Paste Style copies the look", target.bold && target.fontSize == 20 && target.color == .pink && target.customFontName == "Avenir")

print(failures == 0 ? "\nAll tests passed." : "\n\(failures) test(s) failed.")
exit(failures == 0 ? 0 : 1)
