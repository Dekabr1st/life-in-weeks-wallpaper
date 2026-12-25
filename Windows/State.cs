using System.Text.Json;

namespace Weeks;

public sealed class Layer {
    public Guid Id { get; set; } = Guid.NewGuid();
    public string? File { get; set; }
    public string Text { get; set; } = Lang.T("Твой текст", "Your text");
    public string Face { get; set; } = "Georgia";
    public int Ink { get; set; } = unchecked((int)0xff303030);
    public float X { get; set; } = 1280;
    public float Y { get; set; } = 1100;
    public float Size { get; set; } = 30;
    public int Rotation { get; set; }
}

public enum Period { Week, Day, Month, Year }
public record ProgressRecord(int Count,HashSet<int> Marks,DateTime? Last,DateTime? Anchor,int StartCount);
public sealed class State {
    public Period Unit {get;set;} = Period.Week;
    public Dictionary<Period,ProgressRecord> History {get;set;} = [];
    public void Select(Period next) {
        if(next==Unit)return;
        History[Unit]=new(Count,Marks,Last,Anchor,StartCount);
        if(!History.Remove(next,out var r))
            r=new(next switch { Period.Day=>30,Period.Year=>80,_=>12 },[],null,null,0);
        Unit=next;Marks=r.Marks;Last=r.Last;Anchor=r.Anchor;StartCount=r.StartCount;
        Resize(r.Count);
    }

    public int Count { get; set; } = 12;
    public HashSet<int> Marks { get; set; } = [];
    public DateTime? Last { get; set; }
    public DateTime? Anchor { get; set; }
    public int StartCount { get; set; }
    public bool Enabled { get; set; }
    public bool All { get; set; }
    public int[] Colors { get; set; } = [unchecked((int)0xfff0f0e8), unchecked((int)0xffc7ccbf), unchecked((int)0xff4d6e5e)];
    public float X { get; set; } = 1280;
    public float Y { get; set; } = 720;
    public float Width { get; set; } = 1587.2f;
    public float Height { get; set; } = 806.4f;
    public bool Automatic { get; set; } = true;
    public List<Layer> Layers { get; set; } = [];
    public string Encode() => JsonSerializer.Serialize(this);
    public static State Decode(string json) {
        State s = JsonSerializer.Deserialize<State>(json) ?? throw new InvalidDataException();
        if (!Enum.IsDefined(s.Unit) || s.History==null || s.History.Values.Any(r=>r?.Marks==null) || s.Count is < 1 or > 10000 || s.Marks == null || s.Colors?.Length != 3 ||
            s.Layers == null || s.Width is < 255 or > 2561 || s.Height is < 143 or > 1441 ||
            s.Layers.Any(l => l == null || l.Size <= 0 || l.Size > 2200 ||
                (l.File != null && l.File != $"{l.Id:N}.png"))) throw new InvalidDataException(Lang.T("Проверьте файл настроек.", "Check your settings file."));
        s.Resize(s.Count);
        return s;
    }
    public void Resize(int n) { Count = Math.Clamp(n,1,10000); Marks.RemoveWhere(i => i<0 || i>=Count); }
    public void Start(DateTime day,int? elapsed=null) { Anchor=day.Date; StartCount=Math.Clamp(elapsed??Marks.Count,0,10000); }
    public void SetMarks(int n) {
        int goal = Math.Clamp(n,0,Count);
        bool adding = goal > Marks.Count;
        for(int i=0;i<Count && Marks.Count<goal;i++) Marks.Add(i);
        for(int i=Count-1;i>=0 && Marks.Count>goal;i--) Marks.Remove(i);
        if(adding) Record();
    }
    void Record() { Last = DateTime.Now; if(Anchor == null) Start(DateTime.Today); }
    public void Toggle(int i) { if(i>=0 && i<Count && !Marks.Remove(i)) { Marks.Add(i); Record(); } }
    public int Elapsed(DateTime day) {
        if(Anchor is not DateTime start)return 0;
        static DateTime Monday(DateTime d) => d.Date.AddDays(-(((int)d.DayOfWeek+6)%7));
        int delta=Unit switch {
            Period.Day => (day.Date-start.Date).Days,
            Period.Month => (day.Year-start.Year)*12+day.Month-start.Month,
            Period.Year => day.Year-start.Year,
            _ => (Monday(day)-Monday(start)).Days/7
        };
        return Math.Clamp(StartCount,0,10000)+Math.Max(0,delta);
    }
    public int Due(DateTime day) => Math.Max(0,Math.Min(Count,Elapsed(day))-Marks.Count);
    public int Columns() {
        if(Automatic) return Math.Min(Count,(int)Math.Ceiling(Math.Sqrt(Count*1.5)));
        int best=1; float pitch=0;
        for(int c=1;c<=Count && Width/c>=pitch;c++) {
            float p=Math.Min(Width/c,Height/((Count+c-1)/c));
            if(p>pitch) { pitch=p; best=c; }
        }
        return best;
    }
    public void Fit() {
        Width=Math.Clamp(Width,256,2560); Height=Math.Clamp(Height,144,1440);
        X=Math.Clamp(X,Width/2,2560-Width/2); Y=Math.Clamp(Y,Height/2,1440-Height/2);
    }
}

internal static class Lang {
    internal static string Choice = "auto";
    internal static bool Russian => Choice=="ru" || (Choice=="auto" &&
        System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName=="ru");
    internal static string T(string ru,string en) => Russian ? ru : en;
}
