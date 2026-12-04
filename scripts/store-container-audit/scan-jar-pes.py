#!/usr/bin/env python3
"""Collect embedded portable executables from an installed app's ZIP-family archives."""
from pathlib import Path
from inventory_dotnet_bundle import peinfo,sha
import argparse,json,zipfile

p=argparse.ArgumentParser()
p.add_argument('root',type=Path)
p.add_argument('staging',type=Path)
p.add_argument('receipt',type=Path)
a=p.parse_args()
a.staging.mkdir(parents=True,exist_ok=True)
rows=[]
total=0
root=a.root.resolve(strict=True)
for archive in sorted(root.rglob('*')):
    if archive.suffix.lower() not in ('.jar','.zip') or not archive.is_file():continue
    assert not archive.is_symlink() and root in archive.resolve().parents
    with zipfile.ZipFile(archive) as z:
        assert len(z.infolist())<200000
        for member in z.infolist():
            if member.is_dir() or member.file_size<64:continue
            assert member.file_size<200_000_000,member.filename
            with z.open(member) as stream:
                if stream.read(2)!=b'MZ':continue
                raw=b'MZ'+stream.read()
            info=peinfo(raw)
            if info is None:continue
            digest=sha(raw)
            ext='.exe' if member.filename.lower().endswith('.exe') else '.dll'
            fn=digest+ext
            (a.staging/fn).write_bytes(raw)
            rows.append(dict(path=str(archive.relative_to(root)),member=member.filename,staged=fn,sha256=digest,**info))
            total+=len(raw)
            assert total<1_000_000_000
assert any(x['path'].lower().endswith('.jar') for x in rows)
a.receipt.write_text(json.dumps(rows,indent=2)+'\n')
print('Inventoried',len(rows),'embedded PE paths with',len({r['sha256'] for r in rows}),'unique binary hashes.')
