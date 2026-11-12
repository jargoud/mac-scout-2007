# Rewritten rating model (derived from analysis): general rating for one position row.
import struct
COLS=['Weight','CurrentAbility','Corners','Crossing','Dribbling','Finishing','FirstTouch','FreeKicks','Heading','LongShots','LongThrows','Marking','Passing','Penalties','Tackling','Technique','LeftFoot','RightFoot','Aggression','Anticipation','Bravery','Composure','Concentration','Consistency','Creativity','Decisions','Determination','Dirtiness','Flair','ImportantMatches','Influence','OffTheBall','Positioning','Teamwork','WorkRate','Acceleration','Agility','Balance','InjuryProneness','Jumping','NaturalFitness','Pace','Stamina','Strength','Versatility','AerialAbility','CommandOfArea','Communication','Eccentricity','Handling','Kicking','OneOnOnes','Reflexes','RushingOut','TendencyToPunch','Throwing','Adaptability','Ambition','Controversy','Loyalty','Pressure','Professionalism','Sportsmanship','Temperament']
# playing-data object offset -> attribute (offset = record byte index 12.. -> 0x11..)
PLAY={0x39:'Corners',0x1e:'Crossing',0x1f:'Dribbling',0x20:'Finishing',0x34:'FirstTouch',0x41:'FreeKicks',0x21:'Heading',0x22:'LongShots',0x3c:'LongThrows',0x23:'Marking',0x25:'Passing',0x26:'Penalties',0x27:'Tackling',0x35:'Technique',0x36:'LeftFoot',0x37:'RightFoot',0x4b:'Aggression',0x2f:'Anticipation',0x49:'Bravery',0x52:'Composure',0x53:'Concentration',0x4a:'Consistency',0x28:'Creativity',0x30:'Decisions',0x51:'Determination',0x47:'Dirtiness',0x38:'Flair',0x4d:'ImportantMatches',0x46:'Influence',0x24:'OffTheBall',0x32:'Positioning',0x3a:'Teamwork',0x3b:'WorkRate',0x40:'Acceleration',0x4c:'Agility',0x48:'Balance',0x4e:'InjuryProneness',0x45:'Jumping',0x50:'NaturalFitness',0x44:'Pace',0x43:'Stamina',0x42:'Strength',0x4f:'Versatility',0x2a:'AerialAbility',0x2b:'CommandOfArea',0x2c:'Communication',0x3d:'Eccentricity',0x29:'Handling',0x2d:'Kicking',0x31:'OneOnOnes',0x33:'Reflexes',0x3e:'RushingOut',0x3f:'TendencyToPunch',0x2e:'Throwing'}
PERS=['Adaptability','Ambition','Loyalty','Pressure','Professionalism','Sportsmanship','Temperament','Controversy']
NEG={'Dirtiness','InjuryProneness','Eccentricity','TendencyToPunch','Controversy'}
def load_rtn(path):
    d=open(path,'rb').read(); assert d[:4]==b'ntr.'
    b=d[6:]; return [dict(zip(COLS,struct.unpack('64b',b[r*64:(r+1)*64]))) for r in range(len(b)//64)]
def attrs_from_records(playing, person):
    """playing: 79-byte record (without trailing ids); person: 8 bytes."""
    off={0:0xe,1:0xf,8:0x10}; off.update({12+i:0x11+i for i in range(67)})
    obj={off[k]:v for k,v in enumerate(playing) if k in off}
    a={n:obj[o] for o,n in PLAY.items()}
    a.update(dict(zip(PERS,person)))
    return a
