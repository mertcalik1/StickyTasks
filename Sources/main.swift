import AppKit
import Combine
import ServiceManagement
import UniformTypeIdentifiers
import SwiftUI

// MARK: - Model

struct TaskItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var note = ""
    var done = false
    var children: [TaskItem] = []
    /// Subtasks folded away under this task.
    var collapsed = false

    /// Number of subtasks under this task, at any depth.
    var descendantCount: Int { children.reduce(0) { $0 + 1 + $1.descendantCount } }

    /// Faint hint shown after a folded task's title, e.g. "3 subtasks".
    var foldedHint: String? {
        guard collapsed, descendantCount > 0 else { return nil }
        return descendantCount == 1 ? "1 subtask" : "\(descendantCount) subtasks"
    }

    /// Whether `id` is this task or anywhere under it.
    func contains(_ id: UUID) -> Bool {
        self.id == id || children.contains { $0.contains(id) }
    }

    var counts: (done: Int, total: Int) {
        children.reduce((done ? 1 : 0, 1)) { acc, child in
            let c = child.counts
            return (acc.0 + c.done, acc.1 + c.total)
        }
    }

    mutating func setDone(_ value: Bool) {
        done = value
        for i in children.indices { children[i].setDone(value) }
    }
}

// Decode tolerantly so tasks saved before a field existed still load.
extension TaskItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        children = try c.decodeIfPresent([TaskItem].self, forKey: .children) ?? []
        collapsed = try c.decodeIfPresent(Bool.self, forKey: .collapsed) ?? false
    }
}

struct TaskSection: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var collapsed = false
    var items: [TaskItem] = []

    var counts: (done: Int, total: Int) {
        items.reduce((0, 0)) { acc, item in
            let c = item.counts
            return (acc.0 + c.done, acc.1 + c.total)
        }
    }
}

enum StickyLevel: String, Codable, CaseIterable, Identifiable {
    case desktop, normal, floating
    var id: String { rawValue }
    var label: String {
        switch self {
        case .desktop: return "On Desktop (behind windows)"
        case .normal: return "Normal Window"
        case .floating: return "Float on Top"
        }
    }
}

enum NoteColor: String, Codable, CaseIterable, Identifiable {
    case blue, yellow, pink, green, purple, orange, gray
    var id: String { rawValue }
    var label: String {
        switch self {
        case .blue: return "Blue"
        case .yellow: return "Yellow"
        case .pink: return "Pink"
        case .green: return "Green"
        case .purple: return "Purple"
        case .orange: return "Orange"
        case .gray: return "Gray"
        }
    }
    var color: Color {
        switch self {
        case .blue: return Color(red: 0.70, green: 0.93, blue: 0.99)
        case .yellow: return Color(red: 1.00, green: 0.97, blue: 0.70)
        case .pink: return Color(red: 1.00, green: 0.82, blue: 0.89)
        case .green: return Color(red: 0.79, green: 0.95, blue: 0.78)
        case .purple: return Color(red: 0.87, green: 0.81, blue: 1.00)
        case .orange: return Color(red: 1.00, green: 0.86, blue: 0.68)
        case .gray: return Color(red: 0.93, green: 0.93, blue: 0.93)
        }
    }
}

enum FontStyle: String, Codable, CaseIterable, Identifiable {
    case system, rounded, serif, mono, marker, noteworthy, chalkboard
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .mono: return "Typewriter"
        case .marker: return "Marker Felt"
        case .noteworthy: return "Noteworthy"
        case .chalkboard: return "Chalkboard"
        }
    }

    func font(size: Double, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        let base: Font
        switch self {
        case .system: base = .system(size: size, weight: weight)
        case .rounded: base = .system(size: size, weight: weight, design: .rounded)
        case .serif: base = .system(size: size, weight: weight, design: .serif)
        case .mono: base = .system(size: size, weight: weight, design: .monospaced)
        case .marker: base = .custom("Marker Felt", size: size).weight(weight)
        case .noteworthy: base = .custom("Noteworthy", size: size).weight(weight)
        case .chalkboard: base = .custom("Chalkboard SE", size: size).weight(weight)
        }
        return italic ? base.italic() : base
    }
}

struct Board: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "New Sticker"
    var color: NoteColor = .yellow
    /// Hex like "#A1B2C3"; overrides `color` when set.
    var customColor: String?
    /// Hex text color; black when nil.
    var textColor: String?
    var fontStyle: FontStyle = .system
    /// Font picked in the Fonts panel (PostScript name); overrides `fontStyle` when set.
    var customFontName: String?
    var italic = false
    var bold = false
    var underline = false
    var strikethrough = false
    var outline = false
    /// Letter spacing in points (Font ▸ Kern).
    var kern = 0.0
    /// Old "Wide Spacing" flag; only read to migrate into `kern`.
    var wide = false
    var showCheckboxes = true
    /// Window ▸ Collapse: only the title bar shows.
    var collapsedSticker = false
    var expandedHeight: Double?
    var createdAt = Date()
    var opacity = 0.95
    var fontSize = 13.0
    var hideDone = false
    var smartSort = false
    var stickyVisible = false
    var level: StickyLevel = .desktop
    var sections: [TaskSection] = []

    var background: Color { customColor.flatMap(Color.init(hex:)) ?? color.color }

    var style: NoteStyle {
        NoteStyle(fontStyle: fontStyle, customFontName: customFontName, size: fontSize,
                  italic: italic, bold: bold, underline: underline, strikethrough: strikethrough,
                  outline: outline, kern: kern, checkboxes: showCheckboxes,
                  ink: textColor.flatMap(Color.init(hex:)) ?? .black, paper: background)
    }

    /// Copies everything about how a sticker looks (not its name or tasks).
    mutating func copyAppearance(from other: Board) {
        color = other.color
        customColor = other.customColor
        textColor = other.textColor
        fontStyle = other.fontStyle
        customFontName = other.customFontName
        italic = other.italic
        bold = other.bold
        underline = other.underline
        strikethrough = other.strikethrough
        outline = other.outline
        kern = other.kern
        showCheckboxes = other.showCheckboxes
        opacity = other.opacity
        fontSize = other.fontSize
        level = other.level
    }
}

/// Everything the task views need to draw text in a board's chosen look.
struct NoteStyle {
    var fontStyle: FontStyle = .system
    var customFontName: String?
    var size = 13.0
    var italic = false
    var bold = false
    var underline = false
    var strikethrough = false
    var outline = false
    var kern = 0.0
    var checkboxes = true
    var ink: Color = .black
    var paper: Color = .white

    var tracking: Double { kern }

    func font(_ delta: Double = 0, weight: Font.Weight = .regular) -> Font {
        let w = bold ? weight.bolder : weight
        if let customFontName {
            let base = Font.custom(customFontName, size: size + delta).weight(w)
            return italic ? base.italic() : base
        }
        return fontStyle.font(size: size + delta, weight: w, italic: italic)
    }

    /// Text color, or the paper color when the letters are drawn as outlines.
    func textColor(dimmed: Bool = false) -> Color {
        outline ? paper : (dimmed ? ink.opacity(0.45) : ink)
    }
}

extension View {
    /// Font ▸ Outline: hollow letters, drawn as paper-colored text with a thin ink edge.
    @ViewBuilder
    func outlined(_ on: Bool, _ ink: Color) -> some View {
        if on {
            shadow(color: ink, radius: 0, x: 0.7, y: 0)
                .shadow(color: ink, radius: 0, x: -0.7, y: 0)
                .shadow(color: ink, radius: 0, x: 0, y: 0.7)
                .shadow(color: ink, radius: 0, x: 0, y: -0.7)
        } else {
            self
        }
    }
}

extension Font.Weight {
    var bolder: Font.Weight {
        switch self {
        case .regular, .light, .thin, .ultraLight: return .bold
        case .medium, .semibold: return .heavy
        default: return .black
        }
    }
}

extension Color {
    init?(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    var hex: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .black
        return String(format: "#%02X%02X%02X",
                      Int((c.redComponent * 255).rounded()),
                      Int((c.greenComponent * 255).rounded()),
                      Int((c.blueComponent * 255).rounded()))
    }
}

// Decode tolerantly so fields added in later versions don't wipe saved data.
extension Board {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Board()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? d.id
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        color = (try? c.decodeIfPresent(NoteColor.self, forKey: .color)) ?? d.color
        customColor = try c.decodeIfPresent(String.self, forKey: .customColor)
        textColor = try c.decodeIfPresent(String.self, forKey: .textColor)
        fontStyle = (try? c.decodeIfPresent(FontStyle.self, forKey: .fontStyle)) ?? d.fontStyle
        italic = try c.decodeIfPresent(Bool.self, forKey: .italic) ?? d.italic
        customFontName = try c.decodeIfPresent(String.self, forKey: .customFontName)
        strikethrough = try c.decodeIfPresent(Bool.self, forKey: .strikethrough) ?? d.strikethrough
        outline = try c.decodeIfPresent(Bool.self, forKey: .outline) ?? d.outline
        kern = try c.decodeIfPresent(Double.self, forKey: .kern) ?? d.kern
        collapsedSticker = try c.decodeIfPresent(Bool.self, forKey: .collapsedSticker) ?? d.collapsedSticker
        expandedHeight = try c.decodeIfPresent(Double.self, forKey: .expandedHeight)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? .distantPast
        bold = try c.decodeIfPresent(Bool.self, forKey: .bold) ?? d.bold
        underline = try c.decodeIfPresent(Bool.self, forKey: .underline) ?? d.underline
        wide = try c.decodeIfPresent(Bool.self, forKey: .wide) ?? d.wide
        showCheckboxes = try c.decodeIfPresent(Bool.self, forKey: .showCheckboxes) ?? d.showCheckboxes
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? d.fontSize
        if wide && !c.contains(.kern) { kern = fontSize * 0.12 }
        wide = false
        hideDone = try c.decodeIfPresent(Bool.self, forKey: .hideDone) ?? d.hideDone
        smartSort = try c.decodeIfPresent(Bool.self, forKey: .smartSort) ?? d.smartSort
        stickyVisible = try c.decodeIfPresent(Bool.self, forKey: .stickyVisible) ?? d.stickyVisible
        level = (try? c.decodeIfPresent(StickyLevel.self, forKey: .level)) ?? d.level
        sections = try c.decodeIfPresent([TaskSection].self, forKey: .sections) ?? d.sections
    }
}

/// Puts numbered siblings with the same name in number order ("Ödev 1" before "Ödev 2")
/// while every other item keeps its place.
enum SmartSort {
    /// Numbers in a title, e.g. "Week 2 part 10" → [2, 10]; nil when there are none.
    static func numbers(in title: String) -> [Int]? {
        var result: [Int] = []
        var run = ""
        for ch in title + " " {
            if ch.isASCII, ch.isNumber {
                run.append(ch)
            } else if !run.isEmpty {
                result.append(Int(run.prefix(18)) ?? 0)
                run = ""
            }
        }
        return result.isEmpty ? nil : result
    }

    /// Letters of the title with each number replaced by "#", ignoring case, spaces and
    /// punctuation — so "Ödev 1", "ödev 12" and "(Grup)Ödev 3" vs "(Grup) Ödev 2" pair up.
    static func baseName(_ title: String) -> String {
        var out = ""
        var inNumber = false
        for ch in title.lowercased() {
            if ch.isASCII, ch.isNumber {
                if !inNumber { out.append("#") }
                inNumber = true
            } else {
                if ch.isLetter { out.append(ch) }
                inNumber = false
            }
        }
        return out
    }

