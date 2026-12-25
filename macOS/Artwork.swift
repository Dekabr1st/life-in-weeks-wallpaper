import SwiftUI
import AppKit
import CoreText
import ImageIO
import UniformTypeIdentifiers

struct WallText: Codable, Identifiable, Equatable {
    var id = UUID()
    var depth: Int?
    var value = tr("Твой текст", "Your text")
    var font = "Baskerville"
    var points = 30.0 // Relative to a screen with a 900-point short edge.
    var ink = Ink(0.18, 0.18, 0.18)
    var x = 0.5
    var y = 0.8

    func layout(on size: CGSize) -> TextLayout {
        let scale = min(size.width, size.height) / 900
        let face = CTFontCreateWithName(font as CFString, points * scale, nil)
        let attributes: [NSAttributedString.Key: Any] = [.font: face, .foregroundColor: ink.cg]
        let lines = value.components(separatedBy: "\n").map {
            CTLineCreateWithAttributedString(NSAttributedString(string: $0, attributes: attributes))
        }
        let ascent = CTFontGetAscent(face)
        let height = ascent + CTFontGetDescent(face)
        let step = max(height * 1.15, height + CTFontGetLeading(face))
        let widths = lines.map { CTLineGetTypographicBounds($0, nil, nil, nil) }
        let bounds = CGSize(width: max(widths.max() ?? 0, 4) + 0.5 * points * scale,
                            height: height + CGFloat(lines.count - 1) * step)
        return TextLayout(lines: lines, widths: widths, size: bounds, ascent: ascent, step: step)
    }
}

struct TextLayout {
    let lines: [CTLine]
    let widths: [Double]
    let size: CGSize
    let ascent, step: CGFloat
    func draw(_ ctx: CGContext, center: CGPoint) {
        ctx.saveGState()
        ctx.textMatrix = .identity
        for (i, line) in lines.enumerated() {
            ctx.textPosition = CGPoint(x: center.x - widths[i] / 2,
                y: center.y + size.height / 2 - ascent - CGFloat(i) * step)
            CTLineDraw(line, ctx)
        }
        ctx.restoreGState()
    }
}

struct GoalPicture: Codable, Identifiable, Equatable {
    var id = UUID()
    var depth: Int?
    var x: Double
    var y: Double    // Center measured from the top, as a fraction of the display.
    var scale = 0.27 // Long edge as a fraction of the display's shorter edge.
    var quarterTurns: Int?
    var turns: Int { (quarterTurns ?? 0).clamped(to: 0...3) }
    func draw(_ image: CGImage, in ctx: CGContext, center: CGPoint, unrotated: CGSize) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -CGFloat(turns) * .pi / 2)
        ctx.draw(image, in: CGRect(x: -unrotated.width / 2, y: -unrotated.height / 2,
                                   width: unrotated.width, height: unrotated.height))
        ctx.restoreGState()
    }
    func file(in directory: URL) -> URL {
        directory.appendingPathComponent("goal-" + id.uuidString + ".png")
    }
    func load(in directory: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(file(in: directory) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary),
              CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
        else { throw Failure(tr("Не удалось прочитать картинку цели.", "Could not read the image.")) }
        return image
    }
    func rect(size: CGSize, image: CGImage, flipped: Bool) -> CGRect {
        let factor = min(size.width, size.height) * scale / CGFloat(max(image.width, image.height))
        let width = CGFloat(image.width) * factor
        let height = CGFloat(image.height) * factor
        return CGRect(x: x * size.width - width/2, y: (flipped ? y : 1-y) * size.height - height/2,
                      width: width, height: height)
    }
}

enum ArtLayer: Identifiable {
    case picture(GoalPicture)
    case text(WallText)
    var id: UUID {
        switch self { case .picture(let p): return p.id; case .text(let t): return t.id }
    }
    var depth: Int {
        switch self { case .picture(let p): return p.depth ?? 0; case .text(let t): return t.depth ?? 0 }
    }
    static func ordered(_ pictures: [GoalPicture], _ texts: [WallText]) -> [Self] {
        let layers = pictures.map(Self.picture) + texts.map(Self.text)
        return layers.enumerated().sorted {
            ($0.element.depth, $0.offset) < ($1.element.depth, $1.offset)
        }.map(\.element)
    }
}

