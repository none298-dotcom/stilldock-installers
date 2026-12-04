#!/usr/bin/env python3
"""Read only an official .NET bundle v6 manifest and audit contained PE metadata."""
import argparse, hashlib, json, struct, zlib
from pathlib import Path

def sha(b): return hashlib.sha256(b).hexdigest()

def peinfo(b):
    if len(b)<64 or b[:2]!=b'MZ': return None
    n=struct.unpack_from('<I',b,60)[0]
    if n+24>=len(b) or b[n:n+4]!=b'PE\0\0':return None
    magic=struct.unpack_from('<H',b,n+24)[0]
    if magic not in (0x10b,0x20b): raise ValueError('Bad PE optional header')
    directory=n+24+(96 if magic==0x10b else 112)
    fields=[]
    for i in (4,14):
        if directory+8*(i+1)>len(b):raise ValueError('Bad PE directories')
        f,s=struct.unpack_from('<II',b,directory+8*i)
        fields.append(bool(f and s))
    return {'certificateTablePresent':fields[0],'managedAssembly':fields[1]}

def manifest(b):
    signature=bytes.fromhex('8b1202b96a612038727b930214d7a03213f5b9e6efae3318ee3b2dce24b36aae')
    j=b.index(signature); assert j>=8 and b.find(signature,j+1)<0
    start=struct.unpack_from('<Q',b,j-8)[0]
    assert 0<start<len(b)-12
    maj,minor,count=struct.unpack_from('<III',b,start)
    assert maj==6 and minor==0 and 0<count<1000
    p=start+12
    def text():
        nonlocal p
        n=0
        for i in range(5):
            byte=b[p];p+=1;n|=(byte&127)<<(i*7)
            if byte<128:break
        else:raise ValueError('Invalid string header')
        if not 0<n<4096:raise ValueError('Invalid manifest string size')
        v=b[p:p+n];p+=n
        return v.decode('utf-8')
    bundle_id=text()
    p+=40
    entries=[]
    seen=set()
    for _ in range(count):
        at,n,c,t=struct.unpack_from('<QQQB',b,p);p+=25
        name=text()
        assert name not in seen and n<250_000_000 and at<n+start and at+(c or n)<=start
        seen.add(name)
        raw=b[at:at+(c or n)]
        if c: raw=zlib.decompress(raw,-15)
        assert len(raw)==n
        entries.append((name,t,n,c,raw))
    return {'bundleId':bundle_id,'major':maj,'minor':minor},entries

def main():
    p=argparse.ArgumentParser()
    p.add_argument('exe',type=Path)
    p.add_argument('output',type=Path)
    p.add_argument('--extract',type=Path,help='optional Windows-only chain-check staging, flat names addressed by SHA')
    a=p.parse_args()
    b=a.exe.read_bytes()
    h,objects=manifest(b)
    pe=[]
    for name,typ,l,c,raw in objects:
        info=peinfo(raw)
        if not info: continue
        digest=sha(raw)
        pe.append(dict(name=name,kind=typ,bytes=l,packed=c,sha256=digest,**info))
        if a.extract:
            a.extract.mkdir(parents=True,exist_ok=True)
            target=a.extract / (digest+('.exe' if name.lower().endswith('.exe') else '.dll'))
            target.write_bytes(raw)
    payload=dict(helper=a.exe.name,sha256=sha(b),manifest=h,bundledEntryCount=len(objects),portableExecutables=pe)
    a.output.write_text(json.dumps(payload,indent=2)+'\n')
    print('Embedded entries:',len(objects),'PEs:',len(pe),'managed:',sum(x['managedAssembly'] for x in pe),
          'certificate table absent:',sum(not x['certificateTablePresent'] for x in pe))
    print('Unsigned PE names:', ', '.join(x['name'] for x in pe if not x['certificateTablePresent']))
if __name__=='__main__': main()
