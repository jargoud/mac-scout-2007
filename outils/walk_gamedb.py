"""Independent walker for FM2007 game_db.dat (format 0x0430).

Written only from spec_gamedb.md (no emulator, no disassembly).
Usage: python walk.py [path/to/game_db.dat]
"""
import struct, sys, os

PATH = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'save', 'game_db.dat')
B = open(PATH, 'rb').read()
VER = 0x430


class R:
    def __init__(s, b, p=0): s.b = b; s.p = p
    def u8(s): v = s.b[s.p]; s.p += 1; return v
    def s8(s): v = struct.unpack_from('<b', s.b, s.p)[0]; s.p += 1; return v
    def u16(s): v = struct.unpack_from('<H', s.b, s.p)[0]; s.p += 2; return v
    def u32(s): v = struct.unpack_from('<I', s.b, s.p)[0]; s.p += 4; return v
    def s32(s): v = struct.unpack_from('<i', s.b, s.p)[0]; s.p += 4; return v
    def f32(s): v = struct.unpack_from('<f', s.b, s.p)[0]; s.p += 4; return v
    def raw(s, n): v = s.b[s.p:s.p + n]; s.p += n; return v
    def skip(s, n): s.p += n
    def string(s):                       # SPEC table "Chaine"
        n = s.s32()
        if n <= 0: return ''
        v = s.b[s.p:s.p + 2 * n].decode('utf-16le', 'replace'); s.p += 2 * n + 2; return v
    def date(s): return (s.u16(), s.u16())  # (day of year, year)
    def arr8(s, size): n = s.u8(); s.p += n * size; return n
    def arr16(s, size): n = s.u16(); s.p += n * size; return n
    def arr32(s, size): n = s.u32(); s.p += n * size; return n
    def list8(s): return [s.u32() for _ in range(s.u8())]    # LIST8
    def list16(s): return [s.u32() for _ in range(s.u16())]  # LIST16


class Fail(Exception): pass


def need(c, msg):
    if not c: raise Fail(msg)


r = R(B)


def trailer(o):            # B : index, UID
    o['index'] = r.u32(); o['uid'] = r.u32()
    return o


def kit():                 # KIT (7 bytes)
    return (r.u16(), r.u16(), r.u16(), r.u8())


# ---------------------------------------------------------------- TEAMPART
def teampart(o):
    t = r.u8(); need(t in (0, 1), 'teampart kind')
    o['tp_kind'] = t
    r.skip(2)
    o['long_name'] = r.string(); o['short_name'] = r.string()
    nk = r.u8(); o['kits'] = [kit() for _ in range(nk)]
    o['tp_list20'] = r.list8()
    rel = []
    for _ in range(r.u8()):
        a, b, c = r.u8(), r.u8(), r.u8(); r.skip(1); idx = r.u32()
        rel.append((a, b, c, idx))
    o['relations'] = rel
    r.arr16(0xe)
    r.skip(0x11)
    r.arr8(0x10)
    trailer(o)


# ---------------------------------------------------------------- CLUB
CLUB_EVT = {0: 5, 1: 1, 2: 5, 4: 0x10, 5: 0xa, 6: 0xf, 7: 0xc, 8: 1, 10: 0xd, 11: 1, 12: 0xc, 13: 5, 14: 5, 15: 5}


