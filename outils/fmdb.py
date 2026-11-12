"""Reference parser for FM2007 game_db.dat (format 0x0430), rewritten from analysis notes.
Used only to validate the format spec before the Swift implementation."""
import struct
class S:
    def __init__(s,b,p=0): s.b=b; s.p=p
    def u8(s): v=s.b[s.p]; s.p+=1; return v
    def s8(s): v=struct.unpack_from('<b',s.b,s.p)[0]; s.p+=1; return v
    def u16(s): v=struct.unpack_from('<H',s.b,s.p)[0]; s.p+=2; return v
    def s16(s): v=struct.unpack_from('<h',s.b,s.p)[0]; s.p+=2; return v
    def u32(s): v=struct.unpack_from('<I',s.b,s.p)[0]; s.p+=4; return v
    def s32(s): v=struct.unpack_from('<i',s.b,s.p)[0]; s.p+=4; return v
    def skip(s,n): s.p+=n
    def string(s):
        n=s.s32()
        if n<=0: return ''
        v=s.b[s.p:s.p+2*n].decode('utf-16le','replace'); s.p+=2*n+2; return v
    def skip_array32(s,size): n=s.u32(); s.p+=n*size; return n
    def skip_array8(s,size): n=s.u8(); s.p+=n*size; return n
    def skip_array16(s,size): n=s.u16(); s.p+=n*size; return n
    def skip_strings(s): n=s.u32()&0xff; [s.string() for _ in range(n)]
    def date(s): day=s.u16(); year=s.u16(); return (day,year)

def parse_lang_db(b, lang_id=10):
    """lang_db.dat: header 02 01 'tad.' u16 ver, u8 ?, u8 n, n*(u32 lang,u32 offset); per language a block of sections."""
    s=S(b); s.skip(9); n=s.u8(); table={}
    for _ in range(n): lid=s.u32(); off=s.u32(); table[lid]=off
    s.p=table.get(lang_id, table[8])+9
    out={}
    def sec(fn):
        c=s.u32(); return [fn() for _ in range(c)]
    out['cities']=sec(lambda:(s.u32(),s.string(),s.skip(1),s.string(),s.skip(1))[0:2])
    def club():
        uid=s.u32(); long=s.string(); s.skip(1); short=s.string(); s.skip(1); x=s.string(); s.skip(1); a=s.string(); s.skip(1); b2=s.string()
        return (uid,long,short,x,a,b2)
    out['clubs']=sec(club)
    def s3():
        uid=s.u32(); a=s.string(); s.skip(1); b2=s.string(); c=s.string(); d=s.string(); s.skip(1); e=s.string(); s.skip(1)
        k=s.u8(); f=[s.string() for _ in range(k)]; return (uid,a,b2,c,d,e,f)
    out['s3']=sec(s3)
    out['s4']=sec(lambda:(s.u32(),s.string(),s.skip(1),s.string(),s.skip(1))[0:4:3] if False else (lambda u:(u,s.string(),s.skip(1),s.string(),s.skip(1)))(s.u32()))
    def nation():
        uid=s.u32(); a=s.string(); s.skip(1); b2=s.string(); s.skip(1); c=s.string(); d=s.string(); k=s.u8(); e=[s.string() for _ in range(k)]
        return (uid,a,b2,c,d,e)
    out['nations']=sec(nation)
    out['s6']=sec(lambda:(lambda u:(u,s.string(),s.skip(1),s.string(),s.skip(1)))(s.u32()))
    out['stadiums']=sec(lambda:(lambda u:(u,s.string(),s.skip(1)))(s.u32()))
    out['s8']=sec(lambda:(lambda u:(u,s.string(),s.skip(1),s.string(),s.skip(1),s.string(),s.skip(1)))(s.u32()))
    out['competitions']=sec(lambda:(lambda u:(u,s.string(),s.skip(1),s.string(),s.skip(1),s.string()))(s.u32()))
    out['_end']=s.p; out['_table']=table
    return out
