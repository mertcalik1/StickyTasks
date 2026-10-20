import AppKit
import Combine
import ServiceManagement
import SwiftUI

// MARK: - Model

struct TaskItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var note = ""
    var done = false
    var children: [TaskItem] = []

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
        case .desktop: return "Masaüstünde (pencerelerin arkasında)"
        case .normal: return "Normal pencere gibi"
        case .floating: return "Her zaman en üstte"
        }
    }
}

enum NoteColor: String, Codable, CaseIterable, Identifiable {
    case blue, yellow, pink, green, purple, orange, gray
    var id: String { rawValue }
    var label: String {
        switch self {
        case .blue: return "Mavi"
        case .yellow: return "Sarı"
        case .pink: return "Pembe"
        case .green: return "Yeşil"
        case .purple: return "Mor"
        case .orange: return "Turuncu"
        case .gray: return "Gri"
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
        case .system: return "Sistem"
        case .rounded: return "Yuvarlak"
        case .serif: return "Serif"
        case .mono: return "Daktilo"
        case .marker: return "Keçeli"
        case .noteworthy: return "El yazısı"
        case .chalkboard: return "Tebeşir"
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
    var name = "Yeni Pano"
    var color: NoteColor = .yellow
    /// Hex like "#A1B2C3"; overrides `color` when set.
    var customColor: String?
    /// Hex text color; black when nil.
    var textColor: String?
    var fontStyle: FontStyle = .system
    var italic = false
    var opacity = 0.95
    var fontSize = 13.0
    var hideDone = false
    var stickyVisible = false
    var level: StickyLevel = .desktop
    var sections: [TaskSection] = []

    var background: Color { customColor.flatMap(Color.init(hex:)) ?? color.color }

    var style: NoteStyle {
        NoteStyle(fontStyle: fontStyle, size: fontSize, italic: italic,
                  ink: textColor.flatMap(Color.init(hex:)) ?? .black)
    }
}

/// Everything the task views need to draw text in a board's chosen look.
struct NoteStyle {
    var fontStyle: FontStyle = .system
    var size = 13.0
    var italic = false
    var ink: Color = .black

    func font(_ delta: Double = 0, weight: Font.Weight = .regular) -> Font {
        fontStyle.font(size: size + delta, weight: weight, italic: italic)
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
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? d.fontSize
        hideDone = try c.decodeIfPresent(Bool.self, forKey: .hideDone) ?? d.hideDone
        stickyVisible = try c.decodeIfPresent(Bool.self, forKey: .stickyVisible) ?? d.stickyVisible
        level = (try? c.decodeIfPresent(StickyLevel.self, forKey: .level)) ?? d.level
        sections = try c.decodeIfPresent([TaskSection].self, forKey: .sections) ?? d.sections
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
}

final class Store: ObservableObject {
    static let shared = Store()

    @Published var boards: [Board] = [] { didSet { scheduleSave() } }
    @Published var selectedBoardID: UUID?
    @Published var focusRequest: FocusRequest?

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
                    .appendingPathComponent("boards-yedek-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: fileURL, to: backup)
                boards = Sample.boards
            }
        } else {
            boards = Sample.boards
        }
        selectedBoardID = boards.first?.id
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
    func addBoard() -> UUID {
        let colors = NoteColor.allCases
        var board = Board()
        board.color = colors[boards.count % colors.count]
        board.sections = [TaskSection(title: "Başlık")]
        boards.append(board)
        selectedBoardID = board.id
        return board.id
    }

    func deleteBoard(_ id: UUID) {
        boards.remove(id: id)
        if selectedBoardID == id { selectedBoardID = boards.first?.id }
    }

    func requestFocus(_ id: UUID, context: String) {
        focusRequest = FocusRequest(id: id, context: context)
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

extension EnvironmentValues {
    var editContext: String {
        get { self[EditContextKey.self] }
        set { self[EditContextKey.self] = newValue }
    }
    var hideDone: Bool {
        get { self[HideDoneKey.self] }
        set { self[HideDoneKey.self] = newValue }
    }
    var noteStyle: NoteStyle {
        get { self[NoteStyleKey.self] }
        set { self[NoteStyleKey.self] = newValue }
    }
}

func confirm(_ title: String, _ info: String, button: String = "Sil") -> Bool {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = info
    alert.alertStyle = .warning
    alert.addButton(withTitle: button)
    alert.addButton(withTitle: "Vazgeç")
    return alert.runModal() == .alertFirstButtonReturn
}

// MARK: - Task rows

struct TaskRow: View {
    @EnvironmentObject var store: Store
    @Environment(\.editContext) var context
    @Environment(\.hideDone) var hideDone
    @Environment(\.noteStyle) var style
    @Binding var item: TaskItem
    let onDelete: () -> Void
    let onReturn: () -> Void
    let onMove: (Int) -> Void

    @FocusState private var titleFocused: Bool
    @State private var hovering = false

    var body: some View {
        let ink = style.ink
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Button { item.setDone(!item.done) } label: {
                    Image(systemName: item.done ? "checkmark.square.fill" : "square")
                        .font(.system(size: style.size + 1))
                        .foregroundStyle(item.done ? Color.green : ink.opacity(0.55))
                }
                .buttonStyle(.plain)

                TextField("Görev", text: $item.title)
                    .textFieldStyle(.plain)
                    .font(style.font())
                    .strikethrough(item.done, color: ink.opacity(0.4))
                    .foregroundStyle(item.done ? ink.opacity(0.45) : ink)
                    .focused($titleFocused)
                    .onSubmit(onReturn)

                HStack(spacing: 4) {
                    Button(action: addChild) { Image(systemName: "plus.circle") }
                        .help("Alt görev ekle")
                    Button(action: onDelete) { Image(systemName: "trash") }
                        .help("Sil")
                }
                .buttonStyle(.plain)
                .font(.system(size: style.size - 1))
                .foregroundStyle(ink.opacity(0.45))
                .opacity(hovering ? 1 : 0)

                TextField(hovering ? "not" : "", text: $item.note)
                    .textFieldStyle(.plain)
                    .font(style.font(-1))
                    .foregroundStyle(ink.opacity(0.6))
                    .multilineTextAlignment(.trailing)
                    .frame(width: style.size * 6.5)
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .contextMenu {
                Button("Alt görev ekle", action: addChild)
                Button("Yukarı taşı") { onMove(-1) }
                Button("Aşağı taşı") { onMove(1) }
                Divider()
                Button("Sil", role: .destructive, action: onDelete)
            }

            if !item.children.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach($item.children) { $child in
                        if !(hideDone && child.done) {
                            AnyView(TaskRow(
                                item: $child,
                                onDelete: { [id = child.id] in item.children.remove(id: id) },
                                onReturn: { [id = child.id] in insertChild(after: id) },
                                onMove: { [id = child.id] offset in item.children.move(id: id, by: offset) }
                            ))
                        }
                    }
                }
                .padding(.leading, style.size + 8)
            }
        }
        .onAppear(perform: claimFocus)
    }

    private func addChild() {
        let new = TaskItem()
        item.children.append(new)
        store.requestFocus(new.id, context: context)
    }

    private func insertChild(after id: UUID) {
        let new = TaskItem()
        item.children.insert(new, after: id)
        store.requestFocus(new.id, context: context)
    }

    private func claimFocus() {
        guard let request = store.focusRequest, request.id == item.id, request.context == context else { return }
        store.focusRequest = nil
        DispatchQueue.main.async { titleFocused = true }
    }
}

// MARK: - Sections

struct SectionView: View {
    @EnvironmentObject var store: Store
    @Environment(\.editContext) var context
    @Environment(\.hideDone) var hideDone
    @Environment(\.noteStyle) var style
    @Binding var section: TaskSection
    let onDelete: () -> Void
    let onMove: (Int) -> Void