def club(kind):
    o = {}
    if kind == 12: r.skip(9)
    o['nation'] = r.u32(); r.skip(1)
    o['str48'] = r.string(); r.skip(1); o['str4c'] = r.string()
    o['o51'] = r.u8(); o['o52'] = r.u8(); o['founded'] = r.u16(); r.skip(4)
    o['status'] = r.u8()
    o['att_avg'] = r.u32(); o['att_min'] = r.u32(); o['att_max'] = r.u32()
    o['o50'] = r.u8(); r.skip(1); r.skip(1)
    o['o80'] = r.u32(); r.skip(6)
    o['list84'] = r.list8(); o['list88'] = r.list8()
    f = r.u8(); o['fin_mode'] = f
    if f == 0:
        o['transfer_remaining'] = r.u32(); r.skip(0x18); r.skip(4); r.skip(3)
    elif f == 1:
        o['transfer_season'] = r.u32(); o['transfer_remaining'] = r.u32(); r.skip(0x72)
        o['wage_budget'] = r.u32(); r.skip(0x19c); r.skip(0x21)
        o['transfer_pct'] = r.u16(); r.skip(0xd); r.skip(4)
        r.arr8(0x80); r.skip(5); r.skip(1)
        o['youth_grant'] = r.u32(); r.skip(9)
        o['balance'] = r.s32(); r.skip(0x1a); r.skip(0x12)
    elif f == 2:
        r.skip(4)
    else:
        raise Fail('club fin mode %d' % f)
    r.arr16(4)
    for _ in range(r.u16()):
        t = r.u8()
        if t in CLUB_EVT: r.skip(CLUB_EVT[t])
        elif t == 3:
            if r.u8(): r.arr8(4)
            r.skip(5)
        elif t == 9:
            r.skip(0xc); [r.string() for _ in range(4)]
        elif t == 16: r.arr8(4)
        else: raise Fail('club event %d' % t)
    r.skip(0x12); r.skip(0x12)
    r.arr16(8); r.arr8(5); r.arr8(5)
    if r.u8(): r.skip(0xa); r.arr8(4)
    if r.u8(): r.skip(1); r.arr16(0x16)
    r.skip(0xe); r.skip(4); r.skip(8)
    teampart(o)
    return o


def competition(kind):
    o = {}
    r.skip(0xa); r.skip(3); o['o10'] = r.u8(); r.skip(1)
    if o['o10'] == 4: o['s14'] = r.string(); o['s18'] = r.string()
    r.skip(4); o['o0c'] = r.u32(); r.skip(0x13)
    return trailer(o)


def currency(kind):
    o = {}
    o['name'] = r.string(); r.string(); r.string(); o['symbol'] = r.string()
    o['rate'] = r.f32(); r.skip(8)
    return trailer(o)


def nation(kind):
    o = {}
    r.skip(0x41); r.skip(0x3a); r.arr8(2)
    r.arr8(5); r.arr8(4); r.arr16(4)
    for _ in range(12): r.skip(2); r.arr8(4)
    k = r.u16()
    if k == 1:
        r.skip(0xd); [r.string() for _ in range(4)]
    else:
        need(k == 0, 'nation k')
    r.arr16(4)
    for _ in range(2):
        for _ in range(r.u16()):
            r.string(); r.string(); r.string(); r.skip(8)
    for _ in range(r.u16()):
        r.string(); r.string(); r.string(); r.skip(0x12); r.string()
    r.arr8(0xc); r.skip(5)
    o['o44'] = r.u8(); need(o['o44'] in (0, 1, 2), 'nation o44')
    r.skip(1); o['o54'] = r.u8(); r.skip(3); r.skip(4)
    o['o50'] = r.u32(); r.skip(4); r.arr8(5); r.skip(0x3e)
    teampart(o)
    return o


def name(kind):
    o = {'name': r.string()}
    r.skip(6); r.skip(1)
    return trailer(o)


def region(kind):
    r.skip(1); return trailer({})


def stadium(kind):
    o = {'capacity': r.u32(), 'seats': r.u32()}
    r.skip(0x1a); o['flags'] = r.u8()
    if o['flags'] & 0x10: o['str'] = r.string()
    r.skip(5); r.skip(4)
    return trailer(o)


def team(kind):
    o = {}
    if kind == 11: r.skip(0xd); r.arr8(9)
    r.skip(1); r.skip(1)
    o['reputation'] = r.u16(); r.skip(2)
    o['occ'] = r.u32(); r.skip(4); r.skip(4)
    o['od4'] = r.u32(); o['od0'] = r.u32(); o['od8'] = r.u32(); r.skip(0x1f)
    o['ldc'] = r.list8(); o['le0'] = r.list16(); o['le4'] = r.list8()
    r.arr8(4)
    for _ in range(r.u16()): r.skip(0xc)
    r.skip(8)
    o['type'] = r.u8(); need(0 <= o['type'] <= 20, 'team type')
    o['o0d'] = r.u8(); need(o['o0d'] in (0, 1), 'team 0d')
    r.skip(1); o['club_or_nation'] = r.u32()
    r.string(); r.skip(1); r.string(); r.skip(1)
    return trailer(o)


