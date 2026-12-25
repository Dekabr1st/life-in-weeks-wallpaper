import AppKit
import SwiftUI

struct EditorState: Equatable {
    var area: GridArea?
    var pictures: [GoalPicture]
    var texts: [WallText]
    var selected: UUID?
}

@MainActor final class EditorWindow: NSWindow {
    weak var draft: LayoutDraft?
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command,.control,.option,.shift])
        let base = flags.subtracting(.shift)
        if let draft, event.keyCode == 6, base == .command || base == .control {
            if flags.contains(.shift) { draft.redo() } else { draft.undo() }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

extension LayoutDraft {
    var snapshot: EditorState {
        EditorState(area: area, pictures: pictures, texts: texts, selected: selected)
    }
    func restore(_ s: EditorState) {
        area = s.area
        pictures = s.pictures
        texts = s.texts
        selected = s.selected
        error = nil
    }
    func begin() {
        if initial == nil { initial = snapshot }
    }
    func finish() {
        guard let old = initial else { return }
        initial = nil
        var now = snapshot
        now.selected = old.selected
        guard old != now else { return }
        past.append(old)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
    }
    func edit(_ body: () -> Void) {
        let single = initial == nil
        begin()
        body()
        if single { finish() }
    }
    func sliding(_ active: Bool) { if active { begin() } else { finish() } }
    func undo() {
        finish()
        guard let s = past.popLast() else { return }
        future.append(snapshot)
        restore(s)
    }
    func redo() {
        finish()
        guard let s = future.popLast() else { return }
        past.append(snapshot)
        restore(s)
    }
    func bounds(_ size: CGSize) -> CGRect? {
        if selected == gridID { return (area ?? GridArea()).rect(size) }
        if let p = pictures.first(where: { $0.id == selected }), let image = images[p.id] {
            let r = p.rect(size: size, image: image, flipped: true)
            if p.turns.isMultiple(of: 2) { return r }
            return CGRect(x:r.midX-r.height/2, y:r.midY-r.width/2, width:r.height, height:r.width)
        }
        if let t = texts.first(where: { $0.id == selected }) {
            let b = t.layout(on:size).size
            return CGRect(x:t.x*size.width-b.width/2, y:t.y*size.height-b.height/2, width:b.width, height:b.height)
        }
        return nil
    }
    func move(_ id: UUID, _ delta: CGSize, _ size: CGSize) {
        selected = id
        begin()
        guard let start = initial, size.width > 0, size.height > 0 else { return }
        let dx = delta.width/size.width, dy = delta.height/size.height
        if id == gridID {
            var a = start.area ?? GridArea()
            if start.area == nil { a.automatic = true }
            if a.width < 1 { a.horizontal = min(1,max(0,a.horizontal + dx/(1-a.width))) }
            if a.height < 1 { a.vertical = min(1,max(0,a.vertical + dy/(1-a.height))) }
            if dx != 0 || dy != 0 { area = a }
        } else if let i = start.pictures.firstIndex(where: { $0.id == id }) {
            var p = start.pictures[i]
            p.x = min(1,max(0,p.x+dx)); p.y = min(1,max(0,p.y+dy))
            pictures[i] = p
        } else if let i = start.texts.firstIndex(where: { $0.id == id }) {
            var t = start.texts[i]
            t.x = min(1,max(0,t.x+dx)); t.y = min(1,max(0,t.y+dy))
            texts[i] = t
        }
    }
    func resize(_ corner: Int, _ delta: CGSize, _ size: CGSize) {
        if initial == nil { startBounds = bounds(size); begin() }
        guard let start = initial, let r = startBounds, size.width > 0, size.height > 0 else { return }
        let sx: CGFloat = corner % 2 == 0 ? -1 : 1
        let sy: CGFloat = corner < 2 ? -1 : 1
        let x = sx < 0 ? r.maxX : r.minX, y = sy < 0 ? r.maxY : r.minY
        let w = r.width + sx*delta.width, h = r.height + sy*delta.height
        if start.selected == gridID {
            let width = min(sx < 0 ? x : size.width-x, max(size.width*0.1,w))
            let height = min(sy < 0 ? y : size.height-y, max(size.height*0.1,h))
            let left = sx < 0 ? x-width : x, top = sy < 0 ? y-height : y
            let u = size.width-width > 0.0001 ? left/(size.width-width) : 0.5
            let v = size.height-height > 0.0001 ? top/(size.height-height) : 0.5
            area = GridArea(width:width/size.width,height:height/size.height,horizontal:min(1,max(0,u)),vertical:min(1,max(0,v)))
            return
        }
        let factor = (w*r.width+h*r.height)/max(0.0001,r.width*r.width+r.height*r.height)
        func center(_ b: CGSize) -> CGPoint {
            CGPoint(x:min(1,max(0,(x+sx*b.width/2)/size.width)),y:min(1,max(0,(y+sy*b.height/2)/size.height)))
        }
        if let i = start.pictures.firstIndex(where: { $0.id == start.selected }) {
            var p = start.pictures[i]
            let scale = min(1.5,max(0.03,p.scale*factor))
            let point = center(CGSize(width:r.width*scale/p.scale,height:r.height*scale/p.scale))
            p.scale = scale; p.x = point.x; p.y = point.y
            pictures[i] = p
        } else if let i = start.texts.firstIndex(where: { $0.id == start.selected }) {
            var t = start.texts[i]
            t.points = min(200,max(6,(t.points*factor).rounded()))
            let point = center(t.layout(on:size).size)
            t.x = point.x; t.y = point.y
            texts[i] = t
        }
    }
}
