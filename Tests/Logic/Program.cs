using Weeks;
static void Check(bool ok) { if(!ok) throw new Exception("Test failed"); }
var state = new State();
state.Toggle(6);
Check(state.Last.HasValue);
var last=state.Last;
state.Toggle(6);
Check(state.Last==last && state.Marks.Count==0);
state.SetMarks(4);
state.Start(new DateTime(2026,12,27));
Check(state.Due(new DateTime(2026,12,28))==1);
Check(state.Due(new DateTime(2027,1,4))==2);
state.SetMarks(6);
Check(state.Due(new DateTime(2027,1,4))==0);
state.Resize(2);
Check(state.Marks.SetEquals([0,1]));
state.Resize(2_000_000);
Check(state.Count==10000);
state.Layers.Add(new Layer{Text="Привет"});
var restored=State.Decode(state.Encode());
Check(restored.Layers[0].Text=="Привет" && restored.Count==state.Count && restored.Last==state.Last);
state.Automatic=false;
foreach(int n in new[]{1,2,12,52,520,4160,10000})
foreach(var (w,h) in new[]{(256,1440),(2560,144),(1587,806),(2560,1440)}) {
    state.Resize(n);state.Width=w;state.Height=h;state.Fit();
    int c=state.Columns();
    float Pitch(int cols)=>Math.Min(state.Width/cols,state.Height/((n+cols-1)/cols));
    Check(Pitch(c)==Enumerable.Range(1,n).Max(Pitch));
}
try {State.Decode("{");throw new Exception("Bad JSON accepted");}catch(System.Text.Json.JsonException){}
Console.WriteLine("OK: marks, dates, limits, saved state, 28 layouts and invalid JSON");
var periods=State.Decode("""{"Count":52,"Marks":[1,5]}""");
Check(periods.Unit==Period.Week);
foreach(var (unit,start,end,expected) in new[]{
    (Period.Day,new DateTime(2024,2,28,23,59,0),new DateTime(2024,3,1),2),
    (Period.Week,new DateTime(2023,12,31),new DateTime(2024,1,1),1),
    (Period.Month,new DateTime(2023,12,31),new DateTime(2024,2,1),2),
    (Period.Month,new DateTime(2024,1,31),new DateTime(2024,2,1),1),
    (Period.Year,new DateTime(2023,12,31),new DateTime(2024,1,1),1)}) {
    var tracker=new State();tracker.Select(unit);tracker.Resize(20);tracker.SetMarks(7);tracker.Start(start,10);
    Check(tracker.Due(start)==3 && tracker.Due(end)==3+expected);
    tracker.SetMarks(10+expected);Check(tracker.Due(end)==0);
    tracker.Start(start,20);Check(tracker.Due(end)==20-tracker.Marks.Count);
}
periods.Select(Period.Day);periods.Resize(365);periods.Start(DateTime.Today,10);periods.SetMarks(7);
var stamp=periods.Last;
periods.Select(Period.Week);Check(periods.Count==52 && periods.Marks.SetEquals([1,5]) && periods.Last==null);
periods=State.Decode(periods.Encode());periods.Select(Period.Day);
Check(periods.Count==365 && periods.Due(DateTime.Today)==3 && periods.Last==stamp);
Console.WriteLine("OK: four calendar units, migration, independent progress, goal cap");
Lang.Choice="en";
var caption=new Layer();
Check(caption.Text=="Your text");
Lang.Choice="ru";
Check(new Layer().Text=="Твой текст" && caption.Text=="Your text");
Console.WriteLine("OK: interface language leaves existing captions alone");