# ---------------------------------------------------------------- PERSON
def contract(ctype):
    c = {'ctype': ctype}
    need(ctype in (0, 1, 2, 5), 'contract type %d' % ctype)
    if ctype == 0:
        c['time'] = r.u8(); c['o29'] = r.u8(); r.skip(0x18); c['o2a'] = r.u8()
        c['clauses'] = [(r.u8(), r.u32()) for _ in range(r.u8())]
    elif ctype == 1:
        r.skip(4)
    elif ctype == 5:
        c['o28'] = r.u8(); c['o2c'] = r.u32(); r.skip(2)
    # CONTRACT_BASE
    if ctype != 2: r.skip(1); r.skip(2)
    c['person'] = r.u32()
    c['o04'] = r.u8(); need(c['o04'] in (0, 1, 0x14), 'contract o04')
    c['club'] = r.u32(); c['wage'] = r.u32(); c['end'] = r.date()
    c['squad_status'] = r.s8(); need(-1 <= c['squad_status'] <= 7, 'squad')
    c['perceived_status'] = r.s8(); c['o15'] = r.u8(); c['o18'] = r.raw(8)
    c['start'] = r.date()
    c['o24'] = r.s8(); need(-100 <= c['o24'] <= 100, 'o24')
    r.skip(1); c['o26'] = r.u8(); r.skip(1); r.skip(3)
    return c


SET_A = {0, 1, 3, 4, 16, 56, 0x60, 0x70, 0x78, 0x80, 0xc8, 0xf0}
SET_Y6 = {8, 0x35, 0x44, 0x46, 0x4e, 0x65}


def person_common(o):
    o['first'] = r.u32(); o['last'] = r.u32(); o['common'] = r.u32()
    o['fullname'] = r.string(); o['born'] = r.date(); r.skip(1)
    o['nation'] = r.u32(); r.skip(4)
    o['caps'] = (r.u8(), r.u8(), r.u8(), r.u8())
    o['job2_employer'] = r.u32(); o['job2'] = r.u8(); o['job2_date'] = r.date()
    o['job1_employer'] = r.u32(); o['job1'] = r.u8(); o['job1_date'] = r.date()
    r.skip(1); o['pd'] = r.u32(); r.skip(4)
    for _ in range(r.u8()): r.skip(4)
    r.skip(8)
    o['contracts'] = [contract(r.u8()) for _ in range(r.u8())]
    o['future'] = []
    for _ in range(r.u8()):
        t = r.u8(); r.skip(0xa)
        if t != 0xff: o['future'].append(contract(t))
        r.skip(0x18)
        if r.u8(): r.skip(0x10); r.arr16(8)
    if r.u8():
        for _ in range(r.u8()):
            x = r.u8()
            if x in SET_A: r.skip(7)
            elif x == 2:
                y = r.u8()
                if y in SET_Y6: r.skip(6)
                elif y == 9: r.skip(2); r.u32()
                else: raise Fail('person hist y %d' % y)
            else: raise Fail('person hist x %d' % x)
        r.arr32(8); r.skip(1)
    if r.u8(): r.skip(7)
    o['list5c'] = []
    for _ in range(r.u16()):
        r.skip(4); o['list5c'].append(r.u32())
    r.skip(2)
    for _ in range(r.u8()): r.string(); r.skip(4)
    r.skip(4); r.skip(1); r.skip(4); r.skip(0xa); r.skip(2)
    trailer(o)


