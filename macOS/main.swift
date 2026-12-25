import SwiftUI
import AppKit

final class PanelFields: ObservableObject {
    @Published var language = Language.choice {
        didSet {
            Language.choice = language
            UserDefaults.standard.set(language, forKey: "interfaceLanguage")
            NotificationCenter.default.post(name: .init("WeeksLanguageChanged"), object: nil)
        }
    }
    @Published var countText = ""
    @Published var firstText = ""
    @Published var baseline = Date()
    @Published var today = Date()
    @Published var elapsedText = "0"
    @Published var adjusting = false
}

struct Panel: View {
    @StateObject private var form = PanelFields()
    @ObservedObject var store: Store
    let openEditor: () -> Void
    func resize() {
        guard let n = Int(form.countText), Weeks.limits.contains(n) else { return }
        store.change { $0.resize(n) }
    }
    func fill() {
        guard let n = Int(form.firstText), (0...store.state.count).contains(n) else { return }
        store.change { $0.setMarkedCount(n) }
    }
    func reloadFields() {
        let w = store.state
        form.today = Date()
        form.countText = String(w.count)
        form.firstText = String(w.marked.count)
        form.baseline = form.today
        form.elapsedText = String(min(w.count,w.elapsed(on: form.today) ?? w.marked.count))
        form.adjusting = w.calendarAnchor == nil
    }
    func setBaseline() {
        guard let n = Int(form.elapsedText), (0...store.state.count).contains(n) else { return }
        store.change { $0.startTracking(on: form.baseline, elapsed: n) }
        form.adjusting = false
        form.today = Date()
    }
    @ViewBuilder var tracking: some View {
        let w = store.state
        let n = w.due(on: form.today) ?? 0
        if form.adjusting || w.calendarAnchor == nil {
            HStack {
                Text(tr("Прошло", "Elapsed"))
                TextField("0–" + String(w.count),text:$form.elapsedText).frame(width:68).onSubmit(setBaseline)
                DatePicker(tr("на дату", "as of"),selection:$form.baseline,in: ...Date(),displayedComponents:.date)
                Spacer()
                if w.calendarAnchor != nil { Button(tr("Отмена", "Cancel")) { form.adjusting = false } }
                Button(tr("Задать отсчёт", "Set baseline"),action:setBaseline)
                    .disabled(!(0...w.count).contains(Int(form.elapsedText) ?? -1))
            }
        } else {
            HStack {
                Text(tr("Прошло: ", "Elapsed: ") + String(w.elapsed(on:form.today) ?? 0) + tr("   ·   К отметке: ", "   ·   To mark: ") + String(n))
                Spacer()
                if n > 0 {
                    Button(tr("Закрасить ещё ", "Mark another ") + String(n)) {
                        store.change { $0.setMarkedCount($0.marked.count + n) }
                    }.buttonStyle(.borderedProminent)
                }
                Button(tr("Изменить отсчёт", "Edit baseline")) { reloadFields(); form.adjusting = true }
            }
        }
        Text(tr("Календарь обновляется ", "The calendar updates ") + w.period.boundary + tr(". Отметки ставятся вручную.", ". Mark cells manually."))
            .font(.caption).foregroundStyle(.secondary)
    }
    func picker(_ label: String, _ key: WritableKeyPath<Weeks, Ink>) -> some View {
        ColorPicker(label, selection: Binding(get: { store.state[keyPath: key].color }, set: { value in
            if let ink = Ink(value) { store.change { $0[keyPath: key] = ink } }
        }), supportsOpacity: false)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let w = store.state
            Picker(tr("Одна клетка", "One cell"), selection: Binding(get: { store.state.period },set: { value in
                store.change { $0.select(value) }
                reloadFields()
            })) {
                ForEach(Period.allCases,id: \.self) { p in Text(p.title).tag(p) }
            }.pickerStyle(.segmented)
            WeekBoard(state: w, toggle: store.toggle)
            HStack {
                Text(tr("Последняя отметка", "Last marked"))
                Text(w.lastMarkedAt?.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Language.locale)) ?? tr("Дата не записана", "No date recorded"))
                Spacer()
                Button(tr("Отметить следующую", "Mark next")) {
                    if let i = (0..<w.count).first(where: { !w.marked.contains($0) }) { store.toggle(i) }
                }.disabled(w.marked.count == w.count)
            }
            HStack {
                Text(tr("Цель", "Goal"))
                TextField("1–10000", text: $form.countText).frame(width: 76)
                    .accessibilityLabel(tr("Цель", "Goal")).onSubmit(resize)
                Button(tr("Изменить", "Update"), action: resize)
                    .disabled(Int(form.countText) == w.count || !Weeks.limits.contains(Int(form.countText) ?? 0))
                Spacer()
                Text(tr("Закрашено", "Marked"))
                TextField("0–" + String(w.count), text: $form.firstText).frame(width: 76).foregroundStyle(Color.accentColor).bold()
                    .accessibilityLabel(tr("Количество закрашенных клеток", "Number of marked cells")).onSubmit(fill)
                Button(tr("Применить", "Apply"), action: fill).disabled(!(0...w.count).contains(Int(form.firstText) ?? -1) || Int(form.firstText) == w.marked.count)
            }
            tracking
            Picker(tr("Обои", "Wallpaper"), selection: Binding(get: { w.allScreens == true }, set: { value in
                store.change { $0.allScreens = value }
            })) {
                Text(tr("Основной экран", "Main display")).tag(false)
                Text(tr("Все экраны", "All displays")).tag(true)
            }.pickerStyle(.segmented)
            HStack { picker(tr("Фон", "Background"), \.background); Spacer(); picker(tr("Пустые", "Empty"), \.empty); Spacer(); picker(tr("Отметки", "Marked"), \.filled) }
            if let message = store.problem {
                Text(message).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(tr("Оформление…", "Customize…"), action: openEditor).disabled(store.unreadable)
                Image(systemName: "globe").accessibilityHidden(true)
                Picker("Language / Язык", selection: $form.language) {
                    Text(tr("Авто", "Auto")).tag("auto")
                    Text("English").tag("en")
                    Text("Русский").tag("ru")
                }.labelsHidden().frame(width: 105).help("Language / Язык")
                Button(tr("Выйти", "Quit")) { NSApp.terminate(nil) }
                Spacer()
                if store.problem != nil {
                    Button(tr("Повторить", "Retry")) { store.commit() }
                } else if !w.enabled {
                    Button(tr("Установить обои", "Set wallpaper")) { store.change { $0.enabled = true } }.buttonStyle(.borderedProminent)
                }
            }
        }.padding(18).environment(\.locale, Language.locale)
        .onAppear { reloadFields() }
        .onChange(of: store.state.calendarAnchor) { _, value in if value != nil { form.adjusting = false } }
        .onChange(of: store.state.marked.count) { _, n in form.firstText = String(n) }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in form.today = Date() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in form.today = Date() }
    }
}