@MainActor
final class LayoutDraft: ObservableObject {
    @Published var texts = [WallText]()
    @Published var pictures = [GoalPicture]()
    @Published var selected: UUID?
    @Published var error: String?
    func pictureLabel(_ i: Int, _ picture: GoalPicture) -> String {
        let name = tr("Картинка ", "Image ") + String(i+1)
        return images[picture.id] == nil ? name + tr(" (недоступна)", " (unavailable)") : name
    }
    @Published var area: GridArea?
    @Published var background: CGImage?
    var images = [UUID: CGImage]()
    var added = Set<UUID>()
    let aspect = wallpaperCanvas.width / wallpaperCanvas.height
    let gridID = UUID()
    @Published var past = [EditorState]()
    @Published var future = [EditorState]()
    var initial: EditorState?
    var startBounds: CGRect?
    var layers: [ArtLayer] { ArtLayer.ordered(pictures, texts) }
    var nextDepth: Int { (layers.last?.depth ?? 0) + 1 }
    func bringForward(_ id: UUID) {
        let depth = nextDepth
        if let i = pictures.firstIndex(where: { $0.id == id }) { pictures[i].depth = depth }
        else if let i = texts.firstIndex(where: { $0.id == id }) { texts[i].depth = depth }
    }
    func prepare(_ store: Store) {
        area = store.state.area
        texts = store.state.texts ?? []
        pictures = store.state.pictures ?? []
        redraw(store.state)
        for item in pictures {
            if let image = try? item.load(in: store.directory) { images[item.id] = image }
        }
        selected = gridID
    }
    func redraw(_ state: Weeks) {
        var preview = state
        preview.area = area
        do { background = try gridImage(preview, width: 1280, height: 720, directory: nil) }
        catch { self.error = error.localizedDescription }
    }
    func addText(background: Ink) {
        var item = WallText()
        if background.r * 0.21 + background.g * 0.72 + background.b * 0.07 < 0.5 {
            item.ink = Ink(0.95, 0.95, 0.95)
        }
        item.depth = nextDepth
        texts.append(item)
        selected = item.id
    }
    func add() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        edit { addFiles(panel.urls) }
    }
    func addFiles(_ urls: [URL]) {
        error = nil
        var failed = [String]()
        for file in urls {
            let image: CGImage
            do { image = try Photo.decode(file) }
            catch { failed.append("«" + file.lastPathComponent + "»: " + error.localizedDescription); continue }
            let offset = Double(pictures.count % 7) * 0.035
            var item = GoalPicture(x: 0.22 + offset, y: 0.41 + offset)
            item.depth = nextDepth
            images[item.id] = image
            added.insert(item.id)
            pictures.append(item)
            selected = item.id
        }
        if let first = failed.first { error = failed.count == 1 ? first : tr("Не загружено: ", "Failed to load: ") + String(failed.count) + ". " + first }
    }
    func save(_ store: Store) -> Bool {
        do {
            try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
            for item in pictures where added.contains(item.id) {
                guard let image = images[item.id],
                      let dest = CGImageDestinationCreateWithURL(item.file(in: store.directory) as CFURL,
                        UTType.png.identifier as CFString, 1, nil) else { throw Failure(tr("Не удалось сохранить картинку.", "Could not save the image.")) }
                CGImageDestinationAddImage(dest, image, nil)
                guard CGImageDestinationFinalize(dest) else { throw Failure(tr("Не удалось записать картинку.", "Could not write the image.")) }
            }
            let old = store.state.pictures ?? []
            store.change { $0.pictures = pictures; $0.texts = texts; $0.area = area }
            if store.problem == nil {
                let current = Set(pictures.map(\.id))
                for item in old where !current.contains(item.id) { try? FileManager.default.removeItem(at: item.file(in: store.directory)) }
            }
            if let message = store.problem { self.error = message; return false }
            return true
        } catch { self.error = error.localizedDescription; return false }
    }
}

struct WallpaperEditor: View {
    @ObservedObject var store: Store
    @ObservedObject var draft: LayoutDraft
    let close: () -> Void
    let toggleFullScreen: () -> Void

    func control(_ label: String, _ key: WritableKeyPath<GridArea, Double>) -> some View {
        let binding = Binding<Double>(get: { (draft.area ?? GridArea())[keyPath:key] }, set: { value in
            draft.edit {
                var a = draft.area ?? GridArea()
                a.automatic = nil
                a[keyPath:key] = value
                draft.area = a
            }
        })
        return HStack {
            Text(label)
            Slider(value:binding, in:0.1...1, step:0.01, onEditingChanged:draft.sliding).accessibilityLabel(label)
            Text(binding.wrappedValue.formatted(.percent.precision(.fractionLength(0)))).monospacedDigit().frame(width:48)
        }
    }

