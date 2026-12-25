import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

struct Ink: Codable, Equatable {
    var r, g, b: Double
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }
    var cg: CGColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1).cgColor }
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    init?(_ color: Color) {
        guard let c = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        self.init(c.redComponent, c.greenComponent, c.blueComponent)
    }
}

struct GridArea: Codable, Equatable {
    var width = 0.62, height = 0.56
    var horizontal = 0.5, vertical = 0.5
    var automatic: Bool?
    func rect(_ size: CGSize) -> CGRect {
        let w = size.width * min(1, max(0.1, width))
        let h = size.height * min(1, max(0.1, height))
        return CGRect(x: (size.width-w)*min(1,max(0,horizontal)),
                      y: (size.height-h)*min(1,max(0,vertical)), width: w, height: h)
    }
    func columns(for count: Int) -> Int {
        let box = rect(wallpaperCanvas)
        // The largest possible square pitch occurs at a row or column boundary.
        var best = 1, pitch = 0.0
        for c in 1...count {
            let r = (count+c-1)/c
            let candidate = min(box.width/CGFloat(c), box.height/CGFloat(r))
            if candidate > pitch { best = c; pitch = candidate }
            if box.width/CGFloat(c) < pitch { break }
        }
        return best
    }
}

enum Period: String, Codable, CaseIterable {
    case day, week, month, year
    var title: String {
        switch self { case .day: return tr("Дни", "Days"); case .week: return tr("Недели", "Weeks"); case .month: return tr("Месяцы", "Months"); case .year: return tr("Годы", "Years") }
    }
    var boundary: String {
        switch self { case .day: return tr("каждую полночь", "at midnight"); case .week: return tr("по понедельникам", "on Mondays"); case .month: return tr("1-го числа", "on the first of each month"); case .year: return tr("1 января", "on January 1") }
    }
    var defaultGoal: Int { switch self { case .day: return 30; case .year: return 80; default: return 12 } }
}

struct ProgressRecord: Codable {
    var count: Int
    var marked: Set<Int> = []
    var lastMarkedAt: Date?
    var calendarAnchor: Date?
    var anchorCount: Int?
}

struct Weeks: Codable {
    var unit: Period?
    var period: Period { unit ?? .week }
    var history: [String: ProgressRecord]?
    mutating func select(_ target: Period) {
        guard target != period else { return }
        var records = history ?? [:]
        records[period.rawValue] = ProgressRecord(count: count, marked: marked, lastMarkedAt: lastMarkedAt,
                                                   calendarAnchor: calendarAnchor, anchorCount: anchorCount)
        let next = records.removeValue(forKey: target.rawValue) ?? ProgressRecord(count: target.defaultGoal)
        history = records
        unit = target
        marked = next.marked
        resize(next.count)
        lastMarkedAt = next.lastMarkedAt
        calendarAnchor = next.calendarAnchor
        anchorCount = next.anchorCount
    }

    var area: GridArea?
    var autoGrid: Bool { area == nil || area?.automatic == true }
    var boardColumns: Int { autoGrid ? columns : (area?.columns(for: count) ?? columns) }
    static let limits = 1...10000
    var count = 12
    var marked = Set<Int>()
    var background = Ink(0.94, 0.94, 0.91)
    var empty = Ink(0.78, 0.80, 0.75)
    var filled = Ink(0.30, 0.43, 0.37)
    var allScreens: Bool? // Older saved settings target the primary display.
    var texts: [WallText]?
    var pictures: [GoalPicture]?
    var lastMarkedAt: Date?
    var calendarAnchor: Date?
    var anchorCount: Int?
    var enabled = false

    mutating func startTracking(on date: Date, elapsed: Int? = nil) {
        calendarAnchor = date
        anchorCount = (elapsed ?? marked.count).clamped(to: 0...Self.limits.upperBound)
    }