    @FocusState private var titleFocused: Bool
    @State private var hovering = false

    var body: some View {
        let ink = style.ink
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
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

                TextField("Başlık", text: $section.title)
                    .textFieldStyle(.plain)
                    .font(style.font(1, weight: .semibold))
                    .underline()
                    .foregroundStyle(ink)
                    .focused($titleFocused)
                    .onSubmit { addTask(atTop: true) }

                let c = section.counts
                if c.total > 0 {
                    Text("\(c.done)/\(c.total)")
                        .font(.system(size: style.size - 2, weight: .medium).monospacedDigit())
                        .foregroundStyle(c.done == c.total ? Color.green : ink.opacity(0.45))
                }

                Group {
                    Button { addTask(atTop: false) } label: { Image(systemName: "plus") }
                        .buttonStyle(.plain)
                        .help("Görev ekle")
                    Menu {
                        Button("Görev ekle") { addTask(atTop: false) }
                        Button("Tamamlananları temizle") { removeDone() }
                        Divider()
                        Button("Yukarı taşı") { onMove(-1) }
                        Button("Aşağı taşı") { onMove(1) }
                        Divider()
                        Button("Başlığı sil", role: .destructive) { deleteSection() }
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
                                onDelete: { [id = item.id] in section.items.remove(id: id) },
                                onReturn: { [id = item.id] in insertTask(after: id) },
                                onMove: { [id = item.id] offset in section.items.move(id: id, by: offset) }
                            )
                        }
                    }
                }
                .padding(.leading, 18)
            }
        }
        .onAppear(perform: claimFocus)
    }

    private func addTask(atTop: Bool) {
        let new = TaskItem()
        if atTop { section.items.insert(new, at: 0) } else { section.items.append(new) }
        section.collapsed = false
        store.requestFocus(new.id, context: context)
    }

    private func insertTask(after id: UUID) {
        let new = TaskItem()
        section.items.insert(new, after: id)
        store.requestFocus(new.id, context: context)
    }

    private func removeDone() {
        func prune(_ items: [TaskItem]) -> [TaskItem] {
            items.filter { !$0.done }.map { var i = $0; i.children = prune(i.children); return i }
        }
        section.items = prune(section.items)
    }

    private func deleteSection() {
        let name = section.title.isEmpty ? "Bu başlık" : "“\(section.title)”"
        if section.items.isEmpty || confirm("\(name) silinsin mi?", "İçindeki tüm görevler de silinir.") {
            onDelete()
        }
    }

    private func claimFocus() {
        guard let request = store.focusRequest, request.id == section.id, request.context == context else { return }
        store.focusRequest = nil
        DispatchQueue.main.async { titleFocused = true }
    }
}