def nonplayer_part(o, have_rep=False):
    if not have_rep:
        o['rep'] = (r.u16(), r.u16(), r.u16()); o['ca'] = r.u16(); o['pa'] = r.u16()
    r.skip(4); o['npd'] = r.u32(); r.skip(4)
    if r.u8():
        r.skip(1)
        for _ in range(r.u8()): r.skip(0x6a); r.skip(1)
    if r.u8(): r.skip(1); r.arr16(0x16)


INJ = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 7: 6}
PEV = {0: 0, 1: 2, 3: 5, 4: 1, 5: 0xf, 7: 0xf, 8: 0xf, 9: 0xf}


def player_part(o):
    o['rep'] = (r.u16(), r.u16(), r.u16()); o['ca'] = r.u16(); o['pa'] = r.u16()
    o['p10'] = r.u16(); o['playing'] = r.u32(); o['value'] = r.u32(); r.skip(2)
    o['match_ex'] = r.u16(); o['jaded'] = r.u16(); o['fitness'] = r.u16(); r.skip(7)
    o['weight'] = r.u16(); o['height'] = r.u16(); r.skip(5)
    o['sale'] = r.u32(); r.skip(9); r.arr8(6); r.skip(0x1f)
    o['p34'] = r.raw(8); r.skip(8)
    if r.u8(): r.skip(0x10)
    if r.u8():
        for _ in range(r.u8()):            # INJURY list
            r.skip(0xa); r.skip(0x12)
            t = r.s8(); need(t in INJ, 'injury kind %d' % t); r.skip(INJ[t])
            r.skip(0xe); o['inj_date'] = r.date(); o['inj28'] = r.u16(); o['inj2a'] = r.u16(); r.skip(8)
        for _ in range(r.u8()):
            r.skip(0x13)
            if r.u8(): r.skip(0x27)
        if r.u8(): r.skip(0x1a)
        r.arr8(8)
    r.arr8(0x13)
    for _ in range(r.u8()):
        t = r.u8(); need(t in PEV, 'player event %d' % t); r.skip(PEV[t]); r.skip(3)
    if r.u8():
        for _ in range(r.u8()):
            r.skip(4)
            for _ in range(r.u8()):
                r.skip(0xc); r.skip(1)
                if r.u8(): r.skip(0x1d)
        if r.u8():
            for _ in range(r.u8()): r.skip(0x38); r.arr8(0xe)
    r.skip(8)


# ---- manager preferences (type 9) : tagged lists, SPEC tables PREF_*
PV = {'lvlf', 'vxmf', 'vnmf'}            # PVAL entries, 5 bytes each


def pval(special=False):
    r.skip(7)
    for _ in range(r.u16()):
        t = r.raw(4).decode('latin1')
        if t == 'lvlf' and special: r.skip(1); r.string()
        elif t in PV: r.skip(5)
        else: raise Fail('pval tag %r' % t)


PFIELDS_LFLP = {'lvlf': 5, 'roip': 1, 'nfvp': 1, 'rcmp': 1, 'vxmf': 5, 'vnmf': 5}
PVAL_TAGS_LFLP = {'sopp', 'rffp', 'ftnp', 'lrtp', 'sabp', 'gawp', 'lavp', 'rtfp', 'jnip', 'iehp', 'tanp', 'gnlp', 'rfcp'}
PVAL_TAGS_LFPN = {'bojp', 'tanp', 'gnlp', 'gawp', 'rtfp', 'pmep', 'perp', 'sabp'}


def ntan_field(t, fbyte):
    if t != 'rftn': raise Fail('field %r' % t)
    r.skip(2); r.arr32(8); r.skip(8)
    if fbyte: r.skip(1)