    func elapsed(on date: Date, zone: TimeZone = .current) -> Int? {
        guard let anchor = calendarAnchor, let base = anchorCount else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        cal.firstWeekday = 2
        let component: Calendar.Component
        switch period {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        case .year: component = .year
        }
        guard let start = cal.dateInterval(of: component, for: anchor)?.start,
              let end = cal.dateInterval(of: component, for: date)?.start else { return nil }
        let delta: Int
        switch period {
        case .week: delta = (cal.dateComponents([.day], from: start, to: end).day ?? 0) / 7
        case .day: delta = cal.dateComponents([.day], from: start, to: end).day ?? 0
        case .month: delta = cal.dateComponents([.month], from: start, to: end).month ?? 0
        case .year: delta = cal.dateComponents([.year], from: start, to: end).year ?? 0
        }
        return base.clamped(to: 0...Self.limits.upperBound) + max(0,delta)
    }
    func due(on date: Date, zone: TimeZone = .current) -> Int? {
        elapsed(on: date, zone: zone).map { max(0,min(count,$0)-marked.count) }
    }

    mutating func setMarkedCount(_ value: Int) {
        let target = value.clamped(to: 0...count)
        if target > marked.count {
            for i in 0..<count where !marked.contains(i) {
                marked.insert(i)
                if marked.count == target { break }
            }
        } else {
            for i in marked.sorted(by: >).prefix(marked.count - target) { marked.remove(i) }
        }
    }
    var columns: Int { Int(ceil(sqrt(Double(count) * 1.5))).clamped(to: 1...count) }
    var rows: Int { (count + columns - 1) / columns }
    mutating func markFirst(_ number: Int) {
        marked.formUnion(0..<number.clamped(to: 0...count))
    }
    mutating func resize(_ n: Int) {
        count = n.clamped(to: Self.limits)
        marked = marked.filter { (0..<count).contains($0) }
    }
}

extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int { Swift.min(Swift.max(self, range.lowerBound), range.upperBound) }
}

struct Failure: LocalizedError {
    var errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

// Shared 16:9 canvas for layout and export.
let wallpaperCanvas = CGSize(width: 2560, height: 1440)

func gridImage(_ w: Weeks, width: Int, height: Int, directory: URL?) throws -> CGImage {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                              bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw Failure(tr("Не удалось создать изображение.", "Could not create the image.")) }
    let target = CGSize(width: width, height: height)
    ctx.setFillColor(w.background.cg)
    ctx.fill(CGRect(origin: .zero, size: target))
    let size = wallpaperCanvas
    let scale = min(target.width / size.width, target.height / size.height)
    ctx.translateBy(x: (target.width - size.width * scale) / 2,
                    y: (target.height - size.height * scale) / 2)
    ctx.scaleBy(x: scale, y: scale)
    ctx.clip(to: CGRect(origin: .zero, size: size))
    let box = (w.area ?? GridArea()).rect(size)
    let cols = w.boardColumns
    let rows = (w.count + cols - 1) / cols
    let fit = min(box.width / CGFloat(cols), box.height / CGFloat(rows))
    let pitch = w.autoGrid ? floor(min(fit, size.height * 0.115)) : fit
    let side = w.autoGrid ? max(1, floor(pitch * 0.82)) : pitch * 0.82
    let x = box.midX - (CGFloat(cols - 1) * pitch + side) / 2
    let y = size.height - box.midY + (CGFloat(rows - 1) * pitch + side) / 2
    let left = w.autoGrid ? floor(x) : x
    let top = w.autoGrid ? floor(y) : y
    for i in 0..<w.count {
        ctx.setFillColor((w.marked.contains(i) ? w.filled : w.empty).cg)
        ctx.fill(CGRect(x: left + CGFloat(i % cols) * pitch,
                        y: top - CGFloat(i / cols) * pitch - side, width: side, height: side))
    }
    if let directory {
        ctx.interpolationQuality = .high
        for layer in ArtLayer.ordered(w.pictures ?? [], w.texts ?? []) {
            switch layer {
            case .picture(let picture):
                guard let image = try? picture.load(in: directory) else { continue }
                let rect = picture.rect(size: size, image: image, flipped: false)
                picture.draw(image, in: ctx, center: CGPoint(x: rect.midX, y: rect.midY), unrotated: rect.size)
            case .text(let item):
                item.layout(on: size).draw(ctx, center: CGPoint(x: size.width * item.x, y: size.height * (1 - item.y)))
            }
        }
    }
    guard let image = ctx.makeImage() else { throw Failure(tr("Не удалось создать изображение.", "Could not create the image.")) }
    return image
}