// MARK: - Board

struct BoardView: View {
    @EnvironmentObject var store: Store
    @Environment(\.editContext) var context
    @Binding var board: Board

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: board.fontSize * 0.9) {
                ForEach($board.sections) { $section in
                    SectionView(
                        section: $section,
                        onDelete: { [id = section.id] in board.sections.remove(id: id) },
                        onMove: { [id = section.id] offset in board.sections.move(id: id, by: offset) }
                    )
                }
                Button(action: addSection) {
                    Label("Başlık ekle", systemImage: "plus")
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
        .environment(\.hideDone, board.hideDone)
        .environment(\.noteStyle, board.style)
    }

    private func addSection() {
        let new = TaskSection()
        board.sections.append(new)
        store.requestFocus(new.id, context: context)
    }
}

// MARK: - Appearance settings

struct Swatch: View {
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(color)
                .frame(width: 20, height: 20)
                .overlay(Circle().stroke(Color.primary.opacity(0.25)))
                .overlay(Circle().stroke(Color.accentColor, lineWidth: 2).padding(-3).opacity(selected ? 1 : 0))
        }
        .buttonStyle(.plain)
    }
}

/// Popover opened from the palette button in the top-left corner of a sticker or board.
struct AppearancePanel: View {
    @Binding var board: Board

    private let inkPresets = ["#000000", "#48484A", "#1F3A93", "#7A1F1F", "#1E5E3A", "#FFFFFF"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            group("Arka plan rengi") {
                HStack(spacing: 9) {
                    ForEach(NoteColor.allCases) { c in
                        Swatch(color: c.color, selected: board.customColor == nil && board.color == c) {
                            board.color = c
                            board.customColor = nil
                        }
                        .help(c.label)
                    }
                    ColorPicker("", selection: backgroundBinding, supportsOpacity: false)
                        .labelsHidden()
                        .help("Özel renk seç")
                }
            }

            group("Yazı rengi") {
                HStack(spacing: 9) {
                    ForEach(inkPresets, id: \.self) { hex in
                        Swatch(color: Color(hex: hex) ?? .black, selected: (board.textColor ?? "#000000") == hex) {
                            board.textColor = hex == "#000000" ? nil : hex
                        }
                    }
                    ColorPicker("", selection: inkBinding, supportsOpacity: false)
                        .labelsHidden()
                        .help("Özel yazı rengi seç")
                }
            }

            group("Yazı tipi") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], spacing: 6) {
                    ForEach(FontStyle.allCases) { f in
                        let selected = board.fontStyle == f
                        Button { board.fontStyle = f } label: {
                            Text(f.label)
                                .font(f.font(size: 13, italic: board.italic))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 6)
                                    .fill(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06)))
                                .overlay(RoundedRectangle(cornerRadius: 6)
                                    .stroke(selected ? Color.accentColor : .clear, lineWidth: 1.5))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                Toggle("İtalik", isOn: $board.italic)
            }

            group("Boyut ve saydamlık") {
                HStack {
                    Image(systemName: "textformat.size.smaller")
                    Slider(value: $board.fontSize, in: 10...22, step: 1)
                    Image(systemName: "textformat.size.larger")
                    Text("\(Int(board.fontSize))").monospacedDigit().frame(width: 24, alignment: .trailing)
                }
                HStack {
                    Image(systemName: "circle.lefthalf.filled")
                    Slider(value: $board.opacity, in: 0.4...1)
                    Text("%\(Int((board.opacity * 100).rounded()))").monospacedDigit().frame(width: 40, alignment: .trailing)
                }
            }

            group("Sticker") {
                Picker("Konum", selection: $board.level) {
                    ForEach(StickyLevel.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Tamamlananları gizle", isOn: $board.hideDone)
            }
        }
        .padding(16)
        .frame(width: 310)
    }

    private var backgroundBinding: Binding<Color> {
        Binding(get: { board.background }, set: { board.customColor = $0.hex })
    }

    private var inkBinding: Binding<Color> {
        Binding(get: { board.style.ink }, set: { board.textColor = $0.hex })
    }

    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }
}