def pref_list():
    top = r.raw(8).decode('latin1')
    n = r.u32()
    item_tag = {'slfttslf': ('daqstlif',), 'tslttslf': ('daqstlif',), 'tslntslf': ('swentlif',),
                'ltontslf': ('etontlif',), 'tslhtslf': ('ntantlif',), 'lflptslf': ('frlptlif', 'flpntlif'),
                'lfpntslf': ('flpntlif',), 'tslftslf': ('fcoctlif',), 'tslctslf': ('lblctlif',),
                'tsljtslf': ('fbojtlif',), 'tslmtslf': ('ntantlif',)}.get(top)
    if item_tag is None: raise Fail('pref top tag %r' % top)
    for _ in range(n):
        it = r.raw(8).decode('latin1')
        need(it in item_tag, 'pref item tag %r in %r' % (it, top))
        if top in ('lflptslf', 'lfpntslf'): r.skip(1)
        if top == 'tslctslf': r.skip(7)
        r.string(); r.skip(0xa)
        for _ in range(r.u32()):
            t = r.raw(4).decode('latin1')
            if top in ('slfttslf', 'tslttslf'):
                r.skip({'rfcs': 1, 'rfqs': 0xa, 'rfsp': 2, 'rfpv': 4}[t])
            elif top == 'tslntslf':
                r.skip({'rfsn': 1, 'rfcn': 2}[t])
            elif top == 'ltontslf':
                need(t == 'rftn', t); r.skip(9)
            elif top in ('tslhtslf', 'tslmtslf'):
                ntan_field(t, True)
            elif top == 'tslftslf':
                need(t == 'rfct', t); r.skip(1)
            elif top == 'tslctslf':
                if t == 'rfvd': r.skip(2); r.arr32(8); r.skip(8)
                else: ntan_field(t, True)
            elif top == 'tsljtslf':
                if t == 'rfbj': r.skip(6); r.skip(4)
                else: ntan_field(t, True)
            elif top == 'lflptslf':
                if t in PFIELDS_LFLP: r.skip(PFIELDS_LFLP[t])
                elif t == 'rfip': r.skip(2)
                elif t in ('vafp', 'manp'): pval(True)
                elif t in PVAL_TAGS_LFLP: pval()
                else: raise Fail('lflp field %r' % t)
            elif top == 'lfpntslf':
                if t == 'rfip': r.skip(2)
                elif t in ('vafp', 'manp'): pval(True)
                elif t in PVAL_TAGS_LFPN: pval()
                else: raise Fail('lfpn field %r' % t)
    if top == 'slfttslf': r.skip(0xa)
    if top == 'tslntslf': r.skip(4)


def scan_nonplayer_head(o):
    """SPEC 'scan type 9' : sliding 10-byte window."""
    w = list(r.raw(10))
    while True:
        need(r.p < len(B) - 1, 'scan reached end of stream')
        w = w[1:] + [r.u8()]
        v = [w[2 * i] | (w[2 * i + 1] << 8) for i in range(5)]
        if 0 < v[0] <= 10000 and 0 < v[1] <= 10000 and 0 < v[2] <= 10000 and 0 < v[3] <= 200 and v[3] <= v[4] and v[4] == 200:
            o['rep'] = tuple(v[:3]); o['ca'] = v[3]; o['pa'] = v[4]; return


def human(o):
    r.skip(0x12); r.string(); r.skip(0x5b); r.arr8(8); r.skip(0x60)
    o['pref_lists'] = r.u32()
    for _ in range(o['pref_lists']): pref_list()
    r.skip(0x10); r.arr8(0x1d)
    for _ in range(r.u16()):
        t = r.u8()
        if t == 10: r.skip(0x89)
        elif t == 11: r.skip(0x8b)
        else: raise Fail('human t %d' % t)
    r.arr16(0x10); r.skip(0xd); r.arr16(0x11); r.skip(7)
    w = r.u16(); f = r.u8()
    scanned = False
    if w > 0 or f != 0:
        scan_nonplayer_head(o); scanned = True
    o['np_start'] = r.p
    nonplayer_part(o, have_rep=scanned)
    o['np_end'] = r.p
    person_common(o)