    static func ordered<T>(_ items: [T], title: (T) -> String) -> [T] {
        var groups: [String: [Int]] = [:]
        for (index, item) in items.enumerated() where numbers(in: title(item)) != nil {
            groups[baseName(title(item)), default: []].append(index)
        }
        var result = items
        for slots in groups.values where slots.count > 1 {
            let sorted = slots.sorted { a, b in
                let na = numbers(in: title(items[a]))!, nb = numbers(in: title(items[b]))!
                return na == nb ? a < b : na.lexicographicallyPrecedes(nb)
            }
            for (slot, source) in zip(slots, sorted) { result[slot] = items[source] }
        }
        return result
    }
}

extension Board {
    mutating func applySmartSort() {
        func sortItems(_ items: [TaskItem]) -> [TaskItem] {
            SmartSort.ordered(items.map { var i = $0; i.children = sortItems(i.children); return i }, title: \.title)
        }
        let sorted = SmartSort.ordered(sections.map { var s = $0; s.items = sortItems(s.items); return s }, title: \.title)
        if sorted != sections { sections = sorted }
    }
}

// MARK: - Line operations (text-editor keys)

extension Board {
    /// Headings and visible tasks in reading order: the "lines" of a sticker.
    var lineOrder: [UUID] {
        var ids: [UUID] = []
        func walk(_ items: [TaskItem]) {
            for item in items where !(hideDone && item.done) {
                ids.append(item.id)
                if !item.collapsed { walk(item.children) }
            }
        }
        for section in sections {
            ids.append(section.id)
            if !section.collapsed { walk(section.items) }
        }
        return ids
    }

    /// The title text of a heading or task.
    func lineTitle(_ id: UUID) -> String? {
        if let section = sections.first(where: { $0.id == id }) { return section.title }
        return task(id)?.title
    }

    func task(_ id: UUID) -> TaskItem? {
        func find(_ items: [TaskItem]) -> TaskItem? {
            for item in items {
                if item.id == id { return item }
                if let found = find(item.children) { return found }
            }
            return nil
        }
        for section in sections { if let found = find(section.items) { return found } }
        return nil
    }

    /// An empty line can go: a task without subtasks, or a heading without tasks.
    /// A task's side note goes with it, like the rest of an emptied line.
    func canRemoveLine(_ id: UUID) -> Bool {
        if let section = sections.first(where: { $0.id == id }) { return section.title.isEmpty && section.items.isEmpty }
        guard let task = task(id) else { return false }
        return task.title.isEmpty && task.children.isEmpty
    }

    mutating func removeLine(_ id: UUID) {
        if sections.contains(where: { $0.id == id }) { sections.remove(id: id); return }
        func remove(from items: inout [TaskItem]) -> Bool {
            if items.contains(where: { $0.id == id }) { items.remove(id: id); return true }
            for i in items.indices where remove(from: &items[i].children) { return true }
            return false
        }
        for i in sections.indices where remove(from: &sections[i].items) { return }
    }

    /// Tab: the task becomes the last subtask of the task above it.
    @discardableResult
    mutating func indentTask(_ id: UUID) -> Bool {
        func indent(_ items: inout [TaskItem]) -> Bool {
            if let i = items.firstIndex(where: { $0.id == id }) {
                guard i > 0 else { return false }
                let moved = items.remove(at: i)
                items[i - 1].children.append(moved)
                items[i - 1].collapsed = false // keep the moved line visible
                return true
            }
            for i in items.indices where indent(&items[i].children) { return true }
            return false
        }
        for i in sections.indices where indent(&sections[i].items) { return true }
        return false
    }

    /// Return: a new empty task right after a task, or at the top of a heading's tasks.
    /// Returns the new task's id.
    @discardableResult
    mutating func insertLine(after id: UUID) -> UUID? {
        let new = TaskItem()
        if let s = sections.firstIndex(where: { $0.id == id }) {
            sections[s].items.insert(new, at: 0)
            sections[s].collapsed = false
            return new.id
        }
        func insert(_ items: inout [TaskItem]) -> Bool {
            if let i = items.firstIndex(where: { $0.id == id }) {
                items.insert(new, at: i + 1)
                return true
            }
            for i in items.indices where insert(&items[i].children) { return true }
            return false
        }
        for i in sections.indices where insert(&sections[i].items) { return new.id }
        return nil
    }

    /// Shift-Tab: the subtask moves out to sit right after its parent.
    @discardableResult
    mutating func outdentTask(_ id: UUID) -> Bool {
        func outdent(_ items: inout [TaskItem]) -> Bool {
            for i in items.indices {
                if let j = items[i].children.firstIndex(where: { $0.id == id }) {
                    let moved = items[i].children.remove(at: j)
                    items.insert(moved, at: i + 1)
                    return true
                }
                if outdent(&items[i].children) { return true }
            }
            return false
        }
        for i in sections.indices where outdent(&sections[i].items) { return true }
        return false
    }
}

extension Array where Element: Identifiable {
    mutating func remove(id: Element.ID) { removeAll { $0.id == id } }

    mutating func move(id: Element.ID, by offset: Int) {
        guard let i = firstIndex(where: { $0.id == id }), indices.contains(i + offset) else { return }
        swapAt(i, i + offset)
    }

    mutating func insert(_ element: Element, after id: Element.ID) {
        if let i = firstIndex(where: { $0.id == id }) { insert(element, at: i + 1) } else { append(element) }
    }
}

// MARK: - Store

struct FocusRequest: Equatable {
    let id: UUID
    let context: String
    /// Where the caret goes in the line; nil puts it at the end.
    var caret: Int? = nil
}

/// Layout rules that keep a sticker readable when it's made small.
enum StickerLayout {
    /// Width the side note may take in a task row, so the task text keeps at least five
    /// characters' room even in a narrow sticker. The note shrinks first.
    static func noteWidth(rowWidth: Double, fontSize: Double, checkboxes: Bool) -> (min: Double, max: Double) {
        let fixed = (checkboxes ? fontSize + 3 : 0) + 16 + 6 * 3 // checkbox, + button, gaps
        let room = max(0, rowWidth - fixed - fontSize * 5)
        return (min(fontSize * 6.5, room), min(fontSize * 20, room))
    }

    /// Smallest height of an open (not collapsed) sticker.
    static let minimumOpenHeight = 150.0
    /// Height of the collapsed title bar, the smallest a sticker ever gets.
    static let collapsedHeight = 40.0
    /// Narrowest a sticker gets: room for the title and its buttons.
    static let minimumWidth = 220.0

    /// Size a mouse resize may reach: shrinking stops exactly at the collapsed bar's size.
    static func clampedSize(width: Double, height: Double) -> (width: Double, height: Double) {
        (max(width, minimumWidth), max(height, collapsedHeight))
    }

    /// An open sticker dragged down to (about) the bar's height becomes the collapsed bar.
    static func snapsToBar(height: Double) -> Bool {
        height <= collapsedHeight + 20
    }

    /// Height to remember when collapsing; nil keeps the earlier one (a window that was
    /// already tiny would otherwise "remember" a height with no room for tasks).
    static func heightToRemember(current: Double) -> Double? {
        current >= minimumOpenHeight ? current : nil
    }

    /// Height to open a collapsed sticker to: the remembered height, never less than the
    /// open minimum — even if the collapsed sticker was dragged a little taller first.
    static func expandedHeight(current: Double, remembered: Double?) -> Double? {
        guard snapsToBar(height: current) else { return nil } // not bar-sized: keep the user's size
        return max(remembered ?? 400, minimumOpenHeight)
    }

    /// Dragging a collapsed sticker taller than its title bar opens it again.
    static func expandsOnResize(height: Double, collapsedHeight: Double) -> Bool {
        height > collapsedHeight + 20
    }
}

/// Titles wrap onto more lines on screen but are always one line of text: a line break
/// pasted or typed into a title becomes a space.
func oneLine(_ text: String) -> String {
    text.components(separatedBy: .newlines).joined(separator: " ")
}

/// What a click on the app icon (a "reopen") shows.
enum Reopen {
    /// Open stickers just come to the front (nil = nothing new to show). If every sticker is
    /// hidden, only the one used last comes back, not all of them.
    static func stickerToShow(visible: [Bool], ids: [UUID], lastActive: UUID?) -> UUID? {
        guard !visible.contains(true), !ids.isEmpty else { return nil }
        if let lastActive, ids.contains(lastActive) { return lastActive }
        return ids.first
    }
}

/// Key auto-repeat: macOS sends ~30 repeats a second while a key is held. If moving to the
/// next line takes longer than that, repeats pile up in the system's event queue and keep
/// arriving after the key is released. A repeat that waited longer than one repeat interval
/// is stale and is dropped, so the cursor stops as soon as the key is let go.
enum KeyRepeat {
    static let maxAge: Double = 0.04

    static func isStale(isRepeat: Bool, age: Double) -> Bool { isRepeat && age > maxAge }
}

/// Where the caret lands when ↑/↓ moves to another line: the same position as in the
/// line it left. Over several ↑/↓ in a row it keeps the column it started from, so
/// passing a shorter line doesn't pull it to the left.
enum CaretColumn {
    /// - Parameters:
    ///   - caret: caret position in the current line.
    ///   - length: length of the current line.
    ///   - sticky: column remembered from the previous ↑/↓, if that move ended in this line.
    static func target(caret: Int, length: Int, sticky: Int?) -> Int {
        if let sticky, caret == min(sticky, length) { return sticky }
        return caret
    }

    static func place(_ column: Int, length: Int) -> Int { min(max(column, 0), length) }
}

final class FocusCenter: ObservableObject {
    static let shared = FocusCenter()
    @Published var request: FocusRequest?
}

final class Store: ObservableObject {
    static let shared = Store()

    @Published var boards: [Board] = [] { didSet { scheduleSave() } }
    /// Pending "put the cursor here" request; kept in its own object so views that only
    /// care about focus don't redraw on every keystroke.
    var focusRequest: FocusRequest? {
        get { FocusCenter.shared.request }
        set { FocusCenter.shared.request = newValue }
    }
    /// Heading or task whose title field has the cursor.
    var focusedLine: UUID?

