namespace Weeks;

// Run only on a Windows desktop. No screenshots of the desktop or existing user data.
static class UiCheck {
    static IEnumerable<Control> Children(Control c) {
        foreach(Control child in c.Controls) {
            yield return child;
            foreach(var d in Children(child)) yield return d;
        }
    }
    static void Check(bool success,string what) {
        if(!success)throw new InvalidOperationException(what);
    }
    static void Click(Form window,string caption) {
        var b=Children(window).OfType<Button>().Single(b=>b.Text==caption);
        Check(b.Enabled && b.Visible,caption);
        b.PerformClick();Application.DoEvents();
    }
    static Surface ShowWindow(Form f) {
        f.Show();Application.DoEvents();f.Refresh();
        var canvas=Children(f).OfType<Surface>().Single();
        Check(canvas.Width>150 && canvas.Height>120 && canvas.Visible,"Canvas size");
        using var bmp=new Bitmap(f.ClientSize.Width,f.ClientSize.Height);
        canvas.DrawToBitmap(bmp,canvas.Bounds);
        return canvas;
    }
    static void Exercise(){
        var s=new State();
        using(var board=new Board(s)){
            ShowWindow(board);
            Click(board,Lang.T("Отметить следующую", "Mark next"));
            Check(s.Marks.SetEquals([0]) && File.Exists(Desktop.Settings),"Mark and save");
            Check(State.Decode(File.ReadAllText(Desktop.Settings)).Marks.Count==1,"Reload");
            var unit=Children(board).OfType<ComboBox>().Single(c=>c.Name!="Language");
            unit.SelectedIndex=0;
            Check(s.Unit==Period.Day && s.Marks.Count==0,"Switch to days");
            var elapsed=Children(board).OfType<NumericUpDown>().Single(x=>x.Name=="Elapsed");
            elapsed.Value=10;Click(board,Lang.T("Задать отсчёт", "Set baseline"));
            Click(board,Lang.T("Закрасить ещё 10", "Mark another 10"));
            Check(s.Marks.Count==10 && s.Due(DateTime.Today)==0,"Catch up");
            unit.SelectedIndex=1;
            Check(s.Unit==Period.Week && s.Marks.SetEquals([0]),"Restore weekly progress");
        }
        using var art=new Artwork();
        using var editor=new Editor(s,art);
        var view=ShowWindow(editor);
        float zoom=Artwork.Zoom(view.Width,view.Height);
        var box=art.Box(editor.Current,0);
        var point=new Point((int)(view.Width/2f+(box.Right-1280)*zoom),(int)(view.Height/2f+(box.Bottom-720)*zoom));
        view.TestDrag(point,new Point(point.X-25,point.Y-20));
        Check(!editor.Current.Automatic && editor.Current.Width<box.Width,"Resize");
        Click(editor,Lang.T("Назад", "Undo"));Check(editor.Current.Automatic,"Undo");
        Click(editor,Lang.T("Повторить", "Redo"));Check(!editor.Current.Automatic,"Redo");
        Click(editor,Lang.T("Вернуть по умолчанию", "Reset to default"));Check(editor.Current.Automatic,"Reset");
        Click(editor,Lang.T("Добавить текст", "Add text"));
        var text=Children(editor).OfType<TextBox>().Single();
        text.Text="Sample / Недели";
        Check(editor.Current.Layers.Single().Text==text.Text,"Text");
        Click(editor,Lang.T("Убрать", "Remove"));Check(editor.Current.Layers.Count==0,"Remove");
        Click(editor,Lang.T("Назад", "Undo"));Check(editor.Current.Layers.Count==1,"Restore");
        string path=Path.Combine(Desktop.TestFolder!,"sample.png");
        using(var image=new Bitmap(24,16)){
            using(var g=Graphics.FromImage(image))g.Clear(Color.Magenta);
            image.Save(path,System.Drawing.Imaging.ImageFormat.Png);
        }
        var photo=art.Import(path);
        editor.Current.Layers.Add(photo);
        using var result=new Bitmap(1280,720);
        using(var g=Graphics.FromImage(result))art.Draw(g,editor.Current,1280,720,-1);
        Check(result.GetPixel(320,310).ToArgb()==Color.Magenta.ToArgb(),"Photo render");
        Click(editor,Lang.T("Сохранить", "Save"));
        Check(File.Exists(Path.Combine(Desktop.TestFolder!,photo.File!)),"Persist image");
    }
    internal static int Run(){
        Application.SetUnhandledExceptionMode(UnhandledExceptionMode.ThrowException);
        var temp=Directory.CreateTempSubdirectory("WeeksTest-");
        Desktop.TestFolder=temp.FullName;
        try { Lang.Choice="en"; Exercise(); Lang.Choice="ru"; Exercise();return 0; }
        catch(Exception ex){Console.Error.WriteLine(ex.GetType().Name);return 1;}
        finally {temp.Delete(true);}
    }
}