def person(kind):
    o = {'kind': kind}
    if kind == 1:
        nonplayer_part(o); person_common(o)
    elif kind == 2:
        player_part(o); person_common(o)
    elif kind == 3:
        player_part(o); np = {}; nonplayer_part(np); o['np'] = np; person_common(o); r.skip(2)
    elif kind == 4:
        r.skip(0x14); r.arr8(0x18); r.arr8(4); r.arr8(4); r.skip(4); person_common(o)
    elif kind == 5:
        o['first_s'] = r.string(); o['last_s'] = r.string(); r.skip(3); r.skip(2); trailer(o)
    elif kind == 6:
        r.skip(1); trailer(o)
    elif kind == 7:
        t = r.u8()
        if t == 0:
            r.skip(0x14); s = r.u8()
            if s == 11: r.skip(9)
            else: need(s == 0, 'vp s')
        elif t == 0x80:
            r.skip(2); s = r.u8(); r.skip(0x12 if s == 0x80 else 6)
        else:
            r.skip(9)
        r.skip(2); trailer(o)
    elif kind == 8:
        person_common(o)
    elif kind == 9:
        human(o)
    else:
        raise Fail('person kind %d' % kind)
    return o


def person_data(kind):
    o = {'traits': list(r.raw(8))}
    return trailer(o)


def playing_data(kind):
    o = {'raw': r.raw(79)}
    return trailer(o)


def nonplaying_data(kind):
    o = {'raw': r.raw(40)}
    return trailer(o)


KINDS = {
    'club': {0: club, 12: club}, 'competition': {0: competition}, 'currency': {0: currency},
    'nation': {0: nation}, 'name': {0: name}, 'region': {0: region}, 'stadium': {0: stadium},
    'team': {10: team, 11: team}, 'person': {k: person for k in range(1, 10)},
    'persondata': {0: person_data}, 'playingdata': {0: playing_data}, 'nonplayingdata': {0: nonplaying_data},
}


def table(kind_name):
    n = r.u32(); out = []; counts = {}
    for i in range(n):
        k = r.u8()
        fn = KINDS[kind_name].get(k)
        if fn is None: raise Fail('%s: bad type %d at %d' % (kind_name, k, r.p - 1))
        start = r.p
        o = fn(k); o['_kind'] = k; o['_pos'] = start
        out.append(o); counts[k] = counts.get(k, 0) + 1
    return out, counts


def block(fn):
    for _ in range(r.u32()): fn()


# ---------------------------------------------------------------- FILE
need(B[:6] == b'\x02\x01tad.', 'magic')
r.skip(6); ver = r.u16(); need(ver == VER, 'version')
r.skip(5); r.u8(); game_date = r.date(); r.skip(0x10 + 0x4c1); r.skip(0x11f)
for _ in range(2):
    for _ in range(r.u32()): r.string()
r.skip(1)
r.arr32(0x57)
block(lambda: (r.skip(0x13), r.string(), r.skip(0x10)))                  # block A
D = {}
EXPECT = {'club': 2053083, 'competition': 2114032, 'currency': 2122252, 'nation': 2328652,
          'name0': 4535784, 'name1': 7706582, 'name2': 8315618, 'region': 8315842, 'stadium': 9057002,
          'team': 9810381, 'person': 18865519, 'persondata': 19192909, 'playingdata': 20503673,
          'nonplayingdata': 20718101}
COUNTS = {'club': 2917, 'competition': 1195, 'currency': 97, 'nation': 230, 'name0': 60891, 'name1': 86670,
          'name2': 14376, 'region': 22, 'stadium': 13982, 'team': 4843, 'person': 54358, 'persondata': 19258,
          'playingdata': 14895, 'nonplayingdata': 4376}
PERSON_KINDS = {2: 14882, 1: 4363, 5: 5710, 3: 11, 4: 933, 7: 28457, 9: 2}
ok = True


def T(key, kind_name):
    global ok
    D[key], cnt = table(kind_name)
    good = (r.p == EXPECT[key] and len(D[key]) == COUNTS[key])
    ok &= good
    print('%-15s n=%6d end=%9d expected=%9d %s %s' % (key, len(D[key]), r.p, EXPECT[key], 'OK' if good else 'FAIL', cnt))
    return cnt


