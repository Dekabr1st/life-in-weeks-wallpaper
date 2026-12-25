import AppKit
import ImageIO
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let fm = FileManager.default
@MainActor func test() throws {
 let dir = root.appendingPathComponent(UUID().uuidString)
 try fm.createDirectory(at:dir,withIntermediateDirectories:true)
 defer {try? fm.removeItem(at:dir)}
 let file = dir.appendingPathComponent("weeks.json")
 // A new profile must leave the desktop alone until the user opts in.
 let fresh = dir.appendingPathComponent("fresh")
 var applied = 0
 let local = Store(directory:fresh,apply:{ _,_ in applied += 1 })
 local.toggle(0)
 local.change { $0.select(.day) }
 precondition(applied == 0 && !local.state.enabled)
 local.change { $0.enabled = true }
 precondition(applied == 1)
 let reopened = Store(directory:fresh,apply:{ _,_ in applied += 1 })
 precondition(applied == 1 && reopened.state.enabled)
 reopened.toggle(1)
 precondition(applied == 2)
 print("OK: no wallpaper changes before opt-in or on launch")
 let old = Data(#"{"count":12,"marked":[1],"background":{"r":1,"g":1,"b":1},"filled":{"r":0,"g":0,"b":0},"empty":{"r":0.5,"g":0.5,"b":0.5},"enabled":false}"#.utf8)
 let oldState = try JSONDecoder().decode(Weeks.self,from:old)
 precondition(oldState.area == nil)
 precondition(oldState.period == .week)
 let utc = TimeZone(secondsFromGMT:0)!
 let iso = ISO8601DateFormatter()
 let dates: [(Period,String,String,Int)] = [
    (.day,"2024-02-28","2024-03-01",2),(.week,"2023-12-31","2024-01-01",1),
    (.month,"2023-12-31","2024-02-01",2),(.month,"2024-01-31","2024-02-01",1),
    (.year,"2023-12-31","2024-01-01",1)]
 for (unit,a,b,n) in dates {
    var t = Weeks(); t.select(unit); t.resize(20); t.setMarkedCount(7)
    let start = iso.date(from:a+"T23:59:00Z")!, end = iso.date(from:b+"T00:00:00Z")!
    t.startTracking(on:start,elapsed:10)
    precondition(t.due(on:start,zone:utc)==3 && t.due(on:end,zone:utc)==3+n)
    t.setMarkedCount(10+n); precondition(t.due(on:end,zone:utc)==0)
    t.startTracking(on:start,elapsed:20); precondition(t.due(on:end,zone:utc)==20-t.marked.count)
 }
 var dst = Weeks();dst.select(.day)
 dst.startTracking(on:iso.date(from:"2024-03-10T05:00:00Z")!)
 precondition(dst.due(on:iso.date(from:"2024-03-11T04:00:00Z")!,zone:TimeZone(identifier:"America/New_York")!)==1)
 try old.write(to:file)
 let profile = Store(directory:dir,apply:{_,_ in})
 profile.change { $0.select(.day); $0.resize(365); $0.startTracking(on:Date(),elapsed:10) }
 profile.change { $0.setMarkedCount(7) }
 let saved = profile.state.lastMarkedAt
 profile.change { $0.select(.week) }
 precondition(profile.state.marked == [1] && profile.state.lastMarkedAt == nil && profile.state.count == 12)
 let loaded = Store(directory:dir,apply:{_,_ in})
 loaded.change { $0.select(.day) }
 precondition(loaded.state.count == 365 && loaded.state.due(on:Date()) == 3 && loaded.state.lastMarkedAt == saved)
 try fm.removeItem(at:file)
 print("OK: calendar boundaries, DST, legacy data, goal cap and progress per unit")
 var w = Weeks()
 w.resize(2000000); precondition(w.count == 10000)
 for n in [1,2,12,52,520,4160,10000] {
  w.resize(n)
  for size in [(0.1,1.0),(1.0,0.1),(0.62,0.56),(1,1)] {
   let a = GridArea(width:size.0,height:size.1,horizontal:1,vertical:0)
   w.area = a
   let c = a.columns(for:n), r = (n+c-1)/c
   let b = a.rect(wallpaperCanvas), pitch = min(b.width/CGFloat(c),b.height/CGFloat(r))
   precondition(pitch > 0 && c*r >= n && b.maxX <= 2560.01)
   _ = try gridImage(w,width:1280,height:720,directory:nil)
  }
 }
 print("28 layouts OK")
 let fixtures = dir.appendingPathComponent("fixtures")
 try fm.createDirectory(at: fixtures, withIntermediateDirectories: true)
 try drawGrid(Weeks(),width:300,height:500,to:fixtures.appendingPathComponent("portrait.png"))
 try Data("invalid".utf8).write(to:fixtures.appendingPathComponent("broken.jpg"))
 let draft = LayoutDraft()
 draft.prepare(Store(directory:dir,apply:{_,_ in}))
 let size = CGSize(width:1000,height:562.5)
 precondition(draft.selected == draft.gridID)
 for k in 0..<4 {
    let before = draft.bounds(size)!
    for n in 1...10 { draft.resize(k, CGSize(width:CGFloat(n),height:CGFloat(n)),size) }
    draft.finish()
    let after = draft.bounds(size)!
    precondition(abs((k%2==0 ? before.maxX-after.maxX : before.minX-after.minX))<0.001)
    precondition(abs((k<2 ? before.maxY-after.maxY : before.minY-after.minY))<0.001)
    precondition(draft.past.count == 1)
    draft.undo();precondition(draft.area == nil);draft.redo();precondition(draft.bounds(size)==after);draft.undo()
 }
 draft.move(draft.gridID,CGSize(width:50,height:25),size);draft.finish()
 precondition(draft.area?.automatic == true && draft.future.isEmpty)
 draft.edit { draft.area = nil }; draft.undo();precondition(draft.area != nil);draft.redo()
 draft.edit { draft.addText(background:Weeks().background) }
 let first = draft.snapshot
 draft.resize(3,CGSize(width:40,height:20),size);draft.finish()
 precondition(draft.texts[0].points > 30)
 draft.undo();precondition(draft.snapshot == first);draft.redo()
 draft.edit {draft.addFiles([fixtures.appendingPathComponent("portrait.png")])}
 draft.edit {draft.pictures[0].quarterTurns = 1}
 let orig = draft.bounds(size)!
 draft.resize(0,CGSize(width:-30,height:-40),size);draft.finish()
 let big = draft.bounds(size)!
 precondition(big.width>orig.width && abs(big.maxX-orig.maxX)<0.001 && abs(big.maxY-orig.maxY)<0.001)
 draft.undo();precondition(draft.bounds(size)==orig)
 draft.begin()
 for n in 1...20 {draft.edit { draft.pictures[0].scale = Double(n)/20 }}
 draft.finish();draft.undo();precondition(draft.bounds(size)==orig)
 draft.edit {draft.pictures.removeAll();draft.selected = draft.gridID}
 draft.undo();precondition(draft.bounds(size)==orig)
 print("corners, grid movement, reset, rotate, resize, text, history, grouped slider OK")
 let files = try fm.contentsOfDirectory(at:fixtures,includingPropertiesForKeys:nil)
 let out = dir.appendingPathComponent("out.png")
 let render: (Weeks,URL)throws->Void = { state,folder in try drawGrid(state,width:1280,height:720,to:out) }
 try render(Weeks(),dir)
 let blank = try Data(contentsOf:out)
 for url in files {
  try autoreleasepool {
   try JSONEncoder().encode(Weeks()).write(to:file)
   let s = Store(directory:dir,apply:render)
   s.change{$0.enabled = true}
   let d = LayoutDraft();d.prepare(s);d.addFiles([url])
   if d.pictures.isEmpty {precondition(d.error != nil);print("REJECT",url.lastPathComponent);return}
   precondition(d.save(s))
   let png = try Data(contentsOf:out)
   precondition(png != blank)
   print("OK",url.lastPathComponent)
  }
 }
 var sample = Weeks();sample.enabled = true;sample.pictures = [GoalPicture(x:0.1,y:0.2)]
 try JSONEncoder().encode(sample).write(to:file)
 let s = Store(directory:dir,apply:render)
 let d = LayoutDraft(); d.prepare(s)
 d.addFiles(["broken.jpg","portrait.png"].map{fixtures.appendingPathComponent($0)})
 precondition(d.error != nil && d.images.count == 1)
 d.area = GridArea(width:0.4,height:0.8,horizontal:1,vertical:0)
 precondition(d.save(s))
 let reload = Store(directory:dir,apply:render)
 let dd = LayoutDraft(); dd.prepare(reload)
 precondition(dd.images.count == 1 && dd.area == d.area)
 reload.toggle(0);let date = reload.state.lastMarkedAt;reload.toggle(0)
 precondition(date != nil && reload.state.lastMarkedAt == date)
 reload.change{$0.setMarkedCount(8)}
 precondition(reload.state.marked.count == 8)
 try Data("broken".utf8).write(to:file)
 let damaged = Store(directory:dir,apply:render);damaged.toggle(0);damaged.commit()
 let bytes = try Data(contentsOf:file);precondition(bytes == Data("broken".utf8))
 print("mixed files, missing photo, persistence, tracking, read protection OK")
}
try MainActor.assumeIsolated {try test()}

Language.choice = "en"
precondition(Period.allCases.map(\.title) == ["Days", "Weeks", "Months", "Years"])
Language.choice = "ru"
precondition(Period.allCases.map(\.title) == ["Дни", "Недели", "Месяцы", "Годы"])
print("OK: English and Russian period labels")
