# Walk the FM2007 save container: header "\x02\x01 mf." + uint32, then entries.
import struct, sys, collections
d=open(sys.argv[1],'rb').read(); p=10; ents=[]
MARK=b'\x15\xcd\x5b\x07'
def u32(o): return struct.unpack_from('<I',d,o)[0]
def wstr(o):
    n=u32(o); return d[o+4:o+4+2*n].decode('utf-16le'), o+4+2*n+2
while p < len(d):
    if d[p:p+4]!=MARK: print('desync at',p,d[p:p+24].hex(' ')); break
    kind=d[p+4]; p+=5
    if kind==1: ents.append(('END','',0,p)); continue
    try: name,p=wstr(p)
    except Exception: print("bad name at",p,kind,d[p-5:p+40].hex(" ")); break
    if kind==0: ents.append(('DIR',name,0,p)); continue
    ext,p=wstr(p); size=u32(p); p+=4
    ents.append((kind,name+ext,size,p)); p+=size
c=collections.Counter(e[1].split('_')[0] for e in ents)
print(len(ents), 'end', p, len(d)); print(c.most_common(40))
for e in sorted(ents,key=lambda e:-e[2])[:40]: print(e[0],e[1],e[2],e[3], d[e[3]:e[3]+8])