T('club', 'club'); T('competition', 'competition'); r.arr32(0x11)
T('currency', 'currency'); r.arr32(0x1d)
block(lambda: (r.skip(1), r.string(), r.skip(1), r.string(), r.skip(2), r.arr8(4), r.string(), r.skip(0xe)))  # B
block(lambda: (r.skip(1), r.string(), r.skip(0x19)))                                                       # C
T('nation', 'nation'); T('name0', 'name'); T('name1', 'name'); T('name2', 'name'); T('region', 'region')
block(lambda: (r.skip(1), r.string(), r.skip(1), r.string(), r.skip(0xa)))                                 # D
T('stadium', 'stadium'); r.arr32(0x27); r.arr32(9)
T('team', 'team')
block(lambda: (r.skip(1), r.string(), r.skip(0x57)))                                                       # E
r.arr32(0xa)
pc = T('person', 'person')
ok &= (pc == PERSON_KINDS)
print('person kinds', pc, 'OK' if pc == PERSON_KINDS else 'FAIL', '(expected %s)' % PERSON_KINDS)
T('persondata', 'persondata'); T('playingdata', 'playingdata'); T('nonplayingdata', 'nonplayingdata')
print('game date', game_date, 'end of walk', r.p, 'file size', len(B))

# ---------------------------------------------------------------- examples
ALL = {}
for k in ('name0', 'name1', 'name2'):
    for o in D[k]: assert o['index'] < 10**7
fn = {o['index']: o['name'] for o in D['name0']}
ln = {o['index']: o['name'] for o in D['name1']}
cn = {o['index']: o['name'] for o in D['name2']}
byidx = lambda key: {o['index']: o for o in D[key]}
P = byidx('person'); C = byidx('club'); N = byidx('nation'); TM = byidx('team'); S = byidx('stadium')
CUR = D['currency']; PD = byidx('persondata'); PL = byidx('playingdata'); NPD = byidx('nonplayingdata')
for key in ('person', 'club', 'nation', 'team', 'stadium', 'persondata', 'playingdata', 'nonplayingdata'):
    assert all(o['index'] == i for i, o in enumerate(D[key])), key
euro = [c for c in CUR if c['symbol'] == '€' or 'Euro' in c['name']]
rate = euro[0]['rate'] if euro else 1.0
conv = lambda v: int(round(v * rate / 10.0)) * 10


def dmy(d):
    day, y = d
    if y == 1900: return '-'
    import datetime
    return (datetime.date(y, 1, 1) + datetime.timedelta(days=day)).strftime('%d.%m.%Y')


def find_uid(key, uid):
    return [o for o in D[key] if o['uid'] == uid][0]


POS = ['GK', 'SW', 'FR', 'DL', 'DC', 'DR', 'DM', 'ML', 'MC', 'MR', 'AML', 'AMC', 'AMR', 'ST', 'WBL', 'WBR']
POS_BYTES = [0, 1, 8, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]

print('\n== Euro', euro[0]['name'] if euro else '?', euro[0]['symbol'] if euro else '', rate)
p = find_uid('person', 37002936)
print('\n== Rico Aalbers: index', p['index'], 'kind', p['kind'])
print(' names', p['first'], p['last'], p['common'], '->', fn.get(p['first']), ln.get(p['last']), cn.get(p['common']))
print(' born', p['born'], dmy(p['born']), 'nation', p['nation'], N[p['nation']]['long_name'])
print(' caps(?)', p['caps'], 'job1', p['job1'], 'employer', p['job1_employer'], dmy(p['job1_date']), 'job2', p['job2'], p['job2_employer'])
print(' rep home/cur/world', p['rep'], 'CA', p['ca'], 'PA', p['pa'], 'p10', p['p10'])
print(' value', p['value'], conv(p['value']), 'sale', p['sale'], conv(p['sale']), 'height', p['height'], 'weight', p['weight'])
print(' match ex', p['match_ex'], 'jadedness', p['jaded'], 'fitness', p['fitness'])
print(' PersonData', p['pd'], PD[p['pd']]['traits'], 'PlayingData', p['playing'])
c = p['contracts'][0]
print(' contract', {k: v for k, v in c.items() if k != 'o18'})
print('  club', c['club'], C[c['club']]['long_name'], 'wage', c['wage'], conv(c['wage']), 'start', dmy(c['start']), 'end', dmy(c['end']))
pl = PL[p['playing']]['raw']
print(' familiarity', dict(zip(POS, [pl[i] for i in POS_BYTES])))
print(' attributes obj 0x1E..0x53 (bytes 25..78)', list(pl[25:79]))
tm = TM[p['job1_employer']]
print(' job1 employer as team index ->', tm['club_or_nation'], 'uid', tm['uid'], 'club uid of contract club', C[c['club']]['uid'])

