using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
namespace Weeks;

sealed class Artwork : IDisposable {
    readonly Dictionary<Guid,Bitmap> images = [];
    public void Dispose() { foreach(var b in images.Values) b.Dispose(); }
    public void Load(State s) {
        foreach(var l in s.Layers.Where(l=>l.File!=null && !images.ContainsKey(l.Id))) {
            try {
                using var src=new Bitmap(Path.Combine(Desktop.Folder,l.File!));
                images[l.Id]=new Bitmap(src);
            } catch(Exception ex) when (ex is IOException or ArgumentException or OutOfMemoryException or UnauthorizedAccessException) { }
        }
    }
    public Layer Import(string path) {
        using var img=Image.FromFile(path);
        if(img.PropertyIdList.Contains(0x112) && img.GetPropertyItem(0x112)?.Value is { Length: >0 } v)
            img.RotateFlip(v[0] switch { 2=>RotateFlipType.RotateNoneFlipX,3=>RotateFlipType.Rotate180FlipNone,
                4=>RotateFlipType.RotateNoneFlipY,5=>RotateFlipType.Rotate90FlipX,6=>RotateFlipType.Rotate90FlipNone,
                7=>RotateFlipType.Rotate270FlipX,8=>RotateFlipType.Rotate270FlipNone,_=>RotateFlipType.RotateNoneFlipNone });
        float scale=Math.Min(1,4096f/Math.Max(img.Width,img.Height));
        var l=new Layer{X=640,Y=620,Size=390};
        l.File=$"{l.Id:N}.png";
        images[l.Id]=new Bitmap(img,Math.Max(1,(int)(img.Width*scale)),Math.Max(1,(int)(img.Height*scale)));
        return l;
    }
    public bool Missing(Layer l) => l.File!=null && !images.ContainsKey(l.Id);
    public void Persist(State s) {
        Directory.CreateDirectory(Desktop.Folder);
        foreach(var l in s.Layers) if(l.File!=null && images.TryGetValue(l.Id,out var b)) {
            string path=Path.Combine(Desktop.Folder,l.File);
            if(!File.Exists(path)) { b.Save(path+".tmp",ImageFormat.Png); File.Move(path+".tmp",path); }
        }
    }
    static Font Typeface(Layer l) => new(l.Face,l.Size*1.6f,FontStyle.Regular,GraphicsUnit.Pixel);
    public RectangleF Box(State s,int index) {
        if(index==0) return new(s.X-s.Width/2,s.Y-s.Height/2,s.Width,s.Height);
        var l=s.Layers[index-1];
        float w=100,h=100;
        if(l.File==null) {
            using var font=Typeface(l);
            using var pixel=new Bitmap(1,1);
            using var g=Graphics.FromImage(pixel);
            SizeF b=g.MeasureString(l.Text.Length==0?" ":l.Text,font);
            w=b.Width+4; h=b.Height+4;
        } else if(images.TryGetValue(l.Id,out var image)) {
            float k=l.Size/Math.Max(image.Width,image.Height); w=image.Width*k;h=image.Height*k;
            if(l.Rotation%2!=0) (w,h)=(h,w);
        }
        return new(l.X-w/2,l.Y-h/2,w,h);
    }
    public static PointF Corner(RectangleF r,int k) => new(k%2==0?r.Left:r.Right,k<2?r.Top:r.Bottom);
    public static float Zoom(int width,int height) => Math.Max(.001f,Math.Min(width/2560f,height/1440f));
    public void Draw(Graphics g,State s,int width,int height,int selected) {
        var original=g.Save();
        float z=Zoom(width,height);
        g.Clear(Color.FromArgb(s.Colors[0]));
        g.TranslateTransform((width-2560*z)/2,(height-1440*z)/2);
        g.ScaleTransform(z,z);
        g.SetClip(new Rectangle(0,0,2560,1440));
        int cols=s.Columns(),rows=(s.Count+cols-1)/cols;
        float pitch=Math.Min(s.Width/cols,s.Height/rows);
        if(s.Automatic) pitch=MathF.Floor(Math.Min(pitch,165.6f));
        float side=s.Automatic?MathF.Floor(pitch*.82f):pitch*.82f;
        using var empty=new SolidBrush(Color.FromArgb(s.Colors[1]));
        using var filled=new SolidBrush(Color.FromArgb(s.Colors[2]));
        for(int i=0;i<s.Count;i++) g.FillRectangle(s.Marks.Contains(i)?filled:empty,
            s.X+(i%cols-(cols-1)/2f)*pitch-side/2,s.Y+(i/cols-(rows-1)/2f)*pitch-side/2,side,side);
        g.InterpolationMode=InterpolationMode.HighQualityBicubic;
        for(int i=0;i<s.Layers.Count;i++) {
            var l=s.Layers[i]; var r=Box(s,i+1);
            if(l.File==null) {
                using var f=Typeface(l);
                using var ink=new SolidBrush(Color.FromArgb(l.Ink));
                using var format=new StringFormat{Alignment=StringAlignment.Center,LineAlignment=StringAlignment.Center,FormatFlags=StringFormatFlags.NoWrap};
                g.DrawString(l.Text,f,ink,r,format);
            } else if(images.TryGetValue(l.Id,out var b)) {
                var old=g.Save(); g.TranslateTransform(l.X,l.Y);g.RotateTransform(90*l.Rotation);
                float k=l.Size/Math.Max(b.Width,b.Height);
                g.DrawImage(b,-b.Width*k/2,-b.Height*k/2,b.Width*k,b.Height*k);g.Restore(old);
            }
        }
        if(selected>=0) {
            g.ResetClip();
            var r=Box(s,selected);
            using var pen=new Pen(Color.RoyalBlue,2/z);
            g.DrawRectangle(pen,r.X,r.Y,r.Width,r.Height);
            for(int i=0;i<4;i++) {
                var p=Corner(r,i);
                g.FillEllipse(Brushes.White,p.X-6/z,p.Y-6/z,12/z,12/z);
                g.DrawEllipse(pen,p.X-6/z,p.Y-6/z,12/z,12/z);
            }
        }
        g.Restore(original);
    }
}
