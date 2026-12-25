using System.Drawing.Imaging;
namespace Weeks;

static class Program {
    [STAThread] static int Main(string[] args) {
        ApplicationConfiguration.Initialize();
        if(args.Contains("--self-test")) return UiCheck.Run();
        string languagePath=Path.Combine(Desktop.Folder,"language.txt");
        try { if(File.Exists(languagePath)) Lang.Choice=File.ReadAllText(languagePath); }
        catch(IOException) {} catch(UnauthorizedAccessException) {}
        using var guard=new Mutex(true,@"Local\WeeksWallpaper",out bool first);
        if(!first){ MessageBox.Show(Lang.T("«Недели» уже открыты. Проверьте значок в области уведомлений.", "Weeks is already running. Check the system tray.")); return 0; }
        try {
            var s=File.Exists(Desktop.Settings)?State.Decode(File.ReadAllText(Desktop.Settings)):new State();
            while(true){
                using var board=new Board(s);
                Application.Run(board);
                if(!board.SwitchingLanguage) break;
            }
            return 0;
        } catch(Exception e) { MessageBox.Show(e.Message,Lang.T("Недели", "Weeks"));return 1; }
    }
}

sealed class Surface:Panel {
    internal void TestDrag(Point start,Point end) {
        OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,start.X,start.Y,0));
        OnMouseMove(new MouseEventArgs(MouseButtons.Left,0,end.X,end.Y,0));
        OnMouseUp(new MouseEventArgs(MouseButtons.Left,1,end.X,end.Y,0));
    }
    public Surface(){ DoubleBuffered=true;ResizeRedraw=true;Dock=DockStyle.Fill; }
}
class Window:Form {
    protected static Button ActionButton(string name,Action action) {
        var b=new Button{Text=name,AutoSize=true,AutoSizeMode=AutoSizeMode.GrowAndShrink,Padding=new Padding(5,2,5,2)};
        b.Click+=(_,_)=>action();return b;
    }
    protected static FlowLayoutPanel Row(DockStyle side=DockStyle.Top) => new(){
        AutoSize=true,Dock=side,WrapContents=true,Padding=new Padding(4)};
    protected static Label Caption(string name) => new(){Text=name,AutoSize=true,Margin=new Padding(6,9,3,3)};
    protected static void Choose(int initial,Action<int> set) {
        using var dlg=new ColorDialog{Color=Color.FromArgb(initial),FullOpen=true};
        if(dlg.ShowDialog()==DialogResult.OK) set(dlg.Color.ToArgb());
    }
    protected Window() {
        Font=new Font("Segoe UI",10);StartPosition=FormStartPosition.CenterScreen;
        AutoScaleMode=AutoScaleMode.Dpi;MinimumSize=new Size(780,560);ClientSize=new Size(1020,760);
    }
}
sealed class Board:Window {
    State state;
    readonly Surface board=new();
    readonly NumericUpDown count=new(){Minimum=1,Maximum=10000,Width=85};
    readonly NumericUpDown marked=new(){Minimum=0,Maximum=10000,Width=85};
    readonly Label summary=Caption("");
    readonly Label info=new(){AutoSize=true,ForeColor=Color.Firebrick,Dock=DockStyle.Bottom};
    readonly Button apply;
    readonly Artwork art=new();
    readonly NotifyIcon tray=new(){Icon=SystemIcons.Application,Text=Lang.T("Недели", "Weeks"),Visible=true};
    readonly System.Windows.Forms.Timer clock=new(){Interval=60000};
    readonly FlowLayoutPanel baseline=Row(DockStyle.Bottom);
    readonly ComboBox unit=new(){DropDownStyle=ComboBoxStyle.DropDownList,Width=120};
    readonly NumericUpDown elapsed=new(){Name="Elapsed",Minimum=0,Maximum=10000,Width=80};
    readonly DateTimePicker date=new(){Format=DateTimePickerFormat.Short,MaxDate=DateTime.Today,Width=145};
    readonly Button catchUp,adjust,cancel;
    readonly Period[] units=[Period.Day,Period.Week,Period.Month,Period.Year];
    internal bool SwitchingLanguage {get; private set;}
    public Board(State s) {
        state=s;Text=Lang.T("Недели · 1.12 · Windows · предварительная версия", "Weeks · 1.12 · Windows preview");
        art.Load(s);
        var options=Row();var buttons=Row(DockStyle.Bottom);var stats=Row(DockStyle.Bottom);
        var all=new CheckBox{Text=Lang.T("Все экраны", "All displays"),Checked=s.All,AutoSize=true,Margin=new Padding(8,9,4,0)};
        all.CheckedChanged+=(_,_)=>{state.All=all.Checked;Commit();};
        unit.Items.AddRange([Lang.T("Дни", "Days"),Lang.T("Недели", "Weeks"),Lang.T("Месяцы", "Months"),Lang.T("Годы", "Years")]);
        unit.SelectedIndex=Array.IndexOf(units,s.Unit);
        unit.SelectedIndexChanged+=(_,_)=>{state.Select(units[unit.SelectedIndex]);Setup();Commit();};
        options.Controls.AddRange([Caption(Lang.T("Период", "Unit")),unit,Caption(Lang.T("Цель", "Goal")),count,ActionButton(Lang.T("Изменить", "Update"),()=>{state.Resize((int)count.Value);Commit();}),
            Caption(Lang.T("Закрашено", "Marked")),marked,ActionButton(Lang.T("Применить", "Apply"),()=>{state.SetMarks((int)marked.Value);Commit();}),
            ActionButton(Lang.T("Отметить следующую", "Mark next"),()=>{if(state.Marks.Count<state.Count){state.SetMarks(state.Marks.Count+1);Commit();}})]);
        catchUp=ActionButton(Lang.T("Закрасить", "Mark"),()=>{
            state.SetMarks(state.Marks.Count+state.Due(DateTime.Today));Commit();
        });
        adjust=ActionButton(Lang.T("Изменить отсчёт", "Edit baseline"),()=>{Setup();baseline.Visible=true;Summary();});
        cancel=ActionButton(Lang.T("Отмена", "Cancel"),()=>{baseline.Visible=false;Summary();});
        stats.Controls.AddRange([summary,catchUp,adjust]);
        baseline.Controls.AddRange([Caption(Lang.T("Прошло", "Elapsed")),elapsed,Caption(Lang.T("на дату", "as of")),date,
            ActionButton(Lang.T("Задать отсчёт", "Set baseline"),()=>{state.Start(date.Value,(int)elapsed.Value);baseline.Visible=false;Commit();}),cancel]);
        foreach(var (name,index) in new[]{(Lang.T("Фон", "Background"),0),(Lang.T("Пустые", "Empty"),1),(Lang.T("Отметки", "Marked"),2)})
            buttons.Controls.Add(ActionButton(name,()=>Choose(state.Colors[index],c=>{state.Colors[index]=c;Commit();})));
        apply=ActionButton(Lang.T("Установить обои", "Set wallpaper"),()=>{state.Enabled=true;Commit();});
        buttons.Controls.AddRange([all,ActionButton(Lang.T("Оформление…", "Customize…"),Edit),apply,ActionButton(Lang.T("Выйти", "Quit"),()=>Application.Exit())]);
        var language=new ComboBox{Name="Language",DropDownStyle=ComboBoxStyle.DropDownList,Width=115};
        string[] choices=["auto","en","ru"];
        language.Items.AddRange([Lang.T("Авто","Auto"),"English","Русский"]);
        language.SelectedIndex=Math.Max(0,Array.IndexOf(choices,Lang.Choice));
        language.SelectionChangeCommitted+=(_,_)=>{
            string choice=choices[language.SelectedIndex];
            if(choice==Lang.Choice)return;
            try {
                Directory.CreateDirectory(Desktop.Folder);
                File.WriteAllText(Path.Combine(Desktop.Folder,"language.txt"),choice);
            } catch(Exception ex){ info.Text=ex.Message; return; }
            Lang.Choice=choice;
            SwitchingLanguage=true;
            BeginInvoke(new Action(Close));
        };
        buttons.Controls.AddRange([Caption("Language / Язык"),language]);
        Controls.AddRange([board,info,baseline,stats,buttons,options]);
        board.Paint+=(_,e)=>PaintGrid(e.Graphics);
        board.MouseClick+=(_,e)=>{
            var (c,p,x,y)=Geometry();
            if(e.Button!=MouseButtons.Left || e.X<x || e.Y<y || p<=0)return;
            int col=(int)((e.X-x)/p),row=(int)((e.Y-y)/p),i=row*c+col;
            if(col<c && i<state.Count){state.Toggle(i);Commit();}
        };
        tray.ContextMenuStrip=new ContextMenuStrip();
        tray.ContextMenuStrip.Items.Add(Lang.T("Открыть", "Open"),null,(_,_)=>Open());
        tray.ContextMenuStrip.Items.Add(Lang.T("Выйти", "Quit"),null,(_,_)=>Application.Exit());
        tray.DoubleClick+=(_,_)=>Open();
        FormClosing+=(_,e)=>{if(!SwitchingLanguage && e.CloseReason==CloseReason.UserClosing){e.Cancel=true;Hide();}};
        Disposed+=(_,_)=>{tray.Dispose();art.Dispose();clock.Dispose();};
        clock.Tick+=(_,_)=>Summary();clock.Start();Setup();Sync();
        Activated+=(_,_)=>Summary();
    }
    void Setup(){
        elapsed.Maximum=state.Count;
        elapsed.Value=Math.Min(state.Count,state.Elapsed(DateTime.Today));
        date.MaxDate=DateTime.Today;date.Value=DateTime.Today;
        baseline.Visible=state.Anchor==null;

    }
    void Open(){Show();WindowState=FormWindowState.Normal;Activate();}
    void Summary(){
        string last=state.Last?.ToString("g")??Lang.T("нет", "never");
        var today=DateTime.Today;
        date.MaxDate=today;
        int n=state.Due(today);
        string rule=state.Unit switch { Period.Day=>Lang.T("в полночь", "at midnight"),Period.Month=>Lang.T("1-го числа", "on the first of each month"),Period.Year=>Lang.T("1 января", "on January 1"),_=>Lang.T("по понедельникам", "on Mondays") };
        summary.Text=Lang.T($"Последняя отметка — {last}   ·   ", $"Last marked — {last}   ·   ")+(state.Anchor==null?Lang.T("Задайте отсчёт", "Set a baseline"):Lang.T($"Прошло: {state.Elapsed(today)}   ·   К отметке: {n}", $"Elapsed: {state.Elapsed(today)}   ·   To mark: {n}"))+Lang.T($"   ·   Обновление {rule}", $"   ·   Updates {rule}");
        catchUp.Text=Lang.T($"Закрасить ещё {n}", $"Mark another {n}");
        catchUp.Visible=n>0 && !baseline.Visible;
        adjust.Visible=state.Anchor!=null && !baseline.Visible;
        cancel.Visible=state.Anchor!=null;
    }
    void Sync(){
        count.Value=state.Count;marked.Maximum=state.Count;marked.Value=state.Marks.Count;
        elapsed.Maximum=state.Count;
        if(state.Anchor!=null)baseline.Visible=false;
        apply.Text=state.Enabled?Lang.T("Обновить обои", "Update wallpaper"):Lang.T("Установить обои", "Set wallpaper");
        Summary();board.Invalidate();
    }
    void Commit(){
        Sync();
        try { Desktop.Save(state); if(state.Enabled) Desktop.Apply(state,art);info.Text=""; }
        catch(Exception ex){ info.Text=Lang.T("Не удалось сохранить настройки или применить обои. ", "Could not save settings or apply wallpaper. ")+ex.Message; }
    }
    void Edit(){
        using var draft=new Artwork();draft.Load(state);
        using var editor=new Editor(State.Decode(state.Encode()),draft);
        if(editor.ShowDialog(this)!=DialogResult.OK)return;
        state=editor.Current;art.Load(state);Commit();
    }
    (int,float,float,float) Geometry(){
        int c=state.Columns(),r=(state.Count+c-1)/c;
        float p=Math.Max(.01f,Math.Min((board.Width-24f)/c,(board.Height-24f)/r));
        return(c,p,(board.Width-c*p)/2,(board.Height-r*p)/2);
    }
    void PaintGrid(Graphics g){
        var(c,p,x,y)=Geometry();
        g.Clear(Color.FromArgb(state.Colors[0]));
        using var filled=new SolidBrush(Color.FromArgb(state.Colors[2]));
        using var empty=new SolidBrush(Color.FromArgb(state.Colors[1]));
        for(int i=0;i<state.Count;i++)g.FillRectangle(state.Marks.Contains(i)?filled:empty,x+(i%c+.09f)*p,y+(i/c+.09f)*p,.82f*p,.82f*p);
    }
}