    private var saveWork: DispatchWorkItem?
    private let fileURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StickyTasks", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("boards.json")
    }()

    init() {
        if let data = try? Data(contentsOf: fileURL) {
            if let decoded = try? JSONDecoder().decode([Board].self, from: data) {
                boards = decoded
            } else {
                // Keep the unreadable file instead of overwriting it.
                let backup = fileURL.deletingLastPathComponent()
                    .appendingPathComponent("boards-backup-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: fileURL, to: backup)
                boards = Sample.boards
            }
        } else {
            boards = Sample.boards
        }
        saveNow()
    }

    func binding(_ id: UUID) -> Binding<Board> {
        Binding(
            get: { self.boards.first { $0.id == id } ?? Board() },
            set: { newValue in
                if let i = self.boards.firstIndex(where: { $0.id == id }) { self.boards[i] = newValue }
            }
        )
    }

    @discardableResult
    func addBoard(_ template: Board? = nil) -> UUID {
        var board = template ?? Board()
        if template == nil {
            if let style = defaultAppearance {
                board.copyAppearance(from: style)
            } else {
                let colors = NoteColor.allCases
                board.color = colors[boards.count % colors.count]
            }
            board.sections = [TaskSection(title: "Heading")]
        }
        board.stickyVisible = true
        boards.append(board)
        return board.id
    }

    func deleteBoard(_ id: UUID) { boards.remove(id: id) }

    /// Look for new stickers, set with Window ▸ Use as Default.
    var defaultAppearance: Board? {
        get {
            UserDefaults.standard.data(forKey: "defaultAppearance")
                .flatMap { try? JSONDecoder().decode(Board.self, from: $0) }
        }
        set {
            UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "defaultAppearance")
        }
    }

    func requestFocus(_ id: UUID, context: String, caret: Int? = nil) {
        focusRequest = FocusRequest(id: id, context: context, caret: caret)
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(boards) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

enum Sample {
    static func t(_ title: String, _ note: String = "", done: Bool = false, _ children: [TaskItem] = []) -> TaskItem {
        TaskItem(title: title, note: note, done: done, children: children)
    }

    static var boards: [Board] {
        let dersler = Board(
            name: "Dersler",
            color: .blue,
            stickyVisible: true,
            sections: [
                TaskSection(title: "Herkes İçin Yapay Zeka", items: [
                    t("Dosyaları Güncelle", "20/20", done: true),
                    t("Mooc Certification", "%20", done: true),
                    t("Midterm Sunumu", "%30"),
                    t("Final Proje Raporu", "%10"),
                    t("Final Proje", "%40"),
                ]),
                TaskSection(title: "Sürdürülebilir Öğrenme Becerileri", items: [
                    t("Dosyaları Güncelle", done: true),
                    t("Ders Notlarını Güncelle"),
                    t("Okuma Yap"),
                    t("Ödev 1", "%10 · 100/100", done: true),
                    t("Midterm", "%30"),
                    t("(Grup) Ödev 2", "%20"),
                    t("Final", "%40"),
                ]),
                TaskSection(title: "Yükselen Tek. ve İnsanlığın Geleceği", items: [
                    t("Ders Notlarını Güncelle", "", [t("2. Hafta"), t("3. Hafta"), t("5. Hafta")]),
                    t("Okuma Yap"),
                    t("Grup Sunumları", "%30"),
                    t("Midterm", "%30"),
                    t("Final", "%40"),
                ]),
                TaskSection(title: "Mekatronik Sistem Tasarımı", items: [
                    t("Ders Notlarını Güncelle", done: true),
                    t("Okuma Yap / Soru Çöz"),
                    t("Assignment", "%15"),
                    t("Midterm", "%25"),
                    t("Project", "%60"),
                ]),
                TaskSection(title: "Mercedes-Benz", items: [
                    t("Ders Notlarını Güncelle", done: true),
                    t("Okuma Yap"),
                    t("Homework", "%10"),
                    t("Group Project", "%15"),
                    t("Midterm Exam", "%25"),
                    t("Quiz", "%10"),
                    t("Final", "%40"),
                ]),
                TaskSection(title: "Non-Technical Aspects of Engineering", items: [
                    t("Week 1", "Noted", done: true),
                    t("Week 2", "Noted", done: true),
                    t("Week 3"), t("Week 4"), t("Week 5"), t("Week 6"),
                    t("Midterm", "%40"),
                    t("Final", "%60"),
                ]),
                TaskSection(title: "Capstone Project", items: [
                    t("Proje araştırması"),
                ]),
            ]
        )
        let projeler = Board(
            name: "Projeler",
            color: .yellow,
            stickyVisible: true,
            sections: [
                TaskSection(title: "Kopi", items: [t("Name tag almak")]),
                TaskSection(title: "Claude Klavye", items: [t("Kart alınması")]),
                TaskSection(title: "Robot Kol", items: [t("Kart"), t("Rulman"), t("Güç kaynağı")]),
            ]
        )
        return [dersler, projeler]
    }
}

// MARK: - Environment

private struct EditContextKey: EnvironmentKey { static let defaultValue = "main" }
private struct HideDoneKey: EnvironmentKey { static let defaultValue = false }
private struct NoteStyleKey: EnvironmentKey { static let defaultValue = NoteStyle() }
private struct ContentWidthKey: EnvironmentKey { static let defaultValue = 10_000.0 }

extension EnvironmentValues {
    var editContext: String {
        get { self[EditContextKey.self] }
        set { self[EditContextKey.self] = newValue }
    }
    var hideDone: Bool {
        get { self[HideDoneKey.self] }
        set { self[HideDoneKey.self] = newValue }
    }
    /// Width of a sticker's text area, for fitting rows into narrow stickers.
    var contentWidth: Double {
        get { self[ContentWidthKey.self] }
        set { self[ContentWidthKey.self] = newValue }
    }
    var noteStyle: NoteStyle {
        get { self[NoteStyleKey.self] }
        set { self[NoteStyleKey.self] = newValue }
    }
}

func confirm(_ title: String, _ info: String, button: String = "Delete") -> Bool {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = info
    alert.alertStyle = .warning
    alert.addButton(withTitle: button)
    alert.addButton(withTitle: "Cancel")
    return alert.runModal() == .alertFirstButtonReturn
}

/// Puts the cursor in a line. Set right away so a line created in the same update is
/// focused as it appears; checked once more on the next turn in case it wasn't laid out yet.
func moveFocus(_ focus: FocusState<UUID?>.Binding, to id: UUID) {
    focus.wrappedValue = id
    DispatchQueue.main.async {
        if focus.wrappedValue != id { focus.wrappedValue = id }
    }
}

/// Focusing an AppKit text field selects all of its text; put the caret at the end
/// instead, so typing after a jump continues the line rather than replacing it.
func placeCaretAtEnd() {
    DispatchQueue.main.async {
        guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
        editor.setSelectedRange(NSRange(location: (editor.string as NSString).length, length: 0))
    }
}

extension View {
    /// Draws underline / strikethrough under a text field's text. Text fields ignore
    /// SwiftUI's own `.underline()` and `.strikethrough()` while editable, so a clear
    /// copy of the text carries the lines instead.
    func lines(for text: String, font: Font, tracking: Double,
               underline: Color? = nil, strikethrough: Color? = nil) -> some View {
        overlay(alignment: .topLeading) {
            if underline != nil || strikethrough != nil, !text.isEmpty {
                Text(text)
                    .font(font)
                    .tracking(tracking)
                    .underline(underline != nil, color: underline ?? .clear)
                    .strikethrough(strikethrough != nil, color: strikethrough ?? .clear)
                    .foregroundStyle(.clear)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Task rows

struct TaskRow: View {
    @Environment(\.hideDone) var hideDone
    @Environment(\.noteStyle) var style
    @Environment(\.contentWidth) var contentWidth
    @Binding var item: TaskItem
    /// 0 for a heading's tasks, 1 for their subtasks, ...
    var depth = 0
    /// The sticker's one focus tracker: which line has the cursor.
    var focus: FocusState<UUID?>.Binding
    let onDelete: () -> Void
    let onMove: (Int) -> Void

    @State private var hovering = false

    var body: some View {
        let ink = style.ink
        // Without checkboxes a sticker reads like plain text: no marker, no done styling.
        let done = style.checkboxes && item.done
        VStack(alignment: .leading, spacing: 3) {
            // First-line alignment: a wrapped title grows downward, the checkbox stays by its first line.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if style.checkboxes {
                    Button { item.setDone(!item.done) } label: {
                        Image(systemName: item.done ? "checkmark.square.fill" : "square")
                            .font(.system(size: style.size + 1))
                            .foregroundStyle(item.done ? Color.green : ink.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }

                // Long titles wrap onto the next line instead of scrolling out of sight.
                TextField(style.checkboxes ? "Task" : "", text: Binding(
                    get: { item.title }, set: { item.title = oneLine($0) }), axis: .vertical)
                    .textFieldStyle(.plain)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(style.font())
                    .tracking(style.tracking)
                    .lines(for: item.title, font: style.font(), tracking: style.tracking,
                           underline: style.underline ? ink.opacity(0.6) : nil,
                           strikethrough: done || style.strikethrough ? ink.opacity(0.45) : nil)
                    .foregroundStyle(style.textColor(dimmed: done))
                    .outlined(style.outline, ink)
                    // No .onSubmit: Return is handled once, by the app's key handler. A wrapping
                    // field also "submits" when it loses focus, which used to add a second line.
                    .focused(focus, equals: item.id)

                // Folded: how many subtasks are hidden.
                if let hint = item.foldedHint {
                    Text(hint)
                        .font(style.font(-2))
                        .foregroundStyle(ink.opacity(0.35))
                        .fixedSize()
                }

                Button(action: addChild) { Image(systemName: "plus.circle") }
                    .help("Add subtask (or press Tab in the line below)")
                    .buttonStyle(.plain)
                    .disabled(!style.checkboxes)
                    .font(.system(size: style.size - 1))
                    .foregroundStyle(ink.opacity(0.45))
                    .opacity(hovering && style.checkboxes ? 1 : 0)

                // The note hugs the right edge and widens to the left as it gets longer,
                // instead of running off the sticker's right side.
                Text(item.note.isEmpty ? " " : item.note + "  ")
                    .font(style.font(-1))
                    .lineLimit(1)
                    .fixedSize()
                    .hidden()
                    .frame(minWidth: noteWidth.min, maxWidth: noteWidth.max, alignment: .trailing)
                    .overlay {
                        TextField(hovering ? "note" : "", text: $item.note)
                            .textFieldStyle(.plain)
                            .font(style.font(-1))
                            .foregroundStyle(ink.opacity(0.6))
                            .multilineTextAlignment(.trailing)
                    }
                    .fixedSize(horizontal: true, vertical: false)
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            // Added after contentShape: the arrow sits outside the row's rectangle, and a
            // content shape applied over it would make it unclickable.
            .overlay(alignment: .topLeading) {
                // Fold arrow in the left margin, by the first line, only for tasks with subtasks.
                if !item.children.isEmpty {
                    Button(action: toggleCollapsed) {
                        Image(systemName: "chevron.right")
                            .font(.system(size: style.size - 3, weight: .bold))
                            .rotationEffect(.degrees(item.collapsed ? 0 : 90))
                            .frame(width: 14, height: 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(ink.opacity(0.5))
                    .help(item.collapsed ? "Show subtasks" : "Hide subtasks")
                    .offset(x: -17, y: max(0, (style.size * 1.25 - 14) / 2))
                }
            }
            .contextMenu {
                if !item.children.isEmpty {
                    Button(item.collapsed ? "Expand Subtasks" : "Collapse Subtasks", action: toggleCollapsed)
                    Divider()
                }
                Button("Add Subtask", action: addChild)
                Button("Move Up") { onMove(-1) }
                Button("Move Down") { onMove(1) }
                Divider()
                Button("Delete", role: .destructive, action: onDelete)
            }

            if !item.children.isEmpty && !item.collapsed {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach($item.children) { $child in
                        if !(hideDone && child.done) {
                            AnyView(TaskRow(
                                item: $child,
                                depth: depth + 1,
                                focus: focus,
                                onDelete: { [id = child.id] in item.children.remove(id: id) },
                                onMove: { [id = child.id] offset in item.children.move(id: id, by: offset) }
                            ))
                        }
                    }
                }
                .padding(.leading, style.size + 8)
            }
        }
    }

    private var noteWidth: (min: Double, max: Double) {
        let rowWidth = contentWidth - 18 - Double(depth) * (style.size + 8)
        return StickerLayout.noteWidth(rowWidth: rowWidth, fontSize: style.size, checkboxes: style.checkboxes)
    }

    private func toggleCollapsed() {
        // Folding away the line with the cursor moves the cursor up to this task.
        if !item.collapsed, let focused = focus.wrappedValue, focused != item.id, item.contains(focused) {
            moveFocus(focus, to: item.id)
        }
        withAnimation(.easeInOut(duration: 0.15)) { item.collapsed.toggle() }
    }

    private func addChild() {
        let new = TaskItem()
        item.collapsed = false
        item.children.append(new)
        moveFocus(focus, to: new.id)
    }

}

// MARK: - Sections

struct SectionView: View {
    @Environment(\.hideDone) var hideDone
    @Environment(\.noteStyle) var style
    @Binding var section: TaskSection
    var focus: FocusState<UUID?>.Binding
    let onDelete: () -> Void
    let onMove: (Int) -> Void

    @State private var hovering = false

    var body: some View {
        let ink = style.ink
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { section.collapsed.toggle() }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: style.size - 3, weight: .bold))
                        .rotationEffect(.degrees(section.collapsed ? 0 : 90))
                        .frame(width: 12, height: 12)
                }
                .buttonStyle(.plain)
                .foregroundStyle(ink.opacity(0.5))

                TextField("Heading", text: Binding(
                    get: { section.title }, set: { section.title = oneLine($0) }), axis: .vertical)
                    .textFieldStyle(.plain)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(style.font(1, weight: .semibold))
                    .tracking(style.tracking)
                    .lines(for: section.title, font: style.font(1, weight: .semibold), tracking: style.tracking,
                           underline: ink.opacity(0.8),
                           strikethrough: style.strikethrough ? ink.opacity(0.45) : nil)
                    .foregroundStyle(style.textColor())
                    .outlined(style.outline, ink)
                    .focused(focus, equals: section.id)

                Group {
                    Button { addTask(atTop: false) } label: { Image(systemName: "plus") }
                        .buttonStyle(.plain)
                        .help("Add task")
                    Menu {
                        Button("Add Task") { addTask(atTop: false) }
                        Button("Clear Completed") { removeDone() }
                        Divider()
                        Button("Move Up") { onMove(-1) }
                        Button("Move Down") { onMove(1) }
                        Divider()
                        Button("Delete Heading", role: .destructive) { deleteSection() }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                }
                .font(.system(size: style.size - 1))
                .foregroundStyle(ink.opacity(0.5))
                .opacity(hovering ? 1 : 0)
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }

            if !section.collapsed {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach($section.items) { $item in
                        if !(hideDone && item.done) {
                            TaskRow(
                                item: $item,
                                focus: focus,
                                onDelete: { [id = item.id] in section.items.remove(id: id) },
                                onMove: { [id = item.id] offset in section.items.move(id: id, by: offset) }
                            )
                        }
                    }
                }
                .padding(.leading, 18)
            }
        }
    }

    private func addTask(atTop: Bool) {
        let new = TaskItem()
        if atTop { section.items.insert(new, at: 0) } else { section.items.append(new) }
        section.collapsed = false
        moveFocus(focus, to: new.id)
    }


    private func removeDone() {
        func prune(_ items: [TaskItem]) -> [TaskItem] {
            items.filter { !$0.done }.map { var i = $0; i.children = prune(i.children); return i }
        }
        section.items = prune(section.items)
    }

    private func deleteSection() {
        let name = section.title.isEmpty ? "This heading" : "“\(section.title)”"
        if section.items.isEmpty || confirm("Delete \(name)?", "All of its tasks will be deleted too.") {
            onDelete()
        }
    }

}

// MARK: - Board

struct BoardView: View {
    @ObservedObject private var focusCenter = FocusCenter.shared
    private var store: Store { Store.shared }
    @Environment(\.editContext) var context
    @Binding var board: Board
    @FocusState private var focusedLine: UUID?
    /// Text area width, measured beside the list (not around it) and rounded, so growing
    /// or shrinking the sticker's height never re-lays out every row.
    @State private var width: Double = 10_000

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: board.fontSize * 0.9) {
                ForEach($board.sections) { $section in
                    SectionView(
                        section: $section,
                        focus: $focusedLine,
                        onDelete: { [id = section.id] in board.sections.remove(id: id) },
                        onMove: { [id = section.id] offset in board.sections.move(id: id, by: offset) }
                    )
                }
                Button(action: addSection) {
                    Label("Add Heading", systemImage: "plus")
                        .font(board.style.font(-1))
                }
                .buttonStyle(.plain)
                .foregroundStyle(board.style.ink.opacity(0.4))
                .padding(.top, 2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Keep the line with the cursor in view, e.g. when Return adds lines past the bottom.
        .onChange(of: focusedLine) { _, line in
            if let line { proxy.scrollTo(line) }
        }
        }
        .background(GeometryReader { geometry in
            Color.clear
                .onAppear { width = (geometry.size.width / 4).rounded() * 4 }
                .onChange(of: (geometry.size.width / 4).rounded() * 4) { _, w in width = w }
        })
        .environment(\.contentWidth, width - 28)
        // A collapsed sticker keeps its lines (hidden); don't leave the cursor in one.
        .onChange(of: board.collapsedSticker) { _, collapsed in
            if collapsed { focusedLine = nil }
        }
        .environment(\.hideDone, board.hideDone)
        .environment(\.noteStyle, board.style)
        .onChange(of: focusedLine) { old, new in
            // Tell the key handler which line has the cursor.
            if let new {
                store.focusedLine = new
            } else if store.focusedLine == old {
                store.focusedLine = nil
            }
            // Smart Sort runs when the cursor leaves a line, never while typing in it.
            if old != nil, board.smartSort { board.applySmartSort() }
        }
        .onChange(of: focusCenter.request) { _, request in claim(request) }
        .onAppear { claim(focusCenter.request) }
    }

    /// Focus asked for from outside the views (menu commands, Delete / arrow / Tab keys).
    private func claim(_ request: FocusRequest?) {
        guard let request, request.context == context, board.lineTitle(request.id) != nil else { return }
        store.focusRequest = nil
        moveFocus($focusedLine, to: request.id)
        // Key-driven moves (with a caret) place the caret themselves once the field is active.
        if request.caret == nil { placeCaretAtEnd() }
    }

    private func addSection() {
        let new = TaskSection()
        board.sections.append(new)
        moveFocus($focusedLine, to: new.id)
    }
}

// MARK: - Sticker window content

struct StickyView: View {
    @EnvironmentObject var store: Store
    let boardID: UUID
    @State private var hovering = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        let board = store.binding(boardID)
        let style = board.wrappedValue.style
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Untitled", text: board.name)
                    .textFieldStyle(.plain)
                    .font(style.font(2, weight: .bold))
                    .foregroundStyle(style.ink.opacity(0.8))
                    .focused($nameFocused)
                let collapsed = board.wrappedValue.collapsedSticker
                Button { board.wrappedValue.collapsedSticker.toggle() } label: {
                    Image(systemName: collapsed ? "chevron.down" : "chevron.up")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(collapsed ? "Expand sticker (⌘M)" : "Collapse to title (⌘M)")
                .foregroundStyle(style.ink.opacity(0.5))
                .opacity(hovering ? 1 : 0.3)
                Button { board.wrappedValue.stickyVisible = false } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Hide sticker (⌘W)")
                .foregroundStyle(style.ink.opacity(0.5))
                .opacity(hovering ? 1 : 0.3)
            }
            .padding(.leading, 14)
            .padding(.trailing, 12)
            // Collapsed: the title and buttons sit in the middle of the bar.
            .padding(.top, board.wrappedValue.collapsedSticker ? 0 : 10)
            .padding(.bottom, board.wrappedValue.collapsedSticker ? 0 : 2)
            .frame(maxHeight: board.wrappedValue.collapsedSticker ? .infinity : nil)

            // Kept alive (just hidden) while collapsed, so opening a full sticker doesn't have
            // to build every line in the middle of the animation.
            let collapsed = board.wrappedValue.collapsedSticker
            BoardHost(board: board.wrappedValue, binding: board).equatable()
                .frame(maxHeight: collapsed ? 0 : .infinity)
                .clipped()
                .opacity(collapsed ? 0 : 1)
                .allowsHitTesting(!collapsed)
                .accessibilityHidden(collapsed)
        }
        .background(board.wrappedValue.background.opacity(board.wrappedValue.opacity))
        // Round every corner, so a collapsed sticker is a rounded bar, not flat at the bottom.
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .ignoresSafeArea()
        .onHover { hovering = $0 }
        .onAppear(perform: claimFocus)
        .environment(\.editContext, "sticky")
        .environment(\.colorScheme, .light)
    }

    private func claimFocus() {
        guard store.focusRequest?.id == boardID else { return }
        store.focusRequest = nil
        DispatchQueue.main.async { nameFocused = true }
    }
}

