"""Repack release ZIPs with uniform metadata. Do not copy filesystem attributes."""
import argparse
import pathlib
import zipfile

def pack(source, target):
    with zipfile.ZipFile(source) as src, zipfile.ZipFile(target,'w') as dst:
        seen=set()
        for item in src.infolist():
            name=item.filename
            if not (item.flag_bits & 0x800):
                name=name.encode('cp437').decode('utf-8')
            path=pathlib.PurePosixPath(name)
            if path.is_absolute() or '..' in path.parts or '\\' in name or name in seen:
                raise ValueError('Unsafe or duplicate path')
            seen.add(name)
            if item.is_dir() or any(p in ('.git','.DS_Store','__MACOSX') or p.startswith('._') for p in path.parts):
                continue
            entry=zipfile.ZipInfo(name, (2000,1,1,0,0,0))
            entry.create_system=3
            executable=name.endswith(('.command','.exe','/Contents/MacOS/Weeks'))
            entry.external_attr=(0o100755 if executable else 0o100644)<<16
            dst.writestr(entry,src.read(item),compress_type=zipfile.ZIP_DEFLATED)

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('source')
    cli.add_argument('target')
    args=cli.parse_args()
    if pathlib.Path(args.source).resolve()==pathlib.Path(args.target).resolve():
        cli.error('Choose a separate output file')
    pack(args.source,args.target)
