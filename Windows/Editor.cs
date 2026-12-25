namespace Weeks;

sealed class Editor:Window {
    public State Current {get; private set;}
    readonly Artwork art;
    readonly Surface view=new();
    readonly ComboBox objects=new(){DropDownStyle=ComboBoxStyle.DropDownList,Width=220};
    readonly FlowLayoutPanel tools=Row(DockStyle.Bottom);
    readonly Button back,forward;
    readonly List<(string json,int index)> past=[],future=[];
    int selected;
    bool updating;
    Layer Item=>Current.Layers[selected-1];
    (string json,int index)? start;
    PointF mouse;
    int corner;
    RectangleF box;
    State? original;
    public Editor(State state,Artwork images){
        Current=state;art=images;Text=Lang.T("Оформление обоев", "Wallpaper editor");KeyPreview=true;
        var top=Row();var bottom=Row(DockStyle.Bottom);
        back=ActionButton(Lang.T("Назад", "Undo"),()=>Restore(past,future));
        forward=ActionButton(Lang.T("Повторить", "Redo"),()=>Restore(future,past));
        objects.SelectedIndexChanged+=(_,_)=>{
            if(updating || objects.SelectedIndex<0)return;
            Finish();selected=objects.SelectedIndex;RefreshTools();
        };
        top.Controls.AddRange([back,forward,Caption(Lang.T("Объект", "Object")),objects,
            ActionButton(Lang.T("Добавить текст", "Add text"),()=>Edit(()=>{Current.Layers.Add(new Layer());selected=Current.Layers.Count;})),
            ActionButton(Lang.T("Добавить картинки…", "Add images…"),Import)]);
        bottom.Controls.AddRange([ActionButton(Lang.T("Сохранить", "Save"),()=>{
            try {art.Persist(Current);DialogResult=DialogResult.OK;}catch(Exception e){MessageBox.Show(e.Message);}
        }), ActionButton(Lang.T("Отмена", "Cancel"),()=>DialogResult=DialogResult.Cancel),
            Caption(Lang.T("Тяните за угол для изменения размера. Ctrl+Z и Ctrl+Y отменяют и повторяют действия.", "Drag a corner to resize. Use Ctrl+Z to undo and Ctrl+Y to redo."))]);
        Controls.AddRange([view,tools,bottom,top]);
        view.Paint+=(_,e)=>art.Draw(e.Graphics,Current,view.Width,view.Height,selected);
        view.MouseDown+=Down;view.MouseMove+=Drag;
        view.MouseUp+=(_,_)=>EndDrag();
        view.MouseCaptureChanged+=(_,_)=>{ if(!view.Capture)EndDrag(); };
        RefreshTools();
    }
    void Begin()=>start??=(Current.Encode(),selected);
    void Finish(){
        if(start is not {} saved)return;
        start=null;
        if(saved.json==Current.Encode())return;
        past.Add(saved);if(past.Count>100)past.RemoveAt(0);
        future.Clear();back.Enabled=true;forward.Enabled=false;
    }
    void Edit(Action change){Finish();Begin();change();Finish();RefreshTools();}
    void Restore(List<(string json,int index)> from,List<(string json,int index)> to) {
        Finish();if(from.Count==0)return;
        to.Add((Current.Encode(),selected));
        var s=from[^1];from.RemoveAt(from.Count-1);Current=State.Decode(s.json);selected=s.index;RefreshTools();
    }
    protected override bool ProcessCmdKey(ref Message msg, Keys key){
        if(key==(Keys.Control|Keys.Z)){Restore(past,future);return true;}
        if(key==(Keys.Control|Keys.Y)||key==(Keys.Control|Keys.Shift|Keys.Z)){Restore(future,past);return true;}
        return base.ProcessCmdKey(ref msg,key);
    }
    void Import(){
        using var picker=new OpenFileDialog{Multiselect=true,Filter=Lang.T("Картинки|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.tiff;*.tif", "Images|*.jpg;*.jpeg;*.png;*.gif;*.bmp;*.tiff;*.tif")};
        if(picker.ShowDialog(this)!=DialogResult.OK)return;
        Edit(()=>{
            foreach(var path in picker.FileNames)try {
                var image=art.Import(path);
                image.X+=Current.Layers.Count%7*70;
                Current.Layers.Add(image);selected=Current.Layers.Count;
            }catch(Exception){MessageBox.Show(Lang.T("Не удалось открыть «", "Could not open “")+Path.GetFileName(path)+Lang.T("». Попробуйте JPEG или PNG.", "”. Try JPEG or PNG."));}
        });
    }
    void Slider(string name,int min,int max,float value,Action<int> change){
        var label=Caption(name+" "+(int)Math.Round(value));
        var bar=new TrackBar{Minimum=min,Maximum=max,TickStyle=TickStyle.None,Value=Math.Clamp((int)Math.Round(value),min,max),Width=160,Height=34,AutoSize=false};
        bar.MouseDown+=(_,_)=>Begin();
        bar.ValueChanged+=(_,_)=>{
            if(updating)return;
            Begin();change(bar.Value);label.Text=name+" "+bar.Value;view.Invalidate();
            if(Control.MouseButtons==MouseButtons.None)Finish();
        };
        bar.MouseUp+=(_,_)=>Finish();
        tools.Controls.AddRange([label,bar]);
    }
    void RefreshTools(){
        updating=true;
        back.Enabled=past.Count!=0;forward.Enabled=future.Count!=0;
        objects.Items.Clear();objects.Items.Add(Lang.T("Поле сетки", "Grid area"));
        foreach(var l in Current.Layers)objects.Items.Add(l.File==null?Lang.T("Текст · ", "Text · ")+l.Text.ReplaceLineEndings(" "):
            Lang.T("Картинка ", "Image ")+objects.Items.Count+(art.Missing(l)?Lang.T(" (недоступна)", " (unavailable)"):""));
        objects.SelectedIndex=selected;
        tools.SuspendLayout();
        while(tools.Controls.Count>0)tools.Controls[0].Dispose();
        if(selected==0){
            Slider(Lang.T("Ширина %", "Width %"),10,100,Current.Width/25.6f,n=>{Current.Automatic=false;Current.Width=n*25.6f;Current.Fit();});
            Slider(Lang.T("Высота %", "Height %"),10,100,Current.Height/14.4f,n=>{Current.Automatic=false;Current.Height=n*14.4f;Current.Fit();});
            tools.Controls.Add(ActionButton(Lang.T("По центру", "Center"),()=>Edit(()=>{Current.X=1280;Current.Y=720;})));
            tools.Controls.Add(ActionButton(Lang.T("Вернуть по умолчанию", "Reset to default"),()=>Edit(()=>{
                Current.X=1280;Current.Y=720;Current.Width=1587.2f;Current.Height=806.4f;Current.Automatic=true;
            })));
        } else {
            var item=Item;
            if(item.File==null){
                var text=new TextBox{Multiline=true,Width=230,Height=56,Text=item.Text};
                text.TextChanged+=(_,_)=>{ if(!updating){Begin();item.Text=text.Text;view.Invalidate();back.Enabled=true;} };
                text.Leave+=(_,_)=>{if(!updating){Finish();updating=true;objects.Items[selected]=Lang.T("Текст · ", "Text · ")+item.Text.ReplaceLineEndings(" ");updating=false;}};
                tools.Controls.Add(text);
                Slider(Lang.T("Размер", "Size"),6,200,item.Size,n=>item.Size=n);
                tools.Controls.Add(ActionButton(Lang.T("Шрифт", "Font"),()=>{
                    using var font=new Font(item.Face,item.Size);
                    using var dlg=new FontDialog{Font=font,ShowColor=true,Color=Color.FromArgb(item.Ink),MinSize=6,MaxSize=200};
                    if(dlg.ShowDialog(this)==DialogResult.OK)Edit(()=>{item.Face=dlg.Font.Name;item.Size=dlg.Font.Size;item.Ink=dlg.Color.ToArgb();});
                }));
                tools.Controls.Add(ActionButton(Lang.T("Цвет", "Color"),()=>Choose(item.Ink,c=>Edit(()=>item.Ink=c))));
            } else {
                Slider(Lang.T("Размер %", "Size %"),3,150,item.Size/14.4f,n=>item.Size=n*14.4f);
                tools.Controls.Add(ActionButton(Lang.T("Повернуть 90°", "Rotate 90°"),()=>Edit(()=>item.Rotation=(item.Rotation+1)%4)));
            }
            tools.Controls.Add(ActionButton(Lang.T("На передний план", "Bring to front"),()=>Edit(()=>{
                Current.Layers.Remove(item);Current.Layers.Add(item);selected=Current.Layers.Count;
            })));
            tools.Controls.Add(ActionButton(Lang.T("Убрать", "Remove"),()=>Edit(()=>{Current.Layers.Remove(item);selected=0;})));
        }
        tools.ResumeLayout(true);updating=false;view.Invalidate();
    }
    float Zoom=>Artwork.Zoom(view.Width,view.Height);
    PointF Design(MouseEventArgs e)=>new((e.X-view.Width/2f)/Zoom+1280,(e.Y-view.Height/2f)/Zoom+720);
    void Down(object? sender,MouseEventArgs e){
        if(e.Button!=MouseButtons.Left)return;
        Finish();mouse=Design(e);corner=-1;
        box=art.Box(Current,selected);
        for(int i=0;i<4;i++){
            var p=Artwork.Corner(box,i);
            if(Math.Abs(p.X-mouse.X)*Zoom<11 && Math.Abs(p.Y-mouse.Y)*Zoom<11){corner=i;break;}
        }
        if(corner<0){
            int i=Current.Layers.Count;
            while(i>0 && !art.Box(Current,i).Contains(mouse))i--;
            selected=i;box=art.Box(Current,i);
            if(!box.Contains(mouse)){RefreshTools();return;}
        }
        Begin();original=State.Decode(Current.Encode());view.Capture=true;view.Invalidate();
    }
    void EndDrag(){
        if(original==null)return;
        original=null;view.Capture=false;Finish();RefreshTools();
    }
    void Drag(object? sender,MouseEventArgs e){
        if(original==null || e.Button!=MouseButtons.Left)return;
        var pt=Design(e);float dx=pt.X-mouse.X,dy=pt.Y-mouse.Y;
        if(corner<0){
            if(selected==0){Current.X=original.X+dx;Current.Y=original.Y+dy;Current.Fit();}
            else {var l=original.Layers[selected-1];Item.X=Math.Clamp(l.X+dx,0,2560);Item.Y=Math.Clamp(l.Y+dy,0,1440);}
        } else {
            var fixedPoint=Artwork.Corner(box,3-corner);
            float sx=corner%2==0?-1:1,sy=corner<2?-1:1;
            float w=box.Width+sx*dx,h=box.Height+sy*dy;
            if(selected==0){
                Current.Automatic=false;
                Current.Width=Math.Min(sx<0?fixedPoint.X:2560-fixedPoint.X,Math.Max(256,w));
                Current.Height=Math.Min(sy<0?fixedPoint.Y:1440-fixedPoint.Y,Math.Max(144,h));
                Current.X=fixedPoint.X+sx*Current.Width/2;Current.Y=fixedPoint.Y+sy*Current.Height/2;Current.Fit();
            }else{
                float factor=(w*box.Width+h*box.Height)/(box.Width*box.Width+box.Height*box.Height);
                float next=original.Layers[selected-1].Size*factor;
                Item.Size=Item.File==null?Math.Clamp(MathF.Round(next),6,200):Math.Clamp(next,43.2f,2160);
                var b=art.Box(Current,selected);
                Item.X=Math.Clamp(fixedPoint.X+sx*b.Width/2,0,2560);Item.Y=Math.Clamp(fixedPoint.Y+sy*b.Height/2,0,1440);
            }
        }
        view.Invalidate();
    }
}