struct WeekBoard: View {
    let state: Weeks
    let toggle: (Int) -> Void
    var body: some View {
        GeometryReader { geo in
            let columns = state.boardColumns
            let rows = (state.count + columns - 1) / columns
            let pitch = max(0, min((geo.size.width - 24) / CGFloat(columns),
                                   (geo.size.height - 24) / CGFloat(rows)))
            let left = (geo.size.width - pitch * CGFloat(columns)) / 2
            let top = (geo.size.height - pitch * CGFloat(rows)) / 2
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(state.background.color))
                var filled = Path()
                var empty = Path()
                for i in 0..<state.count {
                    let rect = CGRect(x: left + (CGFloat(i % columns) + 0.09) * pitch,
                                      y: top + (CGFloat(i / columns) + 0.09) * pitch,
                                      width: pitch * 0.82, height: pitch * 0.82)
                    if state.marked.contains(i) { filled.addRect(rect) } else { empty.addRect(rect) }
                }
                ctx.fill(empty, with: .color(state.empty.color))
                ctx.fill(filled, with: .color(state.filled.color))
            }.clipShape(RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
             .onTapGesture { point in
                 guard pitch > 0, point.x >= left, point.y >= top else { return }
                 let col = Int((point.x - left) / pitch), row = Int((point.y - top) / pitch)
                 let i = row * columns + col
                 if col < columns && i < state.count { toggle(i) }
             }
             .accessibilityRepresentation {
                 ForEach(0..<state.count, id: \.self) { i in
                     Button(tr("Клетка ", "Cell ") + String(i + 1)) { toggle(i) }
                         .accessibilityValue(state.marked.contains(i) ? tr("Отмечена", "Marked") : tr("Пустая", "Empty"))
                 }
             }
        }
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var item: NSStatusItem!
    var window: NSWindow!
    private var editorWindow: NSWindow?
    func applicationDidFinishLaunching(_ notification: Notification) {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Недели", isDirectory: true)
        let store = Store(directory: directory, apply: updateDesktop)
        let host = NSHostingController(rootView: Panel(store: store, openEditor: { [weak self] in self?.edit(store) }))
        host.sizingOptions = []
        window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .resizable, .miniaturizable]
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentMinSize = CGSize(width: 640, height: 520)
        let visible = NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
        window.setFrame(visible.insetBy(dx: visible.width * 0.05, dy: visible.height * 0.05), display: false)
        window.title = tr("Недели · 1.12", "Weeks · 1.12")
        window.isReleasedWhenClosed = false
        window.center()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: tr("Недели", "Weeks"))
        item.button?.toolTip = tr("Недели", "Weeks")
        NotificationCenter.default.addObserver(self, selector: #selector(refreshLanguage), name: .init("WeeksLanguageChanged"), object: nil)
        item.button?.target = self
        item.button?.action = #selector(show)
        show()
    }
    @objc private func refreshLanguage() {
        window.title = tr("Недели · 1.12", "Weeks · 1.12")
        item.button?.toolTip = tr("Недели", "Weeks")
        item.button?.setAccessibilityLabel(item.button?.toolTip)
    }
    private func edit(_ store: Store) {
        if let editorWindow {
            editorWindow.makeKeyAndOrderFront(nil)
            return
        }
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let frame = visible.insetBy(dx: floor(visible.width * 0.045), dy: floor(visible.height * 0.045))
        let editor = EditorWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        editor.title = tr("Оформление обоев · 1.12", "Wallpaper editor · 1.12")
        editor.isReleasedWhenClosed = false
        editor.collectionBehavior = [.fullScreenPrimary]
        editor.delegate = self
        let draft = LayoutDraft()
        editor.draft = draft
        draft.prepare(store)
        let view = WallpaperEditor(store: store, draft: draft,
                                   close: { [weak editor] in editor?.close() },
                                   toggleFullScreen: { [weak editor] in editor?.toggleFullScreen(nil) })
        let host = NSHostingController(rootView: view)
        host.sizingOptions = []
        editor.contentViewController = host
        editor.contentMinSize = NSSize(width: min(660, visible.width), height: min(460, visible.height - 32))
        editor.setFrame(frame, display: false)
        editorWindow = editor
        window.orderOut(nil)
        editor.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing === editorWindow else { return }
        editorWindow = nil
        window.makeKeyAndOrderFront(nil)
    }
    @objc func show() {
        NSApp.activate(ignoringOtherApps: true)
        (editorWindow ?? window)?.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if window != nil { show() }
        return true
    }
}
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = Delegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