func drawGrid(_ w: Weeks, width: Int, height: Int, to file: URL) throws {
    let image = try gridImage(w, width: width, height: height, directory: file.deletingLastPathComponent())
    guard let dest = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw Failure(tr("Не удалось создать PNG.", "Could not create the PNG.")) }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw Failure(tr("Не удалось записать PNG.", "Could not write the PNG.")) }
}

@MainActor
func updateDesktop(_ state: Weeks, directory: URL) throws {
    let screens = NSScreen.screens
    guard !screens.isEmpty else { throw Failure(tr("Экран недоступен.", "Display unavailable.")) }
    var errors = [String]()
    for screen in screens.prefix(state.allScreens == true ? screens.count : 1) {
        do { try updateScreen(state, directory: directory, screen: screen) }
        catch { errors.append(screen.localizedName + " — " + error.localizedDescription) }
    }
    if !errors.isEmpty { throw Failure(errors.joined(separator: "\n")) }
}

@MainActor
private func updateScreen(_ state: Weeks, directory: URL, screen: NSScreen) throws {
    let prefix = "grid-" + String(screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 ?? 0) + "-"
    let file = directory.appendingPathComponent(prefix + UUID().uuidString + ".png")
    // macOS can keep earlier wallpaper URLs in other Spaces.
    do {
        try drawGrid(state, width: Int(screen.frame.width * screen.backingScaleFactor),
                     height: Int(screen.frame.height * screen.backingScaleFactor), to: file)
        try NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [:])
    } catch {
        try? FileManager.default.removeItem(at: file)
        throw error
    }
}

@MainActor
final class Store: ObservableObject {
    @Published private(set) var state = Weeks()
    @Published var problem: String?
    let directory: URL
    private var stateFile: URL { directory.appendingPathComponent("weeks.json") }
    private let apply: (Weeks, URL) throws -> Void
    private(set) var unreadable = false
    init(directory: URL, apply: @escaping (Weeks, URL) throws -> Void) {
        self.directory = directory
        self.apply = apply
        reload()
    }
    private func reload() {
        if FileManager.default.fileExists(atPath: stateFile.path) {
            do {
                state = try JSONDecoder().decode(Weeks.self, from: Data(contentsOf: stateFile))
                state.resize(state.count)
                unreadable = false
                problem = nil
            } catch { unreadable = true; problem = tr("Не удалось прочитать настройки: ", "Could not read settings: ") + error.localizedDescription }
        }
    }
    func change(_ edit: (inout Weeks) -> Void) {
        guard !unreadable else { return }
        var next = state
        edit(&next)
        if next.period == state.period && !next.marked.isSubset(of: state.marked) {
            let now = Date()
            next.lastMarkedAt = now
            if next.calendarAnchor == nil { next.startTracking(on: now) }
        }
        state = next
        commit()
    }
    func toggle(_ i: Int) {
        guard (0..<state.count).contains(i) else { return }
        change { if !$0.marked.insert(i).inserted { $0.marked.remove(i) } }
    }
    func commit() {
        if unreadable { reload(); return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: stateFile, options: .atomic)
        } catch { problem = tr("Не удалось сохранить настройки: ", "Could not save settings: ") + error.localizedDescription; return }
        do {
            if state.enabled { try apply(state, directory) }
            problem = nil
        } catch { problem = tr("Настройки сохранены. Не удалось установить обои: ", "Settings saved. Could not set the wallpaper: ") + error.localizedDescription }
    }
}

enum Language {
    static var choice = UserDefaults.standard.string(forKey: "interfaceLanguage") ?? "auto"
    static var russian: Bool {
        choice == "ru" || (choice == "auto" && Locale.preferredLanguages.first?.prefix(2) == "ru")
    }
    static var locale: Locale { Locale(identifier: russian ? "ru_RU" : "en_US") }
}

func tr(_ ru: String, _ en: String) -> String { Language.russian ? ru : en }