/// Redraws a sticker's lines only when that sticker's own board changed, so typing in one
/// sticker doesn't re-render all the others.
struct BoardHost: View, Equatable {
    let board: Board
    let binding: Binding<Board>

    static func == (lhs: BoardHost, rhs: BoardHost) -> Bool { lhs.board == rhs.board }

    var body: some View { BoardView(board: binding) }
}

// MARK: - Text export / import

/// Markdown-style checklist text:
///
///     # Board name
///     ## Heading
///     - [ ] Task — note
///       - [x] Subtask
enum TextFormat {
    static let noteSeparator = " — "

    /// An em dash typed inside a title or note is written as "\—" so it can't be mistaken
    /// for the title/note separator when the text is read back.
    static func escape(_ text: String) -> String { text.replacingOccurrences(of: "—", with: "\\—") }
    static func unescape(_ text: String) -> String { text.replacingOccurrences(of: "\\—", with: "—") }

    /// A safe file name for exporting: "/" and ":" can't be used in macOS file names.
    static func fileName(for name: String) -> String {
        let cleaned = name.components(separatedBy: CharacterSet(charactersIn: "/:")).joined(separator: "-")
            .trimmingCharacters(in: .whitespaces)
        return (cleaned.isEmpty ? "Sticker" : cleaned) + ".md"
    }