m = find_uid('club', 4212284)
print('\n== Merida: index', m['index'], 'kind', m['_kind'], 'names', repr(m['long_name']), repr(m['short_name']))
print(' nation', m['nation'], N[m['nation']]['long_name'], 'founded', m['founded'], 'status', m['status'])
print(' o50', m['o50'], 'o51', m['o51'], 'o52', m['o52'], 'att avg/min/max', m['att_avg'], m['att_min'], m['att_max'])
print(' fin mode', m['fin_mode'], 'balance', m.get('balance'), conv(m.get('balance', 0)), 'transfer season', m.get('transfer_season'),
      'remaining', m.get('transfer_remaining'), conv(m.get('transfer_remaining', 0)), 'pct', m.get('transfer_pct'),
      'wage budget', m.get('wage_budget'), conv(m.get('wage_budget', 0)), 'youth grant', m.get('youth_grant'))
print(' o80', m['o80'], 'list84', m['list84'], 'list88', m['list88'], 'kits', m['kits'])
print(' relations', m['relations'])
for a, b, cc, idx in m['relations']:
    if a == 1: print('   club rel', b, cc, C[idx]['long_name'] if idx in C else idx)
    if a == 3:
        q = P.get(idx); print('   person rel', b, cc, (fn.get(q['first']), ln.get(q['last'])) if q and 'first' in q else idx)
teams = [t for t in D['team'] if t['uid'] == m['uid']]
for t in teams:
    print(' team same uid: index', t['index'], 'kind', t['_kind'], 'reputation', t['reputation'], 'type', t['type'],
          'club_or_nation', t['club_or_nation'], 'occ', t['occ'], 'od0', t['od0'], 'od4', t['od4'], 'od8', t['od8'])
    for k in ('occ', 'od0', 'od4', 'od8'):
        if t[k] in S and S[t[k]]['capacity'] == 14600: print('   stadium link =', k, '-> stadium', t[k], S[t[k]])
for q in m['list84'] + m['list88']:
    o = P.get(q)
    print('  list person', q, (fn.get(o['first']), ln.get(o['last'])) if o and 'first' in o else None)

j = find_uid('person', 2000000002)
print('\n== Human manager (UID 2000000002): index', j['index'], 'kind', j['kind'], 'pref lists', j['pref_lists'])
print(' names', fn.get(j['first']), ln.get(j['last']), 'born', dmy(j['born']), 'nation', N[j['nation']]['long_name'])
print(' job1 (person+0x4C)', j['job1'], 'employer', j['job1_employer'], dmy(j['job1_date']), 'job2 (+0x40)', j['job2'], j['job2_employer'])
print(' rep', j['rep'], 'CA', j['ca'], 'PA', j['pa'], 'NPD index', j['npd'], 'PD index', j['pd'])
jc = j['contracts'][0]
print(' contract club', jc['club'], C[jc['club']]['long_name'], 'wage', jc['wage'], conv(jc['wage']), 'start', dmy(jc['start']), 'end', dmy(jc['end']), 'time', jc.get('time'))
print(' PersonData raw', PD[j['pd']]['traits'])
print(' NonPlayingData raw', list(NPD[j['npd']]['raw']))
print(' NonPlayer part bytes', B[j['np_start'] - 10:j['np_end']][:40].hex())

print('\nRESULT:', 'PASS' if ok else 'FAIL')
sys.exit(0 if ok else 1)