    func move(_ id: UUID, _ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance:0,coordinateSpace:.named("wallpaper")).onChanged { drag in
            draft.move(id,drag.translation,size)
        }.onEnded { _ in draft.finish() }
    }

    func handles(_ box: CGRect, _ size: CGSize) -> some View {
        ZStack(alignment:.topLeading) {
            Rectangle().strokeBorder(Color.accentColor,lineWidth:1.5)
                .frame(width:box.width,height:box.height).position(x:box.midX,y:box.midY)
                .allowsHitTesting(false)
            ForEach(0..<4,id: \.self) { i in
                let x = i % 2 == 0 ? box.minX : box.maxX
                let y = i < 2 ? box.minY : box.maxY
                Circle().fill(.white).overlay(Circle().strokeBorder(Color.accentColor,lineWidth:2))
                    .frame(width:12,height:12).shadow(radius:1)
                    .frame(width:22,height:22).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:1,coordinateSpace:.named("wallpaper")).onChanged { drag in
                        draft.resize(i,drag.translation,size)
                    }.onEnded { _ in draft.finish() })
                    .position(x:min(size.width-6,max(6,x)),y:min(size.height-6,max(6,y)))
                    .accessibilityLabel(tr("Изменить размер", "Resize"))
            }
        }.frame(width:size.width,height:size.height,alignment:.topLeading)
    }

    func canvas(_ size: CGSize) -> some View {
        ZStack(alignment:.topLeading) {
            if let bg = draft.background {
                Image(decorative:bg, scale:1).resizable().frame(width:size.width,height:size.height)
                    .onTapGesture { draft.selected = draft.gridID }
            }
            let box = (draft.area ?? GridArea()).rect(size)
            Color.clear.frame(width:box.width,height:box.height).contentShape(Rectangle())
                .gesture(move(draft.gridID,size)).position(x:box.midX,y:box.midY)
            ForEach(draft.layers) { layer in
                switch layer {
                case .picture(let item):
                if let image = draft.images[item.id] {
                    let rect = item.rect(size: size, image: image, flipped: true)
                    let rotated = item.turns.isMultiple(of: 2) ? rect.size : CGSize(width: rect.height, height: rect.width)
                    Canvas { graphics, bounds in
                        graphics.withCGContext { ctx in
                            ctx.translateBy(x: 0, y: bounds.height)
                            ctx.scaleBy(x: 1, y: -1)
                            item.draw(image, in: ctx, center: CGPoint(x: bounds.width / 2, y: bounds.height / 2),
                                      unrotated: rect.size)
                        }
                    }
                        .frame(width: rotated.width, height: rotated.height)
                        .contentShape(Rectangle())
                        .gesture(move(item.id,size))
                        .position(x: rect.midX, y: rect.midY)
                }
                case .text(let item):
                let layout = item.layout(on: size)
                Canvas { graphics, bounds in
                    graphics.withCGContext { ctx in
                        ctx.translateBy(x: 0, y: bounds.height)
                        ctx.scaleBy(x: 1, y: -1)
                        layout.draw(ctx, center: CGPoint(x: bounds.width / 2, y: bounds.height / 2))
                    }
                }
                .frame(width: layout.size.width, height: layout.size.height)
                .contentShape(Rectangle())
                        .gesture(move(item.id,size))
                        .position(x: size.width * item.x, y: size.height * item.y)
                }
            }
            if let rect = draft.bounds(size) { handles(rect,size) }
        }.frame(width:size.width,height:size.height,alignment:.topLeading)
         .clipped().coordinateSpace(name:"wallpaper")
    }

    var objectMenu: some View {
        HStack {
            Picker(tr("Объект", "Object"),selection:$draft.selected) {
                Text(tr("Поле сетки", "Grid area")).tag(Optional(draft.gridID))
                ForEach(draft.texts) { item in
                    Text(tr("Текст · ", "Text · ") + String(item.value.prefix(28))).lineLimit(1).tag(Optional(item.id))
                }
                ForEach(Array(draft.pictures.enumerated()),id: \.element.id) { i,p in
                    Text(draft.pictureLabel(i,p)).tag(Optional(p.id))
                }
            }
            if draft.selected == draft.gridID {
                Button(tr("По центру", "Center")) { draft.edit {
                    draft.area?.horizontal = 0.5
                    draft.area?.vertical = 0.5
                }}.disabled(draft.area == nil)
                Button(tr("Вернуть по умолчанию", "Reset to default")) { draft.edit { draft.area = nil } }.disabled(draft.area == nil)
            } else {
                Button(tr("На передний план", "Bring to front")) {
                    if let id = draft.selected { draft.edit { draft.bringForward(id) } }
                }.disabled(draft.selected == draft.layers.last?.id)
                Button(tr("Убрать", "Remove")) { draft.edit {
                    let id = draft.selected
                    draft.selected = draft.gridID
                    draft.pictures.removeAll { $0.id == id }
                    draft.texts.removeAll { $0.id == id }
                }}
            }
        }
    }
    func pictureOptions(_ p: GoalPicture) -> some View {
        let value = Binding<GoalPicture>(get:{ draft.pictures.first { $0.id == p.id } ?? p },set:{ new in
            guard let i = draft.pictures.firstIndex(where:{ $0.id == p.id }) else { return }
            draft.edit { draft.pictures[i] = new }
        })
        return HStack {
            Text(tr("Размер", "Size"))
            Slider(value:value.scale,in:0.03...1.5,onEditingChanged:draft.sliding)
            Picker(tr("Поворот", "Rotation"),selection:Binding(get:{value.wrappedValue.turns},set:{ value.wrappedValue.quarterTurns = $0 })) {
                ForEach(0..<4) { turn in Text("\(turn * 90)°").tag(turn) }
            }.fixedSize()
        }
    }
    @ViewBuilder var options: some View {
        if draft.selected == draft.gridID {
            HStack { control(tr("Ширина", "Width"),\.width); control(tr("Высота", "Height"),\.height) }
            gridSummary
        } else if let p = draft.pictures.first(where:{ $0.id == draft.selected }) {
            pictureOptions(p).id(p.id)
        } else if let t = draft.texts.first(where:{ $0.id == draft.selected }) {
            TextOptions(item:Binding(get:{ draft.texts.first { $0.id == t.id } ?? t },set:{ new in
                guard let i = draft.texts.firstIndex(where:{ $0.id == t.id }) else { return }
                draft.edit { draft.texts[i] = new }
            }), sliding:draft.sliding).id(t.id)
        }
    }
    var gridSummary: some View {
        let a = draft.area ?? GridArea()
        let c = draft.area == nil || a.automatic == true ? store.state.columns : a.columns(for:store.state.count)
        let r = (store.state.count+c-1)/c
        let box = a.rect(wallpaperCanvas)
        return HStack {
            Text(tr("Сетка \(c) × \(r)", "Grid \(c) × \(r)")).foregroundStyle(.secondary)
            if min(box.width/CGFloat(c),box.height/CGFloat(r)) < 6 { Text(tr("Мелкие клетки", "Small cells")).foregroundStyle(.orange) }
        }.font(.caption)
    }
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Button { draft.undo() } label: { Label(tr("Назад", "Undo"),systemImage:"arrow.uturn.backward") }
                    .disabled(draft.past.isEmpty).help(tr("Отменить действие (⌘Z)", "Undo (⌘Z)"))
                Button { draft.redo() } label: { Label(tr("Повторить", "Redo"),systemImage:"arrow.uturn.forward") }
                    .disabled(draft.future.isEmpty).help(tr("Повторить действие (⇧⌘Z)", "Redo (⇧⌘Z)"))
                Spacer()
                Button(tr("Добавить текст", "Add text")) { draft.edit { draft.addText(background:store.state.background) } }
                Button(tr("Добавить картинки…", "Add images…")) { draft.add() }
                Button(action:toggleFullScreen) { Image(systemName:"arrow.up.left.and.arrow.down.right") }.help(tr("На весь экран", "Full screen"))
            }
            objectMenu
            GeometryReader { geo in
                let width = max(1,min(geo.size.width-16,(geo.size.height-16)*draft.aspect))
                canvas(CGSize(width:width,height:width/draft.aspect)).frame(maxWidth:.infinity,maxHeight:.infinity)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            VStack { options }.frame(height:116,alignment:.center)
            if draft.pictures.contains(where:{ draft.images[$0.id] == nil }) {
                Text(tr("Недоступные картинки пропущены. Их можно убрать через список объектов.", "Unavailable images were skipped. Remove them from the object list.")).font(.caption).foregroundStyle(.orange)
            }
            if let error = draft.error { Text(error).foregroundStyle(.red) }
            HStack {
                Text(tr("Тяните за угол для изменения размера, за объект — для перемещения.", "Drag a corner to resize or drag the object to move it.")).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(tr("Отмена", "Cancel"),action:close)
                Button(tr("Сохранить", "Save")) { if draft.save(store) { close() } }.keyboardShortcut(.defaultAction)
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .onChange(of:draft.area) { _,_ in draft.redraw(store.state) }
    }
}
private struct TextOptions: View {
    @Binding var item: WallText
    let sliding: (Bool) -> Void
    private static let fonts = NSFontManager.shared.availableFonts.sorted()
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextEditor(text: $item.value).font(.body).frame(height: 48)
                .border(Color.secondary.opacity(0.4)).accessibilityLabel(tr("Текст на обоях", "Wallpaper text"))
            HStack {
                Picker(tr("Шрифт", "Font"), selection: $item.font) {
                    ForEach(Self.fonts, id: \.self) { name in Text(name).tag(name) }
                }
                ColorPicker(tr("Цвет", "Color"), selection: Binding(get: { item.ink.color }, set: {
                    if let ink = Ink($0) { item.ink = ink }
                }), supportsOpacity: false)
            }
            HStack {
                Text(tr("Размер", "Size"))
                Slider(value: $item.points, in: 6...200, step: 1, onEditingChanged: sliding)
                Text(String(Int(item.points))).monospacedDigit().frame(width: 32)
            }
        }
    }
}