    static func export(_ board: Board) -> String {
        var lines = ["# \(board.name)"]
        func add(_ items: [TaskItem], depth: Int) {
            for item in items {
                var line = String(repeating: "  ", count: depth) + "- [\(item.done ? "x" : " ")] \(escape(item.title))"
                if !item.note.isEmpty { line += noteSeparator + escape(item.note) }
                lines.append(line)
                add(item.children, depth: depth + 1)
            }
        }
        for section in board.sections {
            lines.append("")
            lines.append("## \(section.title)")
            add(section.items, depth: 0)
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Reads the export format back, and is lenient with plain lists:
    /// any bullet or plain line becomes a task, indentation makes subtasks,
    /// and an unindented plain line ending in ":" becomes a heading.
    static func parse(_ text: String, fallbackName: String) -> Board {
        var board = Board()
        board.name = fallbackName
        var namedFromText = false
        var sections: [TaskSection] = []

        func append(_ item: TaskItem, depth: Int, to items: inout [TaskItem]) {
            if depth == 0 || items.isEmpty {
                items.append(item)
            } else {
                append(item, depth: depth - 1, to: &items[items.count - 1].children)
            }
        }

        for raw in text.components(separatedBy: .newlines) {
            let line = raw.replacingOccurrences(of: "\t", with: "  ")
            let content = line.trimmingCharacters(in: .whitespaces)
            if content.isEmpty { continue }
            let indent = line.prefix { $0 == " " }.count

            if indent == 0, content.hasPrefix("# ") {
                if !namedFromText {
                    board.name = String(content.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    namedFromText = true
                }
                continue
            }
            if indent == 0, content.hasPrefix("##") {
                let title = content.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)
                sections.append(TaskSection(title: title))
                continue
            }

            var rest = Substring(content)
            var bulleted = false
            for bullet in ["- ", "* ", "+ ", "• "] where rest.hasPrefix(bullet) {
                rest = rest.dropFirst(bullet.count)
                bulleted = true
                break
            }
            var done = false
            for (mark, isDone) in [("[ ] ", false), ("[x] ", true), ("[X] ", true),
                                   ("☐ ", false), ("☑ ", true), ("✓ ", true), ("✅ ", true)]
            where rest.hasPrefix(mark) {
                rest = rest.dropFirst(mark.count)
                done = isDone
                bulleted = true
                break
            }

            if !bulleted, indent == 0, rest.hasSuffix(":") {
                sections.append(TaskSection(title: String(rest.dropLast())))
                continue
            }

            var title = String(rest)
            var note = ""
            // Escaped dashes ("\—") never match the separator, so the first match is the real one.
            if let range = title.range(of: noteSeparator) {
                note = String(title[range.upperBound...])
                title = String(title[..<range.lowerBound])
            }
            title = unescape(title)
            note = unescape(note)
            if sections.isEmpty { sections.append(TaskSection(title: "Notes")) }
            append(TaskItem(title: title, note: note, done: done), depth: indent / 2,
                   to: &sections[sections.count - 1].items)
        }

        board.sections = sections.isEmpty ? [TaskSection(title: "Heading")] : sections
        return board
    }
}

// MARK: - App

final class StickyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Lets the first click on a sticker that isn't active press its buttons and checkboxes,
/// instead of only activating the window.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    static weak var shared: AppDelegate?

    let store = Store.shared
    var stickies: [UUID: NSWindow] = [:]
    var stickyLevels: [UUID: StickyLevel] = [:]
    var statusItem: NSStatusItem!
    var windowMenu: NSMenu!
    var cancellable: AnyCancellable?
    /// A sticker that should take keyboard focus as soon as its window exists.
    private var pendingKeyBoardID: UUID?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        buildMainMenu()
        setupStatusItem()
        installEditorKeys()
        for i in store.boards.indices where store.boards[i].smartSort {
            store.boards[i].applySmartSort()
        }
        if store.boards.isEmpty {
            store.addBoard()
        } else if !store.boards.contains(where: { $0.stickyVisible }) {
            store.boards[0].stickyVisible = true
        }
        cancellable = store.$boards
            .receive(on: RunLoop.main)
            .sink { [weak self] boards in self?.syncStickies(boards) }
    }