struct AppearanceButton: View {
    @Binding var board: Board
    var size = 13.0
    @State private var shown = false

    var body: some View {
        Button { shown.toggle() } label: {
            Image(systemName: "paintpalette")
                .font(.system(size: size))
        }
        .buttonStyle(.plain)
        .help("Renk ve yazı tipi")
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            AppearancePanel(board: $board)
        }
    }
}

// MARK: - Sticker window content

struct StickyView: View {
    @EnvironmentObject var store: Store
    let boardID: UUID
    @State private var hovering = false

    var body: some View {
        let board = store.binding(boardID)
        let style = board.wrappedValue.style
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                AppearanceButton(board: board, size: style.size)
                    .foregroundStyle(style.ink.opacity(0.55))
                    .opacity(hovering ? 1 : 0.35)
                Text(board.wrappedValue.name)
                    .font(style.font(2, weight: .bold))
                    .foregroundStyle(style.ink.opacity(0.8))
                    .lineLimit(1)
                Spacer()
                Group {
                    Button { AppDelegate.shared?.showMain(select: boardID) } label: {
                        Image(systemName: "macwindow")
                    }
                    .help("Uygulamada aç")
                    Button { board.wrappedValue.stickyVisible = false } label: {
                        Image(systemName: "xmark")
                    }
                    .help("Sticker'ı gizle")
                }
                .buttonStyle(.plain)
                .foregroundStyle(style.ink.opacity(0.5))
                .opacity(hovering ? 1 : 0)
            }
            .padding(.leading, 14)
            .padding(.trailing, 12)
            .padding(.top, 10)
            .padding(.bottom, 2)

            BoardView(board: board)
        }
        .background(board.wrappedValue.background.opacity(board.wrappedValue.opacity))
        .ignoresSafeArea()
        .onHover { hovering = $0 }
        .environment(\.editContext, "sticky")
        .environment(\.colorScheme, .light)
    }
}

// MARK: - Main window content

struct MainView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                List(selection: $store.selectedBoardID) {
                    Section("Panolar") {
                        ForEach(store.boards) { board in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(board.background)
                                    .overlay(Circle().stroke(Color.black.opacity(0.2)))
                                    .frame(width: 11, height: 11)
                                Text(board.name.isEmpty ? "Adsız" : board.name)
                                Spacer()
                                if board.stickyVisible {
                                    Image(systemName: "pin.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .help("Masaüstünde gösteriliyor")
                                }
                            }
                            .tag(board.id)
                            .contextMenu {
                                Button(board.stickyVisible ? "Masaüstünden kaldır" : "Masaüstünde göster") {
                                    store.binding(board.id).wrappedValue.stickyVisible.toggle()
                                }
                                Divider()
                                Button("Panoyu sil", role: .destructive) { deleteBoard(board) }
                            }
                        }
                        .onMove { store.boards.move(fromOffsets: $0, toOffset: $1) }
                    }
                }
                .listStyle(.sidebar)
                Divider()
                HStack {
                    Button { store.addBoard() } label: { Label("Yeni pano", systemImage: "plus") }
                        .buttonStyle(.borderless)
                    Spacer()
                }
                .padding(10)
            }
            .frame(width: 220)

            Divider()

            if let id = store.selectedBoardID, store.boards.contains(where: { $0.id == id }) {
                BoardEditor(board: store.binding(id))
            } else {
                Text("Soldan bir pano seç ya da yeni pano oluştur.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func deleteBoard(_ board: Board) {
        if confirm("“\(board.name)” silinsin mi?", "Bu panodaki tüm başlıklar ve görevler silinir.") {
            store.deleteBoard(board.id)
        }
    }
}

struct BoardEditor: View {
    @Binding var board: Board

