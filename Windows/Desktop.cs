using System.Runtime.InteropServices;
using System.Drawing.Imaging;
namespace Weeks;

[ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDesktopWallpaper {
    void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor,[MarshalAs(UnmanagedType.LPWStr)] string path);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint index);
    uint GetMonitorDevicePathCount();
    NativeRect GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitor);
}
[StructLayout(LayoutKind.Sequential)]
struct NativeRect { public int Left,Top,Right,Bottom; }

static class Desktop {
    internal static string? TestFolder { get; set; }
    internal static string Folder => TestFolder ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Weeks");
    internal static string Settings => Path.Combine(Folder,"weeks.json");
    internal static void Save(State s) {
        Directory.CreateDirectory(Folder);
        string tmp=Settings+".tmp";
        File.WriteAllText(tmp,s.Encode());
        File.Move(tmp,Settings,true);
    }
    internal static void Apply(State s, Artwork art) {
        if(TestFolder!=null) throw new InvalidOperationException("No wallpaper changes during a test.");
        var type=Type.GetTypeFromCLSID(new Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD"),true)!;
        var api=(IDesktopWallpaper)Activator.CreateInstance(type)!;
        try {
            int applied=0;
            uint count=api.GetMonitorDevicePathCount();
            for(uint i=0;i<count;i++) {
                string id=api.GetMonitorDevicePathAt(i);
                var r=api.GetMonitorRECT(id);
                int w=r.Right-r.Left,h=r.Bottom-r.Top;
                if(w<=0 || h<=0 || (!s.All && (r.Left!=0 || r.Top!=0))) continue;
                using var image=new Bitmap(w,h);
                using(var g=Graphics.FromImage(image)) art.Draw(g,s,w,h,-1);
                string file=Path.Combine(Folder,$"wall-{i}-{Guid.NewGuid():N}.png");
                image.Save(file,ImageFormat.Png);
                try { api.SetWallpaper(id,file); } catch { File.Delete(file); throw; }
                applied++;
                foreach(var old in Directory.GetFiles(Folder,$"wall-{i}-*.png").OrderByDescending(File.GetLastWriteTimeUtc).Skip(4))
                    try { if(old!=file) File.Delete(old); } catch(IOException) {}
            }
            if(applied==0) throw new InvalidOperationException(Lang.T("Нет доступных экранов.", "No displays available."));
        } finally { Marshal.FinalReleaseComObject(api); }
    }
}