    /// When the last open sticker is hidden, macOS sends a "reopen" as the now window-less
    /// app is activated by that same click. Only a later reopen (a Dock click) shows all stickers.
    private var lastHideDate = Date.distantPast

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard Date().timeIntervalSince(lastHideDate) > 1.5 else { return false }
        if let id = Reopen.stickerToShow(visible: store.boards.map(\.stickyVisible),
                                         ids: store.boards.map(\.id), lastActive: lastActiveBoardID),
           let i = store.boards.firstIndex(where: { $0.id == id }) {
            store.boards[i].stickyVisible = true
            pendingKeyBoardID = id
        } else {
            bringAllToFront()
        }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) { store.saveNow() }

    // MARK: Stickers

    func syncStickies(_ boards: [Board]) {
        let visible = Set(boards.filter { $0.stickyVisible }.map(\.id))
        for (id, window) in stickies where !visible.contains(id) {
            lastHideDate = Date()
            stickies[id] = nil
            stickyLevels[id] = nil
            stickyCollapsed[id] = nil
            window.close()
        }
        for (index, board) in boards.enumerated() where board.stickyVisible {
            let window = stickies[board.id] ?? makeSticky(for: board, index: index)
            let title = board.name.isEmpty ? "Untitled" : board.name
            if window.title != title { window.title = title }
            if stickyLevels[board.id] != board.level {
                apply(board.level, to: window)
                stickyLevels[board.id] = board.level
                window.orderFront(nil)
            }
            if stickyCollapsed[board.id] != board.collapsedSticker {
                let known = stickyCollapsed[board.id] != nil
                stickyCollapsed[board.id] = board.collapsedSticker
                setCollapsed(board, window: window, animate: known)
            }
            if pendingKeyBoardID == board.id {
                pendingKeyBoardID = nil
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    private var stickyCollapsed: [UUID: Bool] = [:]
    private let collapsedHeight = CGFloat(StickerLayout.collapsedHeight)

    /// Window ▸ Collapse shrinks a sticker to its title, keeping its top edge in place.
    private func setCollapsed(_ board: Board, window: NSWindow, animate: Bool) {
        var frame = window.frame
        let top = frame.maxY
        if board.collapsedSticker {
            if let height = StickerLayout.heightToRemember(current: Double(frame.height)),
               let i = store.boards.firstIndex(where: { $0.id == board.id }) {
                store.boards[i].expandedHeight = height
            }
            window.minSize = NSSize(width: StickerLayout.minimumWidth, height: StickerLayout.collapsedHeight)
            frame.size.height = collapsedHeight
        } else {
            window.minSize = NSSize(width: StickerLayout.minimumWidth, height: StickerLayout.collapsedHeight)
            guard let height = StickerLayout.expandedHeight(current: Double(frame.height),
                                                            remembered: board.expandedHeight)
            else { return }
            frame.size.height = CGFloat(height)
        }
        frame.origin.y = top - frame.height
        if animate {
            // Animator-driven: smooth, and doesn't block the app while it runs.
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().setFrame(frame, display: true)
            }, completionHandler: { window.invalidateShadow() })
        } else {
            window.setFrame(frame, display: true)
            window.invalidateShadow()
        }
    }

    private func makeSticky(for board: Board, index: Int) -> NSWindow {
        let window = StickyWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        // The empty title bar strip would otherwise sit on top of the sticker's header and
        // catch clicks meant for the ✕ and the name; dragging still works via the background.
        window.standardWindowButton(.closeButton)?.superview?.superview?.isHidden = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.isExcludedFromWindowsMenu = true
        window.minSize = NSSize(width: StickerLayout.minimumWidth, height: StickerLayout.collapsedHeight)
        window.delegate = self

        let host = FirstClickHostingView(rootView: StickyView(boardID: board.id).environmentObject(store))
        host.sizingOptions = []
        window.contentView = host

        let name = "Sticky-\(board.id.uuidString)"
        if !window.setFrameUsingName(name), let screen = NSScreen.main?.visibleFrame {
            let column = CGFloat(index % 4), row = CGFloat(index / 4)
            window.setFrameOrigin(NSPoint(x: screen.minX + 24 + column * 380 + row * 30,
                                          y: screen.maxY - 520 - 24 - row * 30))
        }
        window.setFrameAutosaveName(name)
        stickies[board.id] = window
        return window
    }

    private func apply(_ level: StickyLevel, to window: NSWindow) {
        switch level {
        case .desktop:
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        case .normal:
            window.level = .normal
            window.collectionBehavior = [.managed, .participatesInCycle]
        case .floating:
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = stickies.first(where: { $0.value === window })?.key else { return }
        lastHideDate = Date()
        stickies[id] = nil
        stickyLevels[id] = nil
        stickyCollapsed[id] = nil
        DispatchQueue.main.async {
            if let i = self.store.boards.firstIndex(where: { $0.id == id }) {
                self.store.boards[i].stickyVisible = false
            }
        }
    }

    @objc private func showAllStickers() {
        for i in store.boards.indices where !store.boards[i].stickyVisible {
            store.boards[i].stickyVisible = true
        }
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            self.stickies.values.forEach { $0.orderFront(nil) }
        }
    }

    // MARK: Text-editor keys

    private var keyMonitor: Any?

    /// AppKit text fields swallow Backspace, arrows and Tab before SwiftUI sees them,
    /// so these are handled here, ahead of the field, for the line that has the cursor.
    private func installEditorKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated { self?.handleEditorKey(event) ?? event }
        }
    }

    private enum Key: UInt16 {
        case returnKey = 36, tab = 48, backspace = 51, enter = 76, down = 125, up = 126
    }

    // MARK: Holding keys while the cursor moves

    /// After Return / Delete / arrows / Tab the next line's field needs one screen update to
    /// take the cursor. Keys typed in that moment would land in the old line, so they are
    /// held and replayed, in order, once the new field has the cursor.
    private var cursorMoving = false
    private var heldKeys: [NSEvent] = []
    private var moveGeneration = 0

    private var currentField: AnyObject? {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.delegate as AnyObject?
    }

    /// Caret position to set in the line the cursor is moving to (Int.max = end).
    private var pendingCaret: Int?
    /// ↑/↓ column memory: the column and the line the last vertical move ended in.
    private var stickyColumn: Int?
    private var stickyLine: UUID?

    private func beginCursorMove(caret: Int? = nil) {
        pendingCaret = caret
        cursorMoving = true
        moveGeneration += 1
        let generation = moveGeneration
        let startField = currentField
        func check(_ tries: Int) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.005) { [weak self] in
                MainActor.assumeIsolated {
                    guard let self, self.moveGeneration == generation, self.cursorMoving else { return }
                    let field = self.currentField
                    if (field != nil && field !== startField) || tries >= 60 {
                        self.placePendingCaret()
                        self.releaseHeldKeys()
                    } else {
                        check(tries + 1)
                    }
                }
            }
        }
        check(0)
    }

    private func placePendingCaret() {
        defer { pendingCaret = nil }
        guard let caret = pendingCaret, let editor = NSApp.keyWindow?.firstResponder as? NSTextView else { return }
        let location = CaretColumn.place(caret, length: (editor.string as NSString).length)
        editor.setSelectedRange(NSRange(location: location, length: 0))
    }

    private func releaseHeldKeys() {
        cursorMoving = false
        let keys = heldKeys
        heldKeys.removeAll()
        for key in keys { NSApp.postEvent(key, atStart: false) }
    }

    private func handleEditorKey(_ event: NSEvent) -> NSEvent? {
        if cursorMoving, NSApp.keyWindow.map({ w in stickies.values.contains { $0 === w } }) == true {
            // Auto-repeat (a key held down) is dropped, not queued: queued repeats would keep
            // replaying after the key is released and run the cursor down the sticker.
            if !event.isARepeat { heldKeys.append(event) }
            return nil
        }
        guard let key = Key(rawValue: event.keyCode) else { return event }
        if KeyRepeat.isStale(isRepeat: event.isARepeat, age: ProcessInfo.processInfo.systemUptime - event.timestamp),
           store.focusedLine != nil {
            return nil
        }
        guard let line = store.focusedLine,
              let editor = NSApp.keyWindow?.firstResponder as? NSTextView,
              let b = store.boards.firstIndex(where: { $0.lineOrder.contains(line) }),
              editor.string == store.boards[b].lineTitle(line)   // cursor is in this line's title
        else { return event }

        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let order = store.boards[b].lineOrder
        guard let position = order.firstIndex(of: line) else { return event }
        let previous = position > 0 ? order[position - 1] : nil
        let next = position + 1 < order.count ? order[position + 1] : nil

        switch key {
        case .returnKey, .enter:
            // Return always starts a new line (never a line break inside a wrapped title).
            // While a character is being composed (accent keys), Return only finishes it.
            guard modifiers.isEmpty, !editor.hasMarkedText(),
                  let new = store.boards[b].insertLine(after: line) else { return event }
            beginCursorMove()
            store.requestFocus(new, context: "sticky")
            return nil
        case .backspace:
            guard modifiers.isEmpty, editor.string.isEmpty, store.boards[b].canRemoveLine(line) else { return event }
            store.focusedLine = nil
            store.boards[b].removeLine(line)
            if let previous {
                beginCursorMove(caret: .max)
                store.requestFocus(previous, context: "sticky", caret: .max)
            }
            return nil
        case .up, .down:
            guard modifiers.isEmpty, let target = key == .up ? previous : next else { return event }
            let column = CaretColumn.target(caret: editor.selectedRange().location,
                                            length: (editor.string as NSString).length,
                                            sticky: stickyLine == line ? stickyColumn : nil)
            stickyColumn = column
            stickyLine = target
            beginCursorMove(caret: column)
            store.requestFocus(target, context: "sticky", caret: column)
            return nil
        case .tab:
            guard store.boards[b].task(line) != nil else { return event }
            let moved: Bool
            if modifiers == .shift {
                moved = store.boards[b].outdentTask(line)
            } else if modifiers.isEmpty {
                moved = store.boards[b].indentTask(line)
            } else {
                return event
            }
            if moved {
                let caret = editor.selectedRange().location
                beginCursorMove(caret: caret)
                store.requestFocus(line, context: "sticky", caret: caret)
            }
            return nil
        }
    }

    // MARK: Active board

    /// Board the menu bar acts on: the focused sticker, else the one focused last.
    private var lastActiveBoardID: UUID?

    private var activeBoardID: UUID? {
        if let key = NSApp.keyWindow, let id = stickies.first(where: { $0.value === key })?.key { return id }
        if let id = lastActiveBoardID, store.boards.contains(where: { $0.id == id && $0.stickyVisible }) { return id }
        return store.boards.first { $0.stickyVisible }?.id
    }

    /// Every mouse resize is clamped here too, so a sticker can't be dragged smaller than
    /// its collapsed bar even if the window's own minimum size was reset.
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        guard let id = stickies.first(where: { $0.value === sender })?.key,
              let board = store.boards.first(where: { $0.id == id }) else { return frameSize }
        _ = board
        let size = StickerLayout.clampedSize(width: Double(frameSize.width), height: Double(frameSize.height))
        return NSSize(width: size.width, height: size.height)
    }

    private var resizeStartHeight: [UUID: Double] = [:]

    func windowWillStartLiveResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = stickies.first(where: { $0.value === window })?.key else { return }
        resizeStartHeight[id] = Double(window.frame.height)
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = stickies.first(where: { $0.value === window })?.key,
              let i = store.boards.firstIndex(where: { $0.id == id }) else { return }
        let startHeight = resizeStartHeight.removeValue(forKey: id)

        // Dragged an open sticker down to the bar: it becomes the collapsed bar, and ⌄
        // opens it back to the height it had before the drag.
        if !store.boards[i].collapsedSticker, StickerLayout.snapsToBar(height: Double(window.frame.height)) {
            if let start = startHeight, let height = StickerLayout.heightToRemember(current: start) {
                store.boards[i].expandedHeight = height
            }
            stickyCollapsed[id] = true
            var frame = window.frame
            frame.origin.y = frame.maxY - collapsedHeight
            frame.size.height = collapsedHeight
            window.setFrame(frame, display: true)
            window.invalidateShadow()
            store.boards[i].collapsedSticker = true
            return
        }

        guard store.boards[i].collapsedSticker,
              StickerLayout.expandsOnResize(height: window.frame.height, collapsedHeight: collapsedHeight)
        else { return }
        // The window already has the size the user dragged it to; just show the contents again.
        stickyCollapsed[id] = false
        window.minSize = NSSize(width: StickerLayout.minimumWidth, height: StickerLayout.collapsedHeight)
        if window.frame.height < StickerLayout.minimumOpenHeight {
            var frame = window.frame
            frame.origin.y = frame.maxY - StickerLayout.minimumOpenHeight
            frame.size.height = StickerLayout.minimumOpenHeight
            window.setFrame(frame, display: true)
        }
        store.boards[i].collapsedSticker = false
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let id = stickies.first(where: { $0.value === window })?.key else { return }
        lastActiveBoardID = id
    }

    private func updateActiveBoard(_ change: (inout Board) -> Void) {
        guard let id = activeBoardID, let i = store.boards.firstIndex(where: { $0.id == id }) else { return }
        change(&store.boards[i])
    }

    private var activeBoard: Board? {
        guard let id = activeBoardID else { return nil }
        return store.boards.first { $0.id == id }
    }

    // MARK: Dynamic menus (status bar, Window)

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "StickyTasks")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === statusItem.menu {
            menu.removeAllItems()
            menu.addItem(item("New Sticker", #selector(newBoard)))
            menu.addItem(item("Show All Stickers", #selector(showAllStickers)))
            menu.addItem(.separator())
            addStickerList(to: menu)
            menu.addItem(.separator())
            menu.addItem(item("Import Text…", #selector(importText)))
            menu.addItem(item("Launch at Login", #selector(toggleLaunchAtLogin)))
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit StickyTasks", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        } else if menu === windowMenu {
            fillWindowMenu(menu)
        }
    }

    private func addStickerList(to menu: NSMenu) {
        let header = NSMenuItem(title: "Stickers", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for board in store.boards {
            let entry = item(board.name.isEmpty ? "Untitled" : board.name, #selector(toggleSticky(_:)))
            entry.representedObject = board.id
            entry.state = board.stickyVisible ? .on : .off
            entry.image = swatch(board.background)
            menu.addItem(entry)
        }
    }

    private func fillWindowMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(item(activeBoard?.collapsedSticker == true ? "Expand" : "Collapse", #selector(toggleCollapse), "m"))
        menu.addItem(item("Minimize", #selector(minimizeSticker)))
        menu.addItem(item("Zoom", #selector(zoomSticker), "m", [.command, .shift]))
        menu.addItem(item("Fill", #selector(fillSticker)))
        menu.addItem(item("Center", #selector(centerSticker)))
        menu.addItem(submenu("Move & Resize", Placement.allCases.map { place in
            let entry = item(place.title, #selector(placeSticker(_:)))
            entry.representedObject = place.rawValue
            return entry
        }))
        menu.addItem(.separator())
        menu.addItem(item("Float on Top", #selector(toggleFloat), "f", [.command, .option]))
        menu.addItem(item("Translucent", #selector(toggleTranslucent), "t", [.command, .option]))
        menu.addItem(submenu("Sticker Position", StickyLevel.allCases.map { level in
            let entry = item(level.label, #selector(setLevel(_:)))
            entry.representedObject = level.rawValue
            return entry
        }))
        menu.addItem(item("Use as Default", #selector(useAsDefault)))
        menu.addItem(.separator())
        menu.addItem(submenu("Arrange By", ArrangeOrder.allCases.map { order in
            let entry = item(order.title, #selector(arrangeStickers(_:)))
            entry.representedObject = order.rawValue
            return entry
        }))
        menu.addItem(item("Bring All to Front", #selector(bringAllToFront)))
        menu.addItem(item("Show All Stickers", #selector(showAllStickers), "0"))
        menu.addItem(.separator())
        addStickerList(to: menu)
    }

    @objc private func toggleSticky(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let i = store.boards.firstIndex(where: { $0.id == id }) else { return }
        store.boards[i].stickyVisible.toggle()
        if store.boards[i].stickyVisible { pendingKeyBoardID = id }
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    // MARK: Main menu bar

    private func item(_ title: String, _ action: Selector?, _ key: String = "",
                      _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        return item
    }

    private func swatch(_ color: Color) -> NSImage {
        let fill = NSColor(color)
        return NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let path = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            fill.setFill()
            path.fill()
            NSColor.black.withAlphaComponent(0.25).setStroke()
            path.lineWidth = 1
            path.stroke()
            return true
        }
    }

    /// Wide color chip like the Stickies Color menu.
    private func colorBar(_ color: Color) -> NSImage {
        let fill = NSColor(color)
        return NSImage(size: NSSize(width: 22, height: 12), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 2, yRadius: 2)
            fill.setFill()
            path.fill()
            NSColor.black.withAlphaComponent(0.2).setStroke()
            path.stroke()
            return true
        }
    }

    private func kernItem(_ title: String, _ value: Double, tag: Int = 0) -> NSMenuItem {
        let entry = item(title, #selector(setKern(_:)))
        entry.representedObject = value
        entry.tag = tag
        return entry
    }

    private func nsFont(_ style: FontStyle, size: CGFloat = 13) -> NSFont {
        let system = NSFont.systemFont(ofSize: size)
        func design(_ d: NSFontDescriptor.SystemDesign) -> NSFont {
            system.fontDescriptor.withDesign(d).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        }
        switch style {
        case .system: return system
        case .rounded: return design(.rounded)
        case .serif: return design(.serif)
        case .mono: return design(.monospaced)
        case .marker: return NSFont(name: "Marker Felt", size: size) ?? system
        case .noteworthy: return NSFont(name: "Noteworthy", size: size) ?? system
        case .chalkboard: return NSFont(name: "Chalkboard SE", size: size) ?? system
        }
    }

    private static let inkPresets: [(String, String?)] = [
        ("Black", nil), ("Dark Gray", "#48484A"), ("Navy", "#1F3A93"),
        ("Maroon", "#7A1F1F"), ("Forest", "#1E5E3A"), ("White", "#FFFFFF"),
    ]

    private static let opacities: [Double] = [1.0, 0.95, 0.85, 0.75, 0.6]

    /// Text sizes; 13 pt is 100%.
    private static let fontSizes: [Double] = [8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40, 48, 64]
    private static let baseFontSize = 13.0

    /// Color menu order and ⌘1…⌘7, following Stickies.
    private static let colorOrder: [NoteColor] = [.yellow, .blue, .green, .pink, .purple, .gray, .orange]

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        parent.submenu = menu
        return parent
    }

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        // StickyTasks
        let appMenu = NSMenu(title: "StickyTasks")
        appMenu.addItem(withTitle: "About StickyTasks",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(item("Launch at Login", #selector(toggleLaunchAtLogin)))
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide StickyTasks", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = NSMenuItem(title: "Hide Others",
                                    action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit StickyTasks", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // File
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(item("New Sticker", #selector(newBoard), "n"))
        fileMenu.addItem(item("New Heading", #selector(newHeading), "n", [.command, .shift]))
        fileMenu.addItem(.separator())
        fileMenu.addItem(item("Import Text…", #selector(importText), "o"))
        fileMenu.addItem(item("Export Text…", #selector(exportText), "e"))
        fileMenu.addItem(.separator())
        fileMenu.addItem(item("Copy as Text", #selector(copyAsText), "c", [.command, .option, .shift]))
        fileMenu.addItem(item("New Sticker from Clipboard", #selector(pasteAsSticker), "v", [.command, .option, .shift]))
        fileMenu.addItem(.separator())
        fileMenu.addItem(NSMenuItem(title: "Hide Sticker", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        fileMenu.addItem(item("Delete Sticker…", #selector(deleteActiveBoard), "\u{8}", [.command, .shift]))

        // Edit
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenu.addItem(.separator())
        editMenu.addItem(item("Show Checkboxes", #selector(toggleCheckboxes), "k", [.command, .shift]))
        editMenu.addItem(item("Hide Completed", #selector(toggleHideDone), "h", [.command, .shift]))
        editMenu.addItem(item("Clear Completed", #selector(clearCompleted)))
        editMenu.addItem(.separator())
        editMenu.addItem(item("Smart Sort", #selector(toggleSmartSort)))

        // Font
        let fontMenu = NSMenu(title: "Font")
        fontMenu.addItem(item("Show Fonts", #selector(showFonts), "t"))
        fontMenu.addItem(.separator())
        for style in FontStyle.allCases {
            let entry = item(style.label, #selector(setFontStyle(_:)))
            entry.representedObject = style.rawValue
            entry.attributedTitle = NSAttributedString(string: style.label, attributes: [.font: nsFont(style)])
            fontMenu.addItem(entry)
        }
        fontMenu.addItem(.separator())
        let bold = item("Bold", #selector(toggleBold), "b")
        bold.attributedTitle = NSAttributedString(string: "Bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 13)])
        fontMenu.addItem(bold)
        let italic = item("Italic", #selector(toggleItalic), "i")
        italic.attributedTitle = NSAttributedString(string: "Italic", attributes: [
            .font: NSFontManager.shared.convert(NSFont.systemFont(ofSize: 13), toHaveTrait: .italicFontMask),
            .obliqueness: 0.2,
        ])
        fontMenu.addItem(italic)
        let underline = item("Underline", #selector(toggleUnderline), "u")
        underline.attributedTitle = NSAttributedString(string: "Underline",
            attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue])
        fontMenu.addItem(underline)
        let strike = item("Strikethrough", #selector(toggleStrikethrough))
        strike.attributedTitle = NSAttributedString(string: "Strikethrough",
            attributes: [.strikethroughStyle: NSUnderlineStyle.single.rawValue])
        fontMenu.addItem(strike)
        let outline = item("Outline", #selector(toggleOutline))
        outline.attributedTitle = NSAttributedString(string: "Outline",
            attributes: [.strokeWidth: 3.0, .font: NSFont.systemFont(ofSize: 13)])
        fontMenu.addItem(outline)
        fontMenu.addItem(.separator())
        fontMenu.addItem(item("Bigger", #selector(fontBigger), "+"))
        fontMenu.addItem(item("Smaller", #selector(fontSmaller), "-"))
        fontMenu.addItem(submenu("Size", Self.fontSizes.map { size in
            let percent = Int((size / Self.baseFontSize * 100).rounded())
            let entry = item("\(Int(size)) pt  —  \(percent)%", #selector(setFontSize(_:)))
            entry.representedObject = size
            return entry
        }))
        fontMenu.addItem(.separator())
        fontMenu.addItem(submenu("Kern", [
            kernItem("Use Default", 0), kernItem("Use None", 0, tag: 1),
            kernItem("Tighten", -0.5), kernItem("Loosen", 0.5),
        ]))
        fontMenu.addItem(.separator())
        var inkItems: [NSMenuItem] = Self.inkPresets.map { name, hex in
            let entry = item(name, #selector(setTextColor(_:)))
            entry.representedObject = hex ?? ""
            entry.image = swatch(hex.flatMap(Color.init(hex:)) ?? .black)
            return entry
        }
        inkItems.append(.separator())
        inkItems.append(item("Custom…", #selector(customTextColor)))
        fontMenu.addItem(submenu("Text Color", inkItems))
        fontMenu.addItem(item("Show Colors", #selector(customTextColor), "c", [.command, .shift]))
        fontMenu.addItem(.separator())
        fontMenu.addItem(item("Copy Style", #selector(copyStyle), "c", [.command, .option]))
        fontMenu.addItem(item("Paste Style", #selector(pasteStyle), "v", [.command, .option]))

        // Color
        let colorMenu = NSMenu(title: "Color")
        for (index, color) in Self.colorOrder.enumerated() {
            let entry = item(color.label, #selector(setNoteColor(_:)), "\(index + 1)")
            entry.representedObject = color.rawValue
            entry.image = colorBar(color.color)
            colorMenu.addItem(entry)
        }
        colorMenu.addItem(.separator())
        colorMenu.addItem(item("Custom Color…", #selector(customNoteColor)))
        colorMenu.addItem(.separator())
        colorMenu.addItem(submenu("Opacity", Self.opacities.map { value in
            let entry = item("\(Int(value * 100))%", #selector(setOpacity(_:)))
            entry.representedObject = value
            return entry
        }))

        // Window (rebuilt on open so the sticker list stays current)
        windowMenu = NSMenu(title: "Window")
        windowMenu.delegate = self
        fillWindowMenu(windowMenu)

        // Help
        let helpMenu = NSMenu(title: "Help")
        helpMenu.addItem(item("StickyTasks Help", #selector(showHelp), "?"))

        for menu in [appMenu, fileMenu, editMenu, fontMenu, colorMenu, windowMenu!, helpMenu] {
            let top = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            top.submenu = menu
            mainMenu.addItem(top)
        }
        NSApp.mainMenu = mainMenu
        NSApp.helpMenu = helpMenu
    }

    // MARK: Menu actions

    @objc private func newBoard() {
        let id = store.addBoard()
        pendingKeyBoardID = id
        store.requestFocus(id, context: "sticky")
    }

    @objc private func newHeading() {
        let heading = TaskSection()
        updateActiveBoard { $0.sections.append(heading) }
        store.requestFocus(heading.id, context: "sticky")
    }

    @objc private func deleteActiveBoard() {
        guard let board = activeBoard else { return }
        let name = board.name.isEmpty ? "this sticker" : "“\(board.name)”"
        guard confirm("Delete \(name)?", "All headings and tasks on it will be deleted. Export it first if you want a copy.")
        else { return }
        store.deleteBoard(board.id)
    }

    @objc private func toggleHideDone() { updateActiveBoard { $0.hideDone.toggle() } }

    @objc private func toggleSmartSort() {
        updateActiveBoard {
            $0.smartSort.toggle()
            if $0.smartSort { $0.applySmartSort() }
        }
    }

    @objc private func clearCompleted() {
        func prune(_ items: [TaskItem]) -> [TaskItem] {
            items.filter { !$0.done }.map { var i = $0; i.children = prune(i.children); return i }
        }
        updateActiveBoard { board in
            for i in board.sections.indices { board.sections[i].items = prune(board.sections[i].items) }
        }
    }

    @objc private func setFontStyle(_ sender: NSMenuItem) {
        guard let style = (sender.representedObject as? String).flatMap(FontStyle.init(rawValue:)) else { return }
        updateActiveBoard {
            $0.fontStyle = style
            $0.customFontName = nil
        }
    }

    @objc private func toggleItalic() { updateActiveBoard { $0.italic.toggle() } }
    @objc private func toggleBold() { updateActiveBoard { $0.bold.toggle() } }
    @objc private func toggleUnderline() { updateActiveBoard { $0.underline.toggle() } }
    @objc private func toggleStrikethrough() { updateActiveBoard { $0.strikethrough.toggle() } }
    @objc private func toggleOutline() { updateActiveBoard { $0.outline.toggle() } }
    @objc private func toggleCheckboxes() { updateActiveBoard { $0.showCheckboxes.toggle() } }
    /// Bigger / Smaller step through the Size list.
    @objc private func fontBigger() {
        updateActiveBoard { b in b.fontSize = Self.fontSizes.first { $0 > b.fontSize } ?? b.fontSize }
    }
    @objc private func fontSmaller() {
        updateActiveBoard { b in b.fontSize = Self.fontSizes.last { $0 < b.fontSize } ?? b.fontSize }
    }

    @objc private func setKern(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        updateActiveBoard { b in
            switch sender.title {
            case "Tighten", "Loosen": b.kern = max(-3, min(10, b.kern + value))
            default: b.kern = 0
            }
        }
    }

    // MARK: Fonts panel, Copy / Paste Style

    private var fontTargetBoard: UUID?

    private func currentNSFont(_ board: Board) -> NSFont {
        let size = CGFloat(board.fontSize)
        if let name = board.customFontName, let font = NSFont(name: name, size: size) { return font }
        return nsFont(board.fontStyle, size: size)
    }

    @objc private func showFonts() {
        guard let board = activeBoard else { return }
        fontTargetBoard = board.id
        let manager = NSFontManager.shared
        manager.target = self
        manager.action = #selector(changeFont(_:))
        manager.setSelectedFont(currentNSFont(board), isMultiple: false)
        manager.orderFrontFontPanel(self)
    }

    /// Sent by the Fonts panel: any installed font and size can be picked.
    @objc func changeFont(_ sender: Any?) {
        guard let id = activeBoardID ?? fontTargetBoard,
              let i = store.boards.firstIndex(where: { $0.id == id }) else { return }
        let manager = sender as? NSFontManager ?? NSFontManager.shared
        let font = manager.convert(currentNSFont(store.boards[i]))
        store.boards[i].customFontName = font.fontName
        store.boards[i].fontSize = Double(font.pointSize)
    }

    private var copiedStyle: Board?

    @objc private func copyStyle() { copiedStyle = activeBoard }

    @objc private func pasteStyle() {
        guard let style = copiedStyle else { return }
        updateActiveBoard { $0.copyAppearance(from: style) }
    }

    @objc private func useAsDefault() {
        guard let board = activeBoard else { return }
        var style = Board()
        style.copyAppearance(from: board)
        store.defaultAppearance = style
    }

    // MARK: Window actions

    private var activeWindow: NSWindow? { activeBoardID.flatMap { stickies[$0] } }

    @objc private func toggleCollapse() { updateActiveBoard { $0.collapsedSticker.toggle() } }
    @objc private func minimizeSticker() { activeWindow?.miniaturize(nil) }
    @objc private func zoomSticker() { activeWindow?.zoom(nil) }

    @objc private func fillSticker() {
        guard let window = activeWindow, let screen = window.screen?.visibleFrame else { return }
        window.setFrame(screen, display: true, animate: true)
    }

    @objc private func centerSticker() { activeWindow?.center() }

    private enum Placement: String, CaseIterable {
        case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight
        var title: String {
            switch self {
            case .left: return "Left Half"
            case .right: return "Right Half"
            case .top: return "Top Half"
            case .bottom: return "Bottom Half"
            case .topLeft: return "Top Left Quarter"
            case .topRight: return "Top Right Quarter"
            case .bottomLeft: return "Bottom Left Quarter"
            case .bottomRight: return "Bottom Right Quarter"
            }
        }
        func frame(in s: NSRect) -> NSRect {
            let w = s.width / 2, h = s.height / 2
            switch self {
            case .left: return NSRect(x: s.minX, y: s.minY, width: w, height: s.height)
            case .right: return NSRect(x: s.midX, y: s.minY, width: w, height: s.height)
            case .top: return NSRect(x: s.minX, y: s.midY, width: s.width, height: h)
            case .bottom: return NSRect(x: s.minX, y: s.minY, width: s.width, height: h)
            case .topLeft: return NSRect(x: s.minX, y: s.midY, width: w, height: h)
            case .topRight: return NSRect(x: s.midX, y: s.midY, width: w, height: h)
            case .bottomLeft: return NSRect(x: s.minX, y: s.minY, width: w, height: h)
            case .bottomRight: return NSRect(x: s.midX, y: s.minY, width: w, height: h)
            }
        }
    }

    @objc private func placeSticker(_ sender: NSMenuItem) {
        guard let place = (sender.representedObject as? String).flatMap(Placement.init(rawValue:)),
              let window = activeWindow, let screen = window.screen?.visibleFrame else { return }
        window.setFrame(place.frame(in: screen), display: true, animate: true)
    }

    /// Float on Top switches between floating and sitting on the desktop.
    /// Level each sticker had before Float on Top, so turning it off puts it back.
    private var levelBeforeFloat: [UUID: StickyLevel] = [:]

    @objc private func toggleFloat() {
        guard let id = activeBoardID else { return }
        updateActiveBoard { board in
            if board.level == .floating {
                board.level = levelBeforeFloat.removeValue(forKey: id) ?? .desktop
            } else {
                levelBeforeFloat[id] = board.level
                board.level = .floating
            }
        }
    }

    @objc private func toggleTranslucent() {
        updateActiveBoard { $0.opacity = $0.opacity < 0.8 ? 0.95 : 0.6 }
    }

    @objc private func bringAllToFront() {
        NSApp.activate(ignoringOtherApps: true)
        stickies.values.forEach { $0.orderFront(nil) }
    }

    private enum ArrangeOrder: String, CaseIterable {
        case color, name, created
        var title: String {
            switch self {
            case .color: return "Color"
            case .name: return "Name"
            case .created: return "Date Created"
            }
        }
    }

    /// Lays visible stickers out in rows from the top-left of the screen.
    @objc private func arrangeStickers(_ sender: NSMenuItem) {
        guard let order = (sender.representedObject as? String).flatMap(ArrangeOrder.init(rawValue:)),
              let screen = NSScreen.main?.visibleFrame else { return }
        let colorRank: (Board) -> Int = { b in
            b.customColor == nil ? (Self.colorOrder.firstIndex(of: b.color) ?? 99) : 100
        }
        let boards = store.boards.enumerated().filter { $0.element.stickyVisible }.sorted { a, b in
            switch order {
            case .color: return (colorRank(a.element), a.offset) < (colorRank(b.element), b.offset)
            case .name:
                let c = a.element.name.localizedStandardCompare(b.element.name)
                return c == .orderedSame ? a.offset < b.offset : c == .orderedAscending
            case .created: return (a.element.createdAt, a.offset) < (b.element.createdAt, b.offset)
            }
        }.map(\.element)
        let gap: CGFloat = 16
        var x = screen.minX + gap, top = screen.maxY - gap, rowHeight: CGFloat = 0
        for board in boards {
            guard let window = stickies[board.id] else { continue }
            var frame = window.frame
            if x + frame.width > screen.maxX, x > screen.minX + gap {
                x = screen.minX + gap
                top -= rowHeight + gap
                rowHeight = 0
            }
            frame.origin = NSPoint(x: x, y: top - frame.height)
            window.setFrame(frame, display: true, animate: true)
            x += frame.width + gap
            rowHeight = max(rowHeight, frame.height)
        }
    }

    @objc private func setFontSize(_ sender: NSMenuItem) {
        guard let size = sender.representedObject as? Double else { return }
        updateActiveBoard { $0.fontSize = size }
    }

    @objc private func setTextColor(_ sender: NSMenuItem) {
        let hex = sender.representedObject as? String ?? ""
        updateActiveBoard { $0.textColor = hex.isEmpty ? nil : hex }
    }

    @objc private func setNoteColor(_ sender: NSMenuItem) {
        guard let color = (sender.representedObject as? String).flatMap(NoteColor.init(rawValue:)) else { return }
        updateActiveBoard {
            $0.color = color
            $0.customColor = nil
        }
    }

    @objc private func setOpacity(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        updateActiveBoard { $0.opacity = value }
    }

    @objc private func setLevel(_ sender: NSMenuItem) {
        guard let level = (sender.representedObject as? String).flatMap(StickyLevel.init(rawValue:)) else { return }
        updateActiveBoard { $0.level = level }
    }

    // MARK: Text export / import

    private var markdownType: UTType { UTType(filenameExtension: "md") ?? .plainText }

    @objc private func exportText() {
        guard let board = activeBoard else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [markdownType, .plainText]
        panel.nameFieldStringValue = TextFormat.fileName(for: board.name)
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try TextFormat.export(board).write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @objc private func importText() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, markdownType]
        panel.allowsMultipleSelection = true
        panel.message = "Each file becomes a new sticker."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                importSticker(text, name: url.deletingPathExtension().lastPathComponent)
            } catch {
                NSAlert(error: error).runModal()
            }
        }
    }

    @objc private func copyAsText() {
        guard let board = activeBoard else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(TextFormat.export(board), forType: .string)
    }

    @objc private func pasteAsSticker() {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { NSSound.beep(); return }
        importSticker(text, name: "Pasted")
    }

    private func importSticker(_ text: String, name: String) {
        var board = TextFormat.parse(text, fallbackName: name)
        board.color = NoteColor.allCases[store.boards.count % NoteColor.allCases.count]
        pendingKeyBoardID = store.addBoard(board)
    }

    // MARK: Custom colors

    private enum ColorTarget { case background, text }
    private var colorTarget: (board: UUID, kind: ColorTarget)?

    @objc private func customNoteColor() { openColorPanel(.background) }
    @objc private func customTextColor() { openColorPanel(.text) }

    private func openColorPanel(_ kind: ColorTarget) {
        guard let board = activeBoard else { return }
        colorTarget = (board.id, kind)
        let panel = NSColorPanel.shared
        panel.showsAlpha = false
        panel.color = NSColor(kind == .background ? board.background : board.style.ink)
        panel.setTarget(self)
        panel.setAction(#selector(colorPanelChanged(_:)))
        panel.isContinuous = true
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func colorPanelChanged(_ panel: NSColorPanel) {
        // Applies to the sticker clicked last, even if that changed while the panel was open.
        guard let target = colorTarget,
              let i = store.boards.firstIndex(where: { $0.id == (activeBoardID ?? target.board) }) else { return }
        let hex = Color(nsColor: panel.color).hex
        switch target.kind {
        case .background: store.boards[i].customColor = hex
        case .text: store.boards[i].textColor = hex
        }
    }

    @objc private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "StickyTasks Help"
        alert.informativeText = """
        • File ▸ New Sticker (⌘N) puts a new sticker on the desktop.
        • Write like in a text editor: Return starts a new line under the heading, Delete on an empty line removes it and goes back to the line above, ↑/↓ move between lines.
        • Tab makes a line a subtask of the one above; Shift-Tab moves it back out.
        • Hover a row for + (subtask); right-click to move or delete it.
        • Edit ▸ Show Checkboxes switches between a checklist and plain text.
        • Font ▸ Bigger / Smaller (⌘+ / ⌘−) or Font ▸ Size change the text size.
        • Font and Color menus change the sticker you clicked last.
        • Edit ▸ Smart Sort keeps numbered tasks with the same name in order (Homework 1 before Homework 2).
        • File ▸ Export Text… saves a sticker as a Markdown checklist; Import Text… turns a text file into a sticker.
        • Hidden stickers come back from the Window menu or the ✓ icon in the menu bar.
        """
        alert.runModal()
    }
}

extension AppDelegate: NSMenuItemValidation {
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let action = menuItem.action else { return true }
        switch action {
        case #selector(toggleLaunchAtLogin):
            menuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
            return true
        case #selector(newBoard), #selector(showHelp), #selector(toggleSticky(_:)), #selector(showAllStickers),
             #selector(importText), #selector(pasteAsSticker), #selector(bringAllToFront), #selector(arrangeStickers(_:)):
            return true
        default: break
        }
        guard let board = activeBoard else { return false }
        let value = menuItem.representedObject
        switch action {
        case #selector(toggleHideDone): menuItem.state = board.hideDone ? .on : .off
        case #selector(toggleSmartSort): menuItem.state = board.smartSort ? .on : .off
        case #selector(toggleItalic): menuItem.state = board.italic ? .on : .off
        case #selector(toggleBold): menuItem.state = board.bold ? .on : .off
        case #selector(toggleUnderline): menuItem.state = board.underline ? .on : .off
        case #selector(toggleStrikethrough): menuItem.state = board.strikethrough ? .on : .off
        case #selector(toggleOutline): menuItem.state = board.outline ? .on : .off
        case #selector(setKern(_:)):
            switch menuItem.title {
            case "Use Default": menuItem.state = board.kern == 0 && menuItem.tag == 0 ? .on : .off
            default: menuItem.state = .off
            }
        case #selector(pasteStyle): return copiedStyle != nil
        case #selector(toggleCollapse): menuItem.title = board.collapsedSticker ? "Expand" : "Collapse"
        case #selector(toggleFloat): menuItem.state = board.level == .floating ? .on : .off
        case #selector(toggleTranslucent): menuItem.state = board.opacity < 0.8 ? .on : .off
        case #selector(minimizeSticker), #selector(zoomSticker), #selector(fillSticker), #selector(centerSticker),
             #selector(placeSticker(_:)):
            return activeWindow != nil
        case #selector(toggleCheckboxes): menuItem.state = board.showCheckboxes ? .on : .off
        case #selector(setFontStyle(_:)):
            menuItem.state = board.customFontName == nil && board.fontStyle.rawValue == value as? String ? .on : .off
        case #selector(setTextColor(_:)): menuItem.state = (board.textColor ?? "") == value as? String ? .on : .off
        case #selector(setNoteColor(_:)):
            menuItem.state = board.customColor == nil && board.color.rawValue == value as? String ? .on : .off
        case #selector(customNoteColor): menuItem.state = board.customColor != nil ? .on : .off
        case #selector(customTextColor):
            let isPreset = Self.inkPresets.contains { ($0.1 ?? "") == (board.textColor ?? "") }
            menuItem.state = isPreset ? .off : .on
        case #selector(setFontSize(_:)): menuItem.state = board.fontSize == value as? Double ? .on : .off
        case #selector(setOpacity(_:)): menuItem.state = board.opacity == value as? Double ? .on : .off
        case #selector(setLevel(_:)): menuItem.state = board.level.rawValue == value as? String ? .on : .off
        default: break
        }
        return true
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.run()
}