    var body: some View {
        let style = board.style
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                AppearanceButton(board: $board, size: 18)
                    .foregroundStyle(style.ink.opacity(0.6))
                TextField("Pano adı", text: $board.name)
                    .textFieldStyle(.plain)
                    .font(style.fontStyle.font(size: 22, weight: .bold, italic: style.italic))
                    .foregroundStyle(style.ink)
                Toggle("Masaüstünde göster", isOn: $board.stickyVisible)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .foregroundStyle(style.ink)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(board.background)

            Divider()

            BoardView(board: $board)
                .background(board.background.opacity(0.5))
        }
        .environment(\.editContext, "main")
        .environment(\.colorScheme, .light)
    }
}

// MARK: - App

final class StickyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    static weak var shared: AppDelegate?

    let store = Store.shared
    var mainWindow: NSWindow?
    var stickies: [UUID: NSWindow] = [:]
    var stickyLevels: [UUID: StickyLevel] = [:]
    var statusItem: NSStatusItem!
    var cancellable: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        buildMainMenu()
        setupStatusItem()
        cancellable = store.$boards
            .receive(on: RunLoop.main)
            .sink { [weak self] boards in self?.syncStickies(boards) }
        // Opened at login with stickers on screen → stay quiet; otherwise show the app.
        if !store.boards.contains(where: { $0.stickyVisible }) { showMain(select: nil) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMain(select: nil)
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) { store.saveNow() }

    // MARK: Main window

    @objc func openMain() { showMain(select: nil) }

    func showMain(select id: UUID?) {
        if let id { store.selectedBoardID = id }
        if mainWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 880, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered, defer: false)
            window.title = "StickyTasks"
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: MainView().environmentObject(store))
            host.sizingOptions = [.minSize]
            window.contentView = host
            window.minSize = NSSize(width: 600, height: 400)
            if !window.setFrameUsingName("MainWindow") { window.center() }
            window.setFrameAutosaveName("MainWindow")
            mainWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    // MARK: Stickers

    func syncStickies(_ boards: [Board]) {
        let visible = Set(boards.filter { $0.stickyVisible }.map(\.id))
        for (id, window) in stickies where !visible.contains(id) {
            stickies[id] = nil
            stickyLevels[id] = nil
            window.close()
        }
        for (index, board) in boards.enumerated() where board.stickyVisible {
            let window = stickies[board.id] ?? makeSticky(for: board, index: index)
            if stickyLevels[board.id] != board.level {
                apply(board.level, to: window)
                stickyLevels[board.id] = board.level
                window.orderFront(nil)
            }
        }
    }

    private func makeSticky(for board: Board, index: Int) -> NSWindow {
        let window = StickyWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 520),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = true
        }
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 220, height: 150)
        window.delegate = self

        let host = NSHostingView(rootView: StickyView(boardID: board.id).environmentObject(store))
        host.sizingOptions = []
        window.contentView = host

        let name = "Sticky-\(board.id.uuidString)"
        if !window.setFrameUsingName(name), let screen = NSScreen.main?.visibleFrame {
            let x = screen.minX + 24 + CGFloat(index) * 380
            window.setFrameOrigin(NSPoint(x: x, y: screen.maxY - 520 - 24))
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
        stickies[id] = nil
        stickyLevels[id] = nil
        DispatchQueue.main.async {
            if let i = self.store.boards.firstIndex(where: { $0.id == id }) {
                self.store.boards[i].stickyVisible = false
            }
        }
    }

    // MARK: Menus

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "StickyTasks")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusItem.menu else { return }
        menu.removeAllItems()
        menu.addItem(withTitle: "StickyTasks'ı Aç", action: #selector(openMain), keyEquivalent: "").target = self
        menu.addItem(.separator())
        let header = NSMenuItem(title: "Masaüstünde göster", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        for board in store.boards {
            let item = NSMenuItem(title: board.name.isEmpty ? "Adsız" : board.name,
                                  action: #selector(toggleSticky(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = board.id
            item.state = board.stickyVisible ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let login = NSMenuItem(title: "Girişte otomatik başlat", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Çıkış", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc private func toggleSticky(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let i = store.boards.firstIndex(where: { $0.id == id }) else { return }
        store.boards[i].stickyVisible.toggle()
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

    private func buildMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "StickyTasks Hakkında",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "StickyTasks'ı Gizle", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Çıkış", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Düzen")
        editMenu.addItem(withTitle: "Geri Al", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Yinele", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Kes", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Kopyala", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Yapıştır", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Tümünü Seç", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Pencere")
        windowMenu.addItem(withTitle: "Ana Pencere", action: #selector(openMain), keyEquivalent: "0").target = self
        windowMenu.addItem(withTitle: "Küçült", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Kapat", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    app.run()
}
