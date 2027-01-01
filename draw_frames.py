"""Paints Punch (a small 3D model, brush-stroked fur) from 8 directions. Needs numpy + Pillow."""
import math, pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import face_paint

OUT = pathlib.Path(__file__).resolve().parent / 'Frames'
N = 640                      # render size, saved at 384
SCALE = N / 200.0            # pixels per model unit
CY = 36                      # model height shown at the image centre
PITCH = math.radians(24)     # camera looks slightly down

# Punch's colours, taken from photos of him
FUR=(118,97,74); FUR_D=(52,40,30); GOLD=(138,109,70); BELLY=(222,208,182)
FACE=(232,178,154); NOSE=(214,140,126); PINK=(208,128,116); HAND=(122,106,96)
EYE=(34,22,14); AMBER=(150,96,38); WHITE=(252,248,240)
# the IKEA orangutan
ORANGE=(178,80,32); CREAM=(228,208,176); PAW=(196,108,76); RING=(232,222,200); SEAM=(112,62,36)
TOY=True
STEPS=16                     # frames in one walking cycle
SNACKS=('apple','banana','potato','carrot','cabbage')
FINDS=('twig','stick')       # things he comes across and plays with
STYLE='real'
GROUND=True
COLOURS={'real':((118,97,74),(138,109,70),(52,40,30)), 'cute':((132,110,84),(160,130,86),(62,50,40))}

def rx(a): c,s=math.cos(a),math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(a): c,s=math.cos(a),math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(a): c,s=math.cos(a),math.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])

class Model:
    def __init__(s): s.parts=[]; s.tex={}
    def ball(s,c,r,col,rot=None,fur=0.0,flat=False):
        if np.isscalar(r): r=(r,r,r)
        s.parts.append((np.array(c,float),np.array(r,float),np.eye(3) if rot is None else rot,col,fur,flat))
    def limb(s,a,m,b,r,col,tip=None,tr=None,fur=0.05):
        a,m,b=map(lambda v:np.array(v,float),(a,m,b))
        for t in np.linspace(0,1,16):
            s.ball((1-t)**2*a+2*t*(1-t)*m+t*t*b, r, col, fur=fur)
        if tip: s.ball(b,(tr,tr*.8,tr*1.15),tip)

# Punch's face, painted in face_paint.py and wrapped onto the head model
FACE_PX=6.5                  # texture pixels per model unit
HS=1.14                      # baby-sized head

def face_texture(eyes,mouth):
    key=(eyes,mouth)
    if key in _faces: return _faces[key]
    im=face_paint.paint(eyes,mouth)
    mask=Image.new('L',im.size,0)
    d=ImageDraw.Draw(mask)
    d.ellipse((36,44,284,336),fill=255)
    mask=mask.filter(ImageFilter.GaussianBlur(17))
    _faces[key]=(np.array(im,float),np.array(mask,float)/255)
    return _faces[key]
_faces={}

def punch_head_real(m,pos,eyes='open',mouth='smile',turn=0,tilt=0,nod=0):
    R=ry(turn)@rz(tilt)@rx(nod-.24); p=np.array(pos,float)
    def at(v): return p+R@(np.array(v,float)*HS)
    def b(v,r,col,fur=0.0,tex=True):
        if tex: m.tex[len(m.parts)]=(p,R,eyes,mouth)
        m.ball(at(v),np.array(r if not np.isscalar(r) else (r,r,r))*HS,col,R,fur)
    b((0,0,-1),(19.5,19.5,17.5),FUR,.12)
    b((0,8,-1),(17.5,12.5,16),GOLD,.17)                      # golden-brown crown
    for k in (-1,1):
        b((k*19.4,3,-4),(5.6,7.4,3),FACE,tex=False); b((k*20.2,3,-2),(3.2,4.8,2),PINK,tex=False)
        b((k*13.5,-7,3),(7,9,8),FUR,.18,tex=False)           # cheek fluff
    b((0,-8.6,11.4),(8.6,7.4,8),FACE)                          # muzzle, standing out
    b((0,-4.5,14),(2.8,5.3,4.4),NOSE)                      # nose ridge
    b((0,-13.6,9.4),(5.6,3.8,5.8),FACE)                       # chin
    for k in (-1,1):
        b((k*6.4,11,11.6),(6,2.2,4.4),FUR,.08)              # brow ridge
        b((k*9.5,-3.5,11),(5,5,6),FACE)                      # cheekbone
    for dx,h,a in ((-10,16,.9),(-6,18.5,.5),(-2,19.5,.15),(2,19.5,-.2),(6,18,-.55),(10,15,-.95)):
        m.ball(at((dx,h,0)),(1.2,5.4,1.2),GOLD,R@rz(a),.12)  # wispy baby hair

def punch_head_cute(m,pos,eyes='open',mouth='smile',turn=0,tilt=0,nod=0):
    R=ry(turn)@rz(tilt)@rx(nod); p=np.array(pos,float)
    def at(v): return p+R@np.array(v,float)
    def b(v,r,col,fur=0.0,flat=False): m.ball(at(v),r,col,R,fur,flat)
    b((0,0,-1),(19.5,19.5,17.5),FUR,.11)
    b((0,8,-1),(17.5,13,16),GOLD,.15)                        # fluffy golden-olive crown
    for k in (-1,1):
        b((k*20.5,1,-3),(6.5,8.5,3.4),FACE); b((k*21,1,-.6),(3.6,5.4,2.2),PINK)
        b((k*13.8,-5,7),(3.6,7,5),(98,78,58),.16)               # dark sideburns
        b((k*14,-10,4),(7,8,8),FUR,.16)                      # cheek fluff
        b((k*6,2,12),(7.8,8,6),FACE)                         # eye area
        if eyes in('open','wide','sad','angry'):
            r=5.0 if eyes=='wide' else 4.6
            b((k*6,2,16.4),(r,r*.94,1.7),(112,70,56),flat=True)
            b((k*6,1.8,17.3),(r*.86,r*.84,1.4),AMBER,flat=True)
            b((k*6,1.8,18.3),(r*.5,r*.55,.9),EYE,flat=True)
            b((k*6-1.3,3.3,19),.95,WHITE,flat=True)
            if eyes in('sad','angry'):                        # slanting lid
                for t in np.linspace(-1,1,9):
                    slope=-k*t*1.8 if eyes=='sad' else k*t*1.8
                    b((k*6+t*4.4,5.6+slope,18.6-t*t*.8),1.25,FACE,flat=True)
        else:
            up=1 if eyes=='happy' else -1
            for t in np.linspace(-1,1,13):
                b((k*6+t*3.8, 1.8+up*(1-t*t)*1.6-up*.8, 18.1-t*t*.5),.75,FUR_D,flat=True)
        lift=1.4 if eyes=='wide' else 0
        for t in np.linspace(0,1,8):                          # soft brow
            mood={'sad':3.0,'angry':-3.4}.get(eyes,0)*(1-t)
            b((k*(1.6+t*8.6), 7.8+lift*(1-t)-t*t*1.4+mood, 16.4-t*3.6+(1.6 if mood else 0)),1.1 if mood else .8,FUR_D if mood else NOSE,flat=bool(mood))
        b((k*1.2,-6.6,19.3),(.55,.75,.5),FUR_D,flat=True)     # nostrils
    b((0,7.5,11),(4.5,5,6),FACE)
    for t in np.linspace(0,1,6): b((0,3-t*8,15.6+t*1.6),2.5+t*.5,NOSE if t>.6 else FACE)
    b((0,-9.5,11.5),(8.6,7.2,7.8),FACE)                      # muzzle
    b((0,-15,8),(6.5,4,6),BELLY,.05)
    if mouth=='open': b((0,-11,18.7),(2.6,2.8,1.4),(118,46,44),flat=True)
    elif mouth=='small': b((0,-10.6,19),(1.5,1.4,.9),(118,46,44),flat=True)
    else:
        for t in np.linspace(-1,1,13):
            wob = math.sin(t*6)*.8 if mouth=='wobble' else .6-t*t*1.8 if mouth=='frown' else t*t*1.0-.4
            b((t*4.4, -10.2+wob, 19.1-t*t*1.5),.45,(130,70,60),flat=True)
    for dx,h,a in ((-9,17,.8),(-5,19,.4),(-1,20,.1),(3,20,-.25),(7,18,-.6),(10,15,-.9)):
        m.ball(at((dx,h,0)),(1.3,5,1.3),GOLD,R@rz(a),.12)    # wispy baby hair

HEADS=[]          # where each head was put, so the app can set a holiday hat on it

def punch_head(*args,**kw):
    HEADS.append((args,kw))
    (punch_head_cute if STYLE=='cute' else punch_head_real)(*args,**kw)

def plush_face(m,c,R,k=1.0):
    """IKEA orangutan: flat stitched eyes and a big cream muzzle."""
    if not TOY: return
    p=np.array(c,float)
    def b(v,r,col,fur=0.0,flat=False): m.ball(p+R@(np.array(v,float)*k),np.array(r if not np.isscalar(r) else (r,r,r))*k,col,R,fur,flat)
    b((0,0,0),(14.5,14,12),ORANGE,.28)
    b((0,9,-1),(11,9,10),ORANGE,.32)
    for d in (-1,1):
        b((d*13.5,-1,0),(3.5,4.5,2),CREAM)
        b((d*5.2,3.2,11.2),(4.6,4.6,1.2),RING,flat=True)
        b((d*5.2,3.2,12.1),(3.3,3.3,.8),SEAM,flat=True)
        b((d*5.1,3.2,12.6),(2.8,2.8,.7),EYE,flat=True)
        b((d*5.1-1,4.3,13.3),.65,WHITE,flat=True)
    b((0,-5.5,9),(10,7.5,7),CREAM)
    for d in (-1,1):
        b((d*1.5,-2.4,16),(.55,.9,.5),SEAM,flat=True)
    for t in np.linspace(-1,1,17): b((t*5.6,-7.4+t*t*1.6,15.8-t*t*2),.45,SEAM,flat=True)

def plush(m,pos,R,k=1.0,arms=True):
    if not TOY: return
    p=np.array(pos,float)
    def at(v): return p+R@(np.array(v,float)*k)
    m.ball(at((0,0,0)),np.array((14.5,19,12))*k,ORANGE,R,.28)
    plush_face(m,at((0,25,2)),R,k)
    for d in (-1,1):
        if arms: m.limb(at((d*11,10,0)),at((d*28,6,3)),at((d*27,-20,5)),4.8*k,ORANGE,PAW,4.8*k,.28)
        m.limb(at((d*8,-13,0)),at((d*19,-24,5)),at((d*18,-27,15)),5.4*k,ORANGE,PAW,5.6*k,.28)

def tail(m,a,c=None,b=None):
    a=np.array(a,float); m.limb(a,a+(0,1,-6),a+(0,3,-10),3.4,FUR,fur=.14)

FULL=False

def sit(m,bob=0,eyes='open',mouth='smile',turn=0,tilt=0,head=(0,55,4),nod=0):
    m.ball((0,23+bob*.4,-2),(22,21,19),FUR,fur=.17)          # round body
    m.ball((0,33+bob*.6,-7),(18.5,18,15),FUR,fur=.17)        # hunched back
    m.ball((0,12,1),(23.5,11.5,20),FUR,fur=.18)              # fluffy bottom that hides his legs
    m.ball((0,42+bob*.7,-8),(17.5,12,13),FUR,fur=.18)       # ruff that joins head and back
    m.ball((0,27+bob*.5,11),(9.5,13,7.5),BELLY,fur=.14)
    for d in (-1,1):
        m.ball((d*15,13,7),(10,10.5,11),FUR,fur=.18)         # thighs, lost in the fur
        m.ball((d*9,3.6,20),(4.6,2.8,4.6),HAND)              # toes peeping out
        for k in (-2.6,0,2.6): m.ball((d*9+k,2.6,24),(1.3,1.3,2),HAND)
    tail(m,(0,9,-17))
    if FULL:                                                 # round, full tummy
        m.ball((0,21+bob*.5,1),(26,19,20),FUR,fur=.17)
        m.ball((0,21+bob*.6,18.5),(16,15.5,14),BELLY,fur=.08)
    punch_head(m,(head[0],head[1]+bob-1.5,head[2]),eyes,mouth,turn,tilt,nod)

def arm(m,d,hand,elbow=None,bob=0):
    sh=(d*11,40+bob,1); m.limb(sh,elbow or (d*24,26,9),hand,4,FUR,HAND,4.4,.09)

def hug(i,**kw):
    m=Model(); b=(0,.7,1.4,.7)[i%4]
    sit(m,b,head=(-4,58,4),tilt=-.1,**kw)
    plush(m,(9,23+b*.5,19),ry(-.2)@rz(-.22),.78,False)
    arm(m,-1,(17,26+b,31),(-20,19,25),b); arm(m,1,(19,34+b,20),(29,36,10),b)
    if TOY: m.limb((-2,34,26),(-18,24,30),(-10,10,32),4,ORANGE,PAW,4.2,.28)
    return m

def upright(m,i,lean=.12,head_turn=0,head_nod=-.04,mouth='smile'):
    """Punch on two legs: short bouncy steps, knees bent, a little side to side."""
    p=2*math.pi*i/STEPS; bob=abs(math.cos(p))*3; sway=math.sin(p)*1.8
    m.ball((sway,35+bob,-3),(14.5,18.5,13.5),FUR,rx(lean),.16)
    m.ball((sway,30+bob,-7),(12.5,12.5,11),FUR,rx(lean),.17)      # round rump
    m.ball((sway,35+bob,5),(9,14,7),BELLY,rx(lean),.14)
    if FULL:
        m.ball((sway,31+bob*.8,1),(18.5,16,15),FUR,rx(lean),.16)
        m.ball((sway,30+bob*.8,14),(13.5,14,13),BELLY,rx(lean),.08)
    for d,ph in ((-1,0),(1,math.pi)):
        sw=math.sin(p+ph); lift=max(0,math.cos(p+ph))*9
        hip=(d*7+sway,25+bob,-5); foot=(d*9,3+lift,-1+sw*13)
        m.limb(hip,(d*13,19+lift,10+sw*6),foot,5.6,FUR,fur=.16)
        m.ball((foot[0],foot[1],foot[2]+5),(4.4,2.8,8),HAND)
    punch_head(m,(sway,63.5+bob,8.5),'open',mouth,head_turn,math.sin(p)*.06,head_nod)
    return p,bob

def reach(m,p,bob):
    """The free arm points ahead and pumps up and down."""
    lift=math.sin(p)
    m.limb((-11,46+bob,2),(-21,39+bob+lift*7,17),(-15,47+bob+lift*14,33),3.8,FUR,HAND,4.4,.11)

def drag(i,point=False,carrying_stick=False):
    """Holds the orangutan by one arm and hauls it along face down behind him."""
    m=Model(); p,bob=upright(m,i,.24 if point else .21,head_nod=.05)
    tail(m,(0,23+bob,-12))
    sw=math.sin(p)
    if carrying_stick: raised_stick(m,p,bob)
    elif point: reach(m,p,bob)
    else: m.limb((-11,46+bob,2),(-22,34,9+sw*4),(-13,38+bob+sw*4,21),3.8,FUR,HAND,4.4,.11)
    pull=max(0,math.sin(2*p-1.3))              # each step tugs, then the weight catches up
    grip=(19,25+bob*.6,-20+pull*3)
    toy_lying(m,11,pull*1.2,math.sin(p-1.4),grip,pull*3.5)
    m.limb((11,46+bob,0),(25,34+bob*.8,-9),grip,3.8,FUR,HAND,4.6,.11)
    return m

def toy_lying(m,X,j,sw,grip,slide=0):
    first=len(m.parts)
    m.ball((X,11+j,-49),(14.5,10.5,19.5),ORANGE,rx(-.12),.3)
    plush_face(m,(X-2,13+j,-35),ry(1.35)@rz(-.55),.82)
    m.limb((X+10,17+j,-42),(27,18,-28),grip,4.8,ORANGE,PAW,4.6,.3)
    m.limb((X-10,12,-43),(X-24,5,-36),(X-25,4,-20),4.6,ORANGE,PAW,4.8,.3)
    for d in (-1,1):
        m.limb((X+d*8,11+j,-60),(X+d*14,7,-70),(X+d*13+sw*3.5,4,-81),5.2,ORANGE,PAW,5.6,.3)
    m.parts[first:]=[(c+np.array((0,0,slide)),r,R,col,fur,flat) for c,r,R,col,fur,flat in m.parts[first:]]

def toy_alone():
    m=Model(); toy_lying(m,11,0,0,(24,6,-17))
    m.parts=[(c+np.array((-11,0,50)),r,R,col,fur,flat) for c,r,R,col,fur,flat in m.parts]
    return m

def solo(i,point=False,carrying_stick=False):
    """No toy: arms bent up in front and pumping, as in the videos."""
    m=Model(); p,bob=upright(m,i,.2 if point else .1)
    tail(m,(0,23+bob,-12))
    sw=math.sin(p)
    if carrying_stick: raised_stick(m,p,bob)
    elif point: reach(m,p,bob)
    else: m.limb((-11,46+bob,2),(-22,35+bob-sw*3,7),(-12,44+bob+sw*8,20),3.8,FUR,HAND,4.4,.11)
    m.limb((11,46+bob,2),(22,35+bob+sw*3,7),(12,44+bob-sw*8,20),3.8,FUR,HAND,4.4,.11)
    return m

def carry(i):
    """Clutches the orangutan to his chest and waddles; its legs trail."""
    m=Model(); p,bob=upright(m,i,.05,head_nod=.08)
    tail(m,(0,23+bob,-13))
    sw=math.sin(p)
    plush(m,(5,25+bob*.6,19),rz(.3+sw*.06)@rx(-.12),.86,False)
    m.limb((16,31+bob,19),(30,24,20),(28,9+sw*3,23),4.4,ORANGE,PAW,4.6,.3)
    arm(m,1,(14,34+bob,31),(29,36,13),bob); arm(m,-1,(3,45+bob,32),(-26,33,17),bob)
    return m

# sitting poses without the toy
def look(i,eyes='open'):
    m=Model(); b=(0,.7,1.4,.7)[i%4]
    sit(m,b,eyes=eyes,head=(0,57,4),turn=(0,.3,0,-.3)[i%4])
    arm(m,-1,(-6,15,22),(-22,24,14),b); arm(m,1,(6,15,22),(22,24,14),b); return m

def tap_solo(i):
    m=Model(); sit(m,(0,2,1)[i],eyes='happy' if i==1 else 'open',mouth='open' if i==1 else 'smile',tilt=-.1)
    arm(m,-1,((-22,34,18),(-34,80,8),(-30,56,15))[i],((-26,25,12),(-34,51,6),(-30,35,10))[i])
    arm(m,1,(15,7,18)); return m

def scared_solo(i):
    m=Model(); j=(-1.5,1.5,-1,1)[i]
    sit(m,0,eyes='wide',mouth='wobble',head=(j,53,4),tilt=j*.04)
    arm(m,-1,(11,33,20),(-22,24,20)); arm(m,1,(-11,28,22),(22,21,22)); return m

def groom_solo(i):
    m=Model(); d=(0,3,0,-3)[i]
    sit(m,0,eyes='happy' if i%2 else 'open',mouth='small',tilt=.14+d*.015,head=(-1,55,4))
    arm(m,1,(21,60+d,10),(30,40,14)); arm(m,-1,(-6,15,22),(-22,24,14)); return m

def sleep_solo(i):
    m=Model(); b=(0,1,2,1)[i]
    m.ball((-6,15+b*.6,-4),(22,15+b,16),FUR,fur=.11)
    punch_head(m,(6,21+b*.5,13),'closed','small',tilt=-.3,nod=.08)
    tail(m,(-24,9,-9))
    m.limb((-6,22,9),(4,2,33),(20,8,28),4,FUR,HAND,4.4,.11)
    m.ball((-22,4,13),(8,4,7),HAND)
    return m

def tap(i):
    m=Model(); sit(m,(0,2,1)[i],eyes='happy' if i==1 else 'open',mouth='open' if i==1 else 'smile',tilt=-.1)
    plush(m,(31,21,-2),ry(-.5),.76)
    arm(m,-1,((-22,34,18),(-34,80,8),(-30,56,15))[i],((-26,25,12),(-34,51,6),(-30,35,10))[i])
    arm(m,1,(15,7,18)); return m

def scared(i):
    m=Model(); j=(-1.5,1.5,-1,1)[i]
    sit(m,0,eyes='wide',mouth='wobble',head=(-9+j,53,2),tilt=.18+j*.02)
    plush(m,(9+j,28,17),ry(-.25)@rz(-.05),.94,False)
    arm(m,-1,(23,26,30),(-18,17,30)); arm(m,1,(16,43,30),(32,40,16))
    return m

def groom(i):
    m=Model(); d=(0,3,0,-3)[i]
    sit(m,0,mouth='small',turn=.5,tilt=d*.02,head=(-4,55,4))
    plush(m,(31,21,8),ry(-.55),.8)
    arm(m,1,(31+d,46,21),(24,27,21)); arm(m,-1,(21-d,40,26),(-4,21,28)); return m

def sleep(i):
    m=Model(); b=(0,1,2,1)[i]
    m.ball((-12,15+b*.6,-4),(22,15+b,16),FUR,fur=.09)
    plush(m,(20,12,4),ry(-.15)@rz(-1.45),.86,False)
    punch_head(m,(0,23+b*.5,15),'closed','small',tilt=-.35,nod=.08)
    tail(m,(-28,8,-9),(-44,2,17),(-12,3,26))
    m.limb((-12,22,9),(-6,2,33),(20,8,28),4,FUR,HAND,4.4,.09)
    m.ball((-29,4,11),(8,4,7),HAND)
    return m

# ---------- version 2.5 poses ----------

def run(i,toy=True):
    """On all fours, the way young macaques hurry. The orangutan rides on his back."""
    m=Model(); p=2*math.pi*i/8; bob=math.sin(p)*3.5
    m.ball((0,27+bob,-6),(12,12.5,21),FUR,rx(-.1*math.cos(p)),.11)
    m.ball((0,22+bob,0),(8.5,8,14),BELLY,fur=.1)
    for d,off in ((-1,0),(1,.5)):
        a=p+off
        front=math.sin(a); lift=max(0,math.cos(a))*11
        m.limb((d*8,27+bob,9),(d*13,17+lift*.6,11+front*7),(d*9,3+lift,13+front*17),4.6,FUR,fur=.11)
        m.ball((d*9,3+lift,17+front*17),(4.4,2.8,6.5),HAND)
        b=a+math.pi*.85
        back=math.sin(b); lift=max(0,math.cos(b))*11
        m.limb((d*9,26+bob,-20),(d*16,20+lift*.6,-14+back*7),(d*11,3+lift,-20+back*17),5.2,FUR,fur=.11)
        m.ball((d*11,3+lift,-16+back*17),(4.4,2.8,6.5),HAND)
    tail(m,(0,32+bob,-27))
    if toy and TOY: plush(m,(2,43+bob*.5+abs(math.sin(p))*2,-9),ry(.15)@rx(.95+.1*math.sin(p-1)),.55)
    punch_head(m,(0,45+bob*.8,22),'open','small' if i%4<2 else 'smile',0,math.sin(p)*.04,-.05)
    return m

def run_solo(i): return run(i,False)

def climb(i,toy=True):
    """Hand over hand up a wall. Drawn from behind."""
    m=Model(); p=2*math.pi*i/8; sw=math.sin(p); sway=sw*2.5
    m.ball((sway,38,-2),(13,19,11),FUR,rz(sw*.08),.11)
    for d in (-1,1):
        reach_=sw*d
        m.limb((d*10+sway,49,0),(d*27,56+reach_*7,6),(d*17,75+reach_*13,9),4.2,FUR,HAND,4.8,.11)
        m.limb((d*8+sway,27,-1),(d*27,26-reach_*5,3),(d*17,9-reach_*11,9),5,FUR,HAND,5,.11)
    tail(m,(sway,22,-12))
    if toy and TOY: plush(m,(sway+8,35+abs(sw)*2,-15),ry(math.pi)@rz(sw*.18),.55)
    punch_head(m,(sway,68,3),'open','smile',sw*.22,sw*.05,-.25)
    return m

def climb_solo(i): return climb(i,False)

def struggle(i,toy=True):
    """Picked up: he kicks and waves to get free."""
    m=Model(); p=2*math.pi*i/8; a=math.sin(p); b=math.cos(p)
    m.ball((a*2,37,-2),(12.5,18,11),FUR,rz(a*.12),.11)
    m.ball((a*2,36,4),(9,14.5,7),BELLY,rz(a*.12),.12)
    for d in (-1,1):
        m.limb((d*10,48,2),(d*30,48+d*a*16,12),(d*31+b*4,56+d*a*22,20),3.9,FUR,HAND,4.5,.11)
        m.limb((d*7+a*2,24,-3),(d*22,18+d*b*9,14),(d*13+d*a*8,7+d*b*13,8+d*b*12),4.8,FUR,fur=.11)
        m.ball((d*13+d*a*8,6+d*b*13,13+d*b*12),(4.4,3,7),HAND)
    tail(m,(a*3,21,-11))
    punch_head(m,(a*2.5,65,7),'wide','open' if i%4<2 else 'wobble',a*.3,a*.16,.02)
    if toy and TOY: plush(m,(19+a*3,19+b*3,9),rz(-.5+a*.35),.6)
    return m

def struggle_solo(i): return struggle(i,False)

def cheer(i,toy=True):
    """Got it back! Both arms in the air, bouncing."""
    m=Model(); p=2*math.pi*i/8; hop=abs(math.sin(p))*5; a=math.sin(p)
    sit(m,hop,eyes='happy',mouth='open' if i%4<2 else 'smile',tilt=a*.13,head=(a*2,56,4))
    for d in (-1,1): arm(m,d,(d*(27+a*d*5),76+hop+a*d*7,8),(d*31,49+hop,11),hop)
    if toy and TOY: plush(m,(27,18+hop*.3,-6),ry(-.5)@rz(a*.12),.68)
    return m

def cheer_solo(i): return cheer(i,False)

def wave(i,toy=True):
    """Goodbye: one hand waving."""
    m=Model(); p=2*math.pi*i/8; a=math.sin(p)
    sit(m,0,eyes='happy' if i in(3,4) else 'open',mouth='open' if i%4<2 else 'smile',tilt=-.12+a*.03,head=(2,56,4))
    arm(m,-1,(-32+a*9,70-abs(a)*3,14),(-32,42,14)); arm(m,1,(8,15,21),(23,24,14))
    if toy and TOY:
        plush(m,(24,21,8),ry(-.35),.7,False)
        arm(m,1,(27,30,22),(27,27,17))
    return m

def wave_solo(i): return wave(i,False)

def food(m,kind,c,i=0):
    """A snack at c; i counts the bites taken."""
    x,y,z=c
    if kind=='apple':
        r=(8,7.6,7.2,6.8,6.3,5.9,5.5,5)[i]
        for dx in (-2.2,2.2): m.ball((x+dx,y,z),(r*.78,r,r*.8),(196,34,40))
        m.ball((x-r*.45,y+r*.35,z+r*.72),(1.6,2.2,.8),(246,150,130),flat=True)
        m.ball((x+.6,y+r+1.6,z),(.8,3,.8),(94,62,36),rz(-.25))
        m.ball((x+4,y+r+2,z),(3.4,1.5,2),(86,148,52),rz(.45))
        for bx,by in ((r*.55,1.5),(r*.3,-2.5),(-r*.5,-1))[:i//2]:
            m.ball((x+bx,y+by,z+r*.66),(2.6,2.3,1.5),(246,226,170),flat=True)
    elif kind=='banana':
        n=16-i
        for t in np.linspace(-1,1,17)[:n]:
            r=3.9-abs(t)**3*2
            m.ball((x+t*13,y+t*t*7-3,z),r,(246,206,60))
        m.ball((x-13.6,y+4.6,z),1.6,(110,80,34))
        if i: m.ball((x-13+(n-1)*13/8,y+((n-1)/8-1)**2*7-3,z),3.6,(252,236,188))
    elif kind=='potato':
        k=1-i*.055
        m.ball((x,y,z),(12*k,6.6*k,6.4*k),(150,58,78),rz(.18))
        m.ball((x-10*k,y-2*k,z),(4*k,3.2*k,3.2*k),(132,48,70),rz(.18))
        if i: m.ball((x+10*k,y+2*k,z),(3.4,4.8*k,4.8*k),(240,186,76),rz(.18))
        for dx,dy in ((-4,2),(3,-2),(6,3)): m.ball((x+dx*k,y+dy*k,z+6.2*k),(.8,.5,.4),(104,36,52),flat=True)
    elif kind=='carrot':                       # a handful of diced carrot
        bits=((-5,-1,0),(3,1,1),(-1,5,-1),(7,-3,0),(-8,4,0),(2,-5,2),(9,4,-1),(-2,-2,4))
        for k,(dx,dy,dz) in enumerate(bits[:8-i//2*2]):
            m.ball((x+dx,y+dy,z+dz),(3.2,2.9,3),(232,112,32) if k%3 else (246,140,44),rz(k*.7))
    elif kind=='cabbage':                      # a torn leaf or two
        k=1-i*.07
        for dx,dy,a,col in ((-4,0,.5,(196,220,130)),(4,2,-.4,(214,232,150)),(0,-3,.1,(232,240,180))):
            m.ball((x+dx*k,y+dy*k,z+dy*.2),(9*k,6.5*k,2.2),col,rz(a))
        m.limb((x-6*k,y-5*k,z+2),(x,y,z+3),(x+6*k,y+4*k,z+2),.6,(244,248,214),fur=0)

def twig(m,a,b,i=0):
    """A thin new shoot with small leaves, the kind he likes to chew."""
    a=np.array(a,float); b=np.array(b,float); mid=(a+b)/2+np.array((0,3,0))
    m.limb(a,mid,b,.8,(126,146,66),fur=0)
    along=((.18,1.1),(.34,-1.0),(.52,.8),(.68,-.9),(.82,.6),(.94,-.3),(1.0,.2))
    for t,ang in along[:7-i//2]:               # fewer leaves as he nibbles
        p=(1-t)**2*a+2*t*(1-t)*mid+t*t*b
        out=np.array((-np.sin(ang)*3.4,np.cos(ang)*3.4*(1 if ang>0 else -1),.6))
        m.ball(p+out,(3.6,1.7,.7),(108,166,58) if t<.6 else (146,194,76),rz(ang))

def stick(m,a,b):
    """A thick bit of branch: a toy, not a snack."""
    a=np.array(a,float); b=np.array(b,float); d=b-a; mid=(a+b)/2+np.array((1.5,1.5,0))
    m.limb(a,mid,b,2.3,(122,88,56),fur=0)
    q=a+d*.62
    m.limb(q,q+np.array((4,5,0)),q+np.array((6,10,0)),1.3,(122,88,56),fur=0)
    m.ball(b,(2.5,2.5,2.5),(186,150,104))
    for off in ((8,12,0),(4.5,13,1)): m.ball(q+np.array(off),(3.8,2,1),(104,158,58),rz(.6))

def chew(i,toy=True):
    """Sitting with a shoot, nibbling along it."""
    m=Model(); up=i%2
    sit(m,(0,.5,0,.5)[i%4],eyes='happy' if i in(2,3,6) else 'open',mouth='small' if up else 'smile',
        tilt=(0,.06,.02,-.04)[i%4],nod=.06)
    if toy and TOY: plush(m,(32,20,-4),ry(-.5),.77)
    shift=(i%4)*1.2
    hand=(-7+shift,39+up,28); other=(5+shift,45-up,28)
    arm(m,-1,hand,(-23,27,17)); arm(m,1,other,(22,28,17))
    twig(m,(-21+shift,28+up,31),(7+shift,48-up,31),i)
    for dx,dy,a in ((-13,31,1.9),(-7,35,-1.7),(-17,28,2.4)):
        m.ball((dx+shift,dy-4,32),(1.9,6.2,.7),(98,154,56),rz(a*.3))
    return m

def chew_solo(i): return chew(i,False)

def swing(i,toy=True):
    """Swinging the thick stick about."""
    m=Model(); p=2*math.pi*i/8; a=math.sin(p)
    sit(m,abs(a)*2,eyes='happy' if i in(2,6) else 'open',mouth='open' if i%4<2 else 'smile',tilt=-a*.09)
    if toy and TOY: plush(m,(33,20,-6),ry(-.5),.72)
    hand=np.array((-25+a*9,44+math.cos(p)*14,22))
    arm(m,-1,tuple(hand),(-30,34,14)); arm(m,1,(6,15,22),(22,24,14))
    ang=1.9+a*1.1
    d=np.array((math.cos(ang),math.sin(ang),.12))
    stick(m,hand-d*9,hand+d*30)
    return m

def swing_solo(i): return swing(i,False)

def stickrun(i,toy=True):
    """Running about on two legs with the stick held up."""
    if toy: return drag(i,carrying_stick=True)
    return solo(i,carrying_stick=True)

def stickrun_solo(i): return stickrun(i,False)

def raised_stick(m,p,bob):
    hand=np.array((-24,50+bob+math.sin(p)*5,14))
    m.limb((-11,46+bob,2),(-23,38+bob,8),tuple(hand),3.8,FUR,HAND,4.4,.11)
    stick(m,hand+np.array((2,-9,-2)),hand+np.array((-9,29,6)))

def eat(i,kind='apple',toy=True):
    m=Model(); up=i%2==1
    sit(m,(0,.8,0,.8)[i%4],eyes='happy' if up else 'open',mouth='small' if up else 'open',
        nod=.09 if up else 0,tilt=(0,.04,0,-.04)[i%4])
    if toy and TOY: plush(m,(32,20,-4),ry(-.5),.77)
    y=43 if up else 30; z=29 if up else 26
    for d in (-1,1): arm(m,d,(d*8,y-4,z),(d*23,23,18))
    food(m,kind,(0,y,z+4),i)
    return m

def snack(kind):
    m=Model()
    if kind=='twig': twig(m,(-20,31,0),(20,40,0))
    elif kind=='stick': stick(m,(-22,31,0),(20,40,0))
    else: food(m,kind,(0,36,0))
    return m

def brush(img,m,V,depth):
    """Short strokes anchored to the model, so the fur does not shimmer between frames."""
    layer=Image.new('RGBA',(N,N),(0,0,0,0)); draw=ImageDraw.Draw(layer)
    src=np.array(img)
    for index,(c,r,R,col,fur,flat) in enumerate(m.parts):
        if not fur: continue
        rng=np.random.default_rng(index)
        area=(r[0]*r[1]+r[1]*r[2]+r[0]*r[2])/3
        count=int(max(9,area*.75))
        u=rng.normal(size=(count,3)); u/=np.linalg.norm(u,axis=1,keepdims=True)
        M=V@R
        P=V@(c-np.array((0,CY,0)))+(u*r)@M.T
        n=(u/r)@M.T; n/=np.linalg.norm(n,axis=1,keepdims=True)
        flow=V@np.array((0,-1,-.45))
        t=flow-n*(n@flow)[:,None]; t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-6
        jitter=rng.uniform(.72,1.34,count); length=rng.uniform(1.6,3.8,count)*(1+fur*1.5)
        for k in range(count):
            if n[k,2]<-.05: continue
            x=int(N/2+P[k,0]*SCALE); y=int(N/2-P[k,1]*SCALE)
            if not (0<=x<N and 0<=y<N) or P[k,2]<depth[y,x]-1.1 or src[y,x,3]<200: continue
            colour=tuple(int(min(255,v*jitter[k])) for v in src[y,x,:3])
            v=(t[k]+n[k]*.3)*length[k]*SCALE
            draw.line([(x,y),(x+v[0],y-v[1])],fill=colour+(185,),width=3)
            if col in (FUR,GOLD) and n[k,2]<.55:          # at the edge: fine hairs sticking out
                for turn_ in (-.55,.05,.45):
                    ex,ey=n[k,0]+turn_*n[k,1], n[k,1]-turn_*n[k,0]-.25
                    far=(2.6+jitter[k]*2.2)*SCALE
                    draw.line([(x,y),(x+ex*far,y-ey*far)],fill=colour+(150,),width=2)
    return Image.alpha_composite(img,layer)

def relief(x,y):
    """Depth of the face in model units: brow and muzzle stand out, eyes sit back."""
    g=lambda cx,cy,sx,sy: np.exp(-(((x-cx)/sx)**2+((y-cy)/sy)**2))
    sockets=g(-5.3,5,3.2,2.6)+g(5.3,5,3.2,2.6)
    z=(4.2*g(0,-10,6,5.5)+2.2*g(0,-3,1.7,6)+1.5*g(0,10.5,9,2.4)-2.6*sockets
       +1.1*(g(-5.3,5,1.7,1.4)+g(5.3,5,1.7,1.4))+1.2*(g(-9,-2,3,4)+g(9,-2,3,4))-.9*g(0,-14,4.5,.7))
    return z,sockets

def render(m,yaw):
    V=rx(PITCH)@ry(yaw)
    color=np.zeros((N,N,3)); depth=np.full((N,N),-1e9); detail=np.zeros((N,N),bool); ident=np.zeros((N,N))
    furry=np.zeros((N,N),bool); profile=np.zeros((N,N),bool)
    light=np.array((-.45,.65,.62)); light/=np.linalg.norm(light)
    for index,(c,r,R,col,fur,flat) in enumerate(m.parts):
        M=V@R; centre=V@(c-np.array((0,CY,0)))
        ext=np.sqrt((M**2)@(r**2))
        x0=max(0,int(N/2+(centre[0]-ext[0])*SCALE)); x1=min(N,int(N/2+(centre[0]+ext[0])*SCALE)+2)
        y0=max(0,int(N/2-(centre[1]+ext[1])*SCALE)); y1=min(N,int(N/2-(centre[1]-ext[1])*SCALE)+2)
        if x0>=x1 or y0>=y1: continue
        X,Y=np.meshgrid((np.arange(x0,x1)+.5-N/2)/SCALE, (N/2-np.arange(y0,y1)-.5)/SCALE)
        o=np.stack((X-centre[0],Y-centre[1],np.full(X.shape,500-centre[2])),-1)
        oo=(o@M)/r; d=(np.array((0,0,-1.))@M)/r
        A=d@d; B=oo@d; C=(oo*oo).sum(-1)-1; disc=B*B-A*C
        hit=disc>0
        t=(-B-np.sqrt(np.where(hit,disc,0)))/A
        z=500-t
        front=hit&(z>depth[y0:y1,x0:x1])
        if not front.any(): continue
        P=oo+t[...,None]*d
        n=(P/r)@M.T; n/=np.linalg.norm(n,axis=-1,keepdims=True)
        base=np.array(col,float)
        if flat: shade=np.broadcast_to(base,P.shape)
        else:
            lam=np.clip((n@light+.55)/1.55,0,1)[...,None]
            rim=np.clip(1-n[...,2],0,1)[...,None]**3
            shade=base*(.55+.57*lam)+rim*38
            if fur:  # streaky fur grain that sticks to the model
                q=P*r
                g=np.sin(q[...,0]*2.1+np.sin(q[...,1]*.9)*2)*np.sin(q[...,2]*2.3+q[...,1]*.7)
                shade=shade*(1+fur*g[...,None])
        skin=np.zeros(X.shape,bool); side=np.zeros(X.shape)
        if index in m.tex:
            hp,hR,eyes,mouth=m.tex[index]
            h=(P*r)@R.T+c                                    # world point
            h=(h-hp)@hR/HS                                   # head coordinates
            paint,mask=face_texture(eyes,mouth)
            u=np.clip(160+h[...,0]*FACE_PX,0,318.9); v=np.clip(160-(h[...,1]-5)*FACE_PX,0,358.9)
            x_,y_=u.astype(int),v.astype(int); fx,fy=(u-x_)[...,None],(v-y_)[...,None]
            sample=(paint[y_,x_]*(1-fx)*(1-fy)+paint[y_,x_+1]*fx*(1-fy)
                    +paint[y_+1,x_]*(1-fx)*fy+paint[y_+1,x_+1]*fx*fy)
            w=mask[y_,x_]*np.clip((h[...,2]-3)/7,0,1)
            x,y=h[...,0],h[...,1]
            z0,sockets=relief(x,y)
            gx=(relief(x+.25,y)[0]-z0)/.25; gy=(relief(x,y+.25)[0]-z0)/.25
            local=n@(V@hR)                                   # normal in head coordinates
            local=local-.75*np.stack((gx,gy,np.zeros_like(gx)),-1)
            local/=np.linalg.norm(local,axis=-1,keepdims=True)
            bumped=local@(V@hR).T
            lit_=np.clip((bumped@light+.45)/1.45,0,1)[...,None]
            turn_away=np.clip(bumped[...,2],0,1)[...,None]
            lit=sample*(.64+.66*lit_)*(.84+.16*turn_away)*(1-.08*np.clip(sockets,0,1)[...,None])+16
            # In profile the front-on painting smears, so paint the
            # side of the face: clean pink skin and a bright eye.
            sideways=np.abs((n@(V@hR))[...,0])
            facing=np.clip(np.abs((V@hR)[2,2]),0,1)          # 1 when he looks straight at you
            side=np.clip((sideways-.5)/.25,0,1)*np.clip((.92-facing)/.3,0,1)
            z_=h[...,2]
            pink=np.array((212,160,142),float)*(.62+.5*lit_)
            lit=lit*(1-side[...,None])+pink*side[...,None]
            eye=(((y-5)/2.3)**2+((z_-12.6)/2.1)**2<1)&(side>.5)
            lit[eye]=(66,40,24) if eyes in('open','wide','sad','angry') else (120,78,66)
            if eyes in('open','wide','sad','angry'):
                lit[(((y-5.9)/.8)**2+((z_-13.1)/.8)**2<1)&(side>.5)]=(255,246,232)
            # nostril and mouth line, so the muzzle reads from the side
            nostril=(((y+5.6)/1.0)**2+((z_-18.6)/1.5)**2<1)
            lips=(np.abs(y-(-11.6+(z_-17)*.12))<.55)&(z_>11.5)
            lit[(side>.5)&(nostril|lips)]=(112,66,54)
            shade=shade*(1-w[...,None])+lit*w[...,None]
            skin=w>.55
        color[y0:y1,x0:x1][front]=shade[front]
        depth[y0:y1,x0:x1][front]=z[front]
        detail[y0:y1,x0:x1][front]=(skin|flat)[front]
        ident[y0:y1,x0:x1][front]=sum(col)
        furry[y0:y1,x0:x1][front]=bool(fur) and col in (FUR,GOLD,BELLY)
        profile[y0:y1,x0:x1][front]=(skin&(side>.5))[front]
    alpha=(depth>-1e8)
    # soft inner edges where one part overlaps another
    d=np.where(alpha,depth,0); edge=np.zeros_like(alpha)
    for ax in (0,1):
        for s in (2,-2):
            edge|=alpha&(np.roll(alpha,s,ax))&((np.roll(d,s,ax)-d)>5)
    color[edge&~furry&~profile]*=.62
    color[edge&furry&~profile]*=.86
    rgba=np.dstack((np.clip(color,0,255),alpha*255)).astype(np.uint8)
    body=brush(Image.fromarray(rgba,'RGBA'),m,V,depth)
    body.paste(Image.fromarray(rgba,'RGBA'),(0,0),Image.fromarray((detail*255).astype(np.uint8)))
    # canvas grain
    grain=np.random.default_rng(7).integers(0,255,(N//5,N//5)).astype(np.uint8)
    grain=np.array(Image.fromarray(grain).resize((N,N),Image.BICUBIC),float)/255
    px=np.array(body,float); px[...,:3]*=(.91+.18*grain)[...,None]
    body=Image.fromarray(np.clip(px,0,255).astype(np.uint8),'RGBA')
    line=Image.new('RGBA',(N,N),(40,26,18,0))
    line.putalpha(Image.fromarray((alpha*255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).point(lambda v:int(v*.55)))
    ground=Image.new('RGBA',(N,N),(0,0,0,0))
    gd=ImageDraw.Draw(ground)
    for c,r,R,col,fur,flat in m.parts:           # shadow follows whatever touches the floor
        p=V@(np.array((c[0],0,c[2]))-np.array((0,CY,0)))
        if GROUND and c[1]<34:
            x=N/2+p[0]*SCALE; y=N/2-p[1]*SCALE; w=r[0]*SCALE*1.25
            gd.ellipse((x-w,y-w*.45,x+w,y+w*.45),fill=(20,16,14,75))
    ground=ground.filter(ImageFilter.GaussianBlur(10))
    return Image.alpha_composite(Image.alpha_composite(ground,line),body)

def save(img,name):
    small=img.convert('RGBa').resize((320,320),Image.LANCZOS).convert('RGBA')
    small.quantize(256,method=Image.FASTOCTREE).save(OUT/f'{name}.png',optimize=True)

def zzz(img,i):
    d=ImageDraw.Draw(img)
    for k in range(3):
        t=(i+k*1.33)%4; x=390+t*34; y=240-t*42; s=22+t*7
        for w,c in ((14,(255,255,255,255)),(7,(80,104,180,255))):
            d.line([(x,y),(x+s,y),(x,y+s),(x+s,y+s)],fill=c,width=w,joint='curve')
    return img

def job(item):
    global TOY,STYLE,FUR,GOLD,FUR_D,GROUND,PITCH,FULL
    name,fn,args,yaw,toy,z,style=item
    TOY,STYLE=toy,style
    FULL=name.removeprefix('c_').startswith('f_')
    FUR,GOLD,FUR_D=COLOURS[style]
    prop=fn in(piece,snack)
    GROUND=not(prop or fn in(climb,climb_solo,struggle,struggle_solo,broom,panic)); PITCH=0 if prop else math.radians(24)
    img=render(fn(*args),yaw)
    if z is not None: img=zzz(img,z)
    save(img,name)

def wake(i):
    """Stretch and yawn, rub one eye, then look around."""
    m=Model()
    eyes=('closed','closed','closed','open')[i]
    sit(m,(0,2,0,0)[i],eyes=eyes,mouth='open' if i<2 else 'small',head=(0,56+(0,2,0,1)[i],4),tilt=(.1,.16,-.1,0)[i])
    if i<2:
        for d in (-1,1): arm(m,d,(d*30,66+i*10,6),(d*30,44,12))
    elif i==2:
        arm(m,-1,(-7,58,27),(-25,36,24)); arm(m,1,(6,15,22),(22,24,14))
    else:
        arm(m,-1,(-6,15,22),(-22,24,14)); arm(m,1,(6,15,22),(22,24,14))
    plush(m,(33,19,-4),ry(-.5),.74)
    return m

def stuffed(i,toy=True):
    """Ate too much: flat on his back, tummy in the air, fast asleep."""
    m=Model(); b=(0,1,2,1)[i]
    if toy and TOY: plush(m,(20,14,-22),ry(-.15)@rz(-1.45),.72,False)
    m.ball((2,11,0),(25,11,17),FUR,fur=.16)                   # back on the ground
    m.ball((7,23+b*.6,-1),(19,18+b,15),FUR,fur=.16)           # the full tummy, up in the air
    m.ball((7,28+b*.9,3),(15.5,18+b*1.3,13),BELLY,fur=.07)
    punch_head(m,(-27,19,6),'closed','open' if i==2 else 'small',tilt=.75,nod=-.45)
    for d,(x,z) in enumerate(((30,14),(33,-4))):              # feet flopped out
        m.limb((18,12,z*.4),(27,19-d*3,z*.8),(x,10,z),5,FUR,fur=.14)
        m.ball((x+2,11,z),(4,5.5,4),HAND,rz(-.4))
    m.limb((-12,19,11),(-7,36,20),(5,44+b*2,15),4,FUR,HAND,4.4,.11)     # a hand on his tummy
    m.limb((-14,17,-6),(-16,8,16),(-4,4,26),4,FUR,HAND,4.4,.11)
    tail(m,(25,6,-10))
    return m

def stuffed_solo(i): return stuffed(i,False)

def piece(kind):
    """Parts of the toy, moved by physics inside the app."""
    m=Model()
    if kind=='head': plush_face(m,(0,36,0),np.eye(3),1.0)
    elif kind=='body': m.ball((0,36,0),(13.5,18,11),ORANGE,fur=.3); m.ball((0,33,6),(9,12,6),ORANGE,fur=.34)
    elif kind=='limb': m.limb((0,25,0),(0,36,0),(0,47,0),5,ORANGE,fur=.3)
    else:
        m.ball((0,36,0),(5.6,6.4,4.4),PAW)
        for d in (-3.4,0,3.4): m.ball((d,30.5,1),(1.7,3,2),PAW)
    return m

def watch(i,toy=True):
    """Sitting with his head tipped back, watching the fireworks."""
    m=Model(); b=(0,1,1.8,1)[i%4]
    sit(m,b,eyes=('open','wide','happy','wide')[i%4],mouth=('small','open','open','smile')[i%4],
        head=(0,58,2),nod=-.36,tilt=(0,.06,0,-.06)[i%4])
    if i%4==2:
        for d in (-1,1): arm(m,d,(d*31,68,10),(d*29,43,11),b)
        if toy: plush(m,(33,19,-4),ry(-.5),.74)
    else:
        arm(m,-1,(-6,15,22),(-22,24,14),b); arm(m,1,(6,15,22),(22,24,14),b)
        if toy: plush(m,(33,19,-4),ry(-.5),.74)
    return m

def watch_solo(i): return watch(i,False)

def seated(i,toy,eyes,mouth,head=(0,56,4),turn=0,tilt=0,nod=0,bob=0):
    """Sitting, with the orangutan leaning beside him. Arms are added by the caller."""
    m=Model(); sit(m,bob,eyes=eyes,mouth=mouth,head=head,turn=turn,tilt=tilt,nod=nod)
    if toy: plush(m,(34,19,-6),ry(-.5),.72)
    return m

def knees(m,b=0,left=True,right=True):
    if left: arm(m,-1,(-6,15,22),(-22,24,14),b)
    if right: arm(m,1,(6,15,22),(22,24,14),b)

def moodsad(i,toy=True):
    b=(0,.4,.8,.4)[i]
    m=seated(i,toy,'sad','frown',head=(0,50+b,9),nod=.16,tilt=(.05,.07,.09,.07)[i],bob=b-1)
    knees(m,b-2); return m

def moodangry(i,toy=True):
    b=(0,1.6,0,1.6)[i]
    m=seated(i,toy,'angry','frown',head=(0,55,5),turn=(.34,.38,-.34,-.38)[i],nod=.05,bob=b)
    for d in (-1,1): arm(m,d,(-d*11,28+b+d*2,27),(d*27,28,15),b)          # arms folded
    return m

def moodhappy(i,toy=True):
    hop=(0,9,14,7)[i]
    m=seated(i,toy,'happy','open' if i%2 else 'smile',head=(0,56,4),tilt=(-.12,0,.12,0)[i],nod=-.08)
    if i%2:
        for d in (-1,1): arm(m,d,(d*29,66,12),(d*30,40,10))
    else:
        for d in (-1,1): arm(m,d,(d*17,38,25),(d*29,29,12))
    m.parts=[(c+np.array((0,hop,0)),*rest) for c,*rest in m.parts]
    m.tex={k:(p+np.array((0,hop,0)),*rest) for k,(p,*rest) in m.tex.items()}
    return m

def smile(i,toy=True):
    m=seated(i,toy,'happy','open' if i in(1,2) else 'smile',tilt=(-.1,-.18,-.1,-.02)[i],bob=(0,1,1.5,.5)[i])
    for d in (-1,1): arm(m,d,(d*10,34,25),(d*27,28,13))
    return m

def belly(i,toy=True):
    """On his back, paws waving, asking to be noticed."""
    m=Model(); s=(0,1,0,-1)[i]
    if toy: plush(m,(22,14,-24),ry(-.15)@rz(-1.45),.7,False)
    m.ball((2,11,0),(24,11,17),FUR,fur=.16)
    m.ball((6,21,0),(18,14,14),FUR,fur=.16)
    m.ball((6,26,4),(14,12,12),BELLY,fur=.07)
    punch_head(m,(-27,22,7),'happy' if i%2 else 'open','open' if i%2 else 'smile',tilt=.62+s*.12,nod=-.3)
    for d,(x,z) in enumerate(((30,13),(32,-5))):
        up=8+(s if d else -s)*6
        m.limb((17,14,z*.4),(30,34,z*.8),(28+s*3*(1 if d else -1),30+up,z),5,FUR,fur=.14)
        m.ball((28+s*3*(1 if d else -1),31+up,z),(4,5,4),HAND)
    m.limb((-10,18,11),(-12,44,22),(-8+s*4,42-s*6,19),4,FUR,HAND,4.4,.11)
    m.limb((-2,22,13),(4,48,20),(6-s*4,44+s*6,18),4,FUR,HAND,4.4,.11)
    tail(m,(25,6,-10))
    return m

def scratch(i,toy=True):
    s=(0,1,0,1,0,1,0,1)[i]
    m=seated(i,toy,'closed' if 1<i<7 else 'open','small' if 1<i<7 else 'smile',tilt=.22+s*.03,head=(-2,55,4))
    knees(m,0,left=False)
    arm(m,-1,(-23-s*2,57+s*6,14),(-36,38,10))
    return m

def yawn(i,toy=True):
    open_=(0,1,2,3,3,2,1,0)[i]
    m=seated(i,toy,'closed' if open_>1 else 'open',('smile','small','open','open')[open_],
             head=(0,55+open_*.8,4),nod=-open_*.07,bob=open_*.5)
    if open_<2: knees(m)
    else:
        for d in (-1,1): arm(m,d,(d*(24+open_*3),48+open_*7,8),(d*30,34,8))
    return m

def peek(i,toy=True):
    """Looks one way and the other, ears pricked."""
    turn=(0,.35,.7,.45,0,-.45,-.7,-.3)[i]
    m=seated(i,toy,'wide' if i in(2,6) else 'open','small' if i in(2,6) else 'smile',
             head=(turn*5,57,5),turn=turn,tilt=turn*.12)
    knees(m); return m

def shake(i,toy=True):
    s=(0,1,-1,1,-1,1,-1,0)[i]
    m=seated(i,toy,'closed' if s else 'open','smile',head=(s*3,55,4),tilt=s*.2,turn=s*.16,bob=abs(s))
    knees(m); return m

STRAW=(196,152,66); WOOD=(124,82,44)
def broom_stick(m,y,tilt=0):
    for t in np.linspace(-1,1,70): m.ball((0,y+tilt*t,t*46),2.4,WOOD,fur=.05)
    for k in range(-3,4):
        for h in (-1,0,1):
            m.limb((0,y-tilt,-44),(k*2.6,y-tilt+h*3,-56),(k*4.4,y-tilt+h*6-2,-70),1.7,STRAW,fur=.18)
    m.ball((0,y-tilt,-45),(4.4,4.4,2.6),(150,52,40))

def broom(i,toy=True):
    """Astride a broom, leaning into the wind."""
    m=Model(); b=(0,2,3,1)[i]; flap=(0,1,0,-1)[i]
    broom_stick(m,28+b,2)
    m.ball((0,41+b,-6),(14.5,17,14),FUR,rx(.35),.17)
    m.ball((0,40+b,4),(9,13,7),BELLY,rx(.35),.12)
    for d in (-1,1):
        foot=(d*15,11+b+d*flap*2,3-flap*3)
        m.limb((d*8,31+b,-7),(d*18,25+b,9),foot,5.4,FUR,fur=.16)
        m.ball((foot[0],foot[1],foot[2]+4),(4.2,2.8,7),HAND)
        m.limb((d*10,49+b,0),(d*17,35+b,15),(d*3,31+b,25),3.8,FUR,HAND,4.4,.11)
    m.limb((0,32+b,-18),(flap*5,40+b,-32),(flap*8,52+b,-34),3.2,FUR,fur=.14)
    punch_head(m,(0,64+b,11),'happy' if i in(1,2) else 'open','open' if i in(1,2) else 'smile',0,flap*.05,-.06)
    if toy: plush(m,(0,45+b,-28),rz(flap*.12),.56)
    return m

def panic(i,toy=True):
    """Going much too fast: hanging on underneath, and very nearly not."""
    m=Model(); s=(0,1,0,-1)[i]; slip=i==2
    broom_stick(m,66,(3,5,2,-2)[i])
    m.ball((s*6,27,-2),(14,17,13),FUR,rz(s*.22),.2)
    m.ball((s*6,27,8),(8.5,12,7),BELLY,rz(s*.22),.14)
    punch_head(m,(s*4,48,9),'wide','open',s*.12,s*.22+(.25 if slip else 0),-.16)
    m.limb((8+s*4,36,0),(17,52,10),(4,67,10),3.8,FUR,HAND,4.6,.16)
    if slip: m.limb((-8+s*4,36,2),(-30,46,12),(-36,62,12),3.8,FUR,HAND,4.6,.16)
    else: m.limb((-8+s*4,36,0),(-17,52,14),(-4,67,18),3.8,FUR,HAND,4.6,.16)
    for d in (-1,1):
        kick=d*(1 if i%2 else -1)
        foot=(d*(18+kick*5)+s*12,7+kick*8,-4-kick*8)
        m.limb((d*7+s*8,18,-3),(d*22+s*9,16,6),foot,5.2,FUR,fur=.2)
        m.ball(foot,(4.4,3,6),HAND)
    if toy: plush(m,(s*-3,62,-30),rx(-.7)@rz(s*.4),.54)
    return m

MOODS=('moodsad','moodangry','moodhappy','smile','belly')
IDLES=('scratch','yawn','peek','shake')

def jobs():
    out=[]
    for name in MOODS+IDLES:
        fn=globals()[name]
        for i in range(4 if name in MOODS else 8):
            out+=[(f'{name}_{i}',fn,(i,),0,True,None),(f'{name}solo_{i}',fn,(i,False),0,False,None)]
    for d in range(8):
        for i in range(4):
            for name,fn in (('broom',broom),('panic',panic)):
                out+=[(f'{name}{d}_{i}',fn,(i,),d*math.pi/4,True,None),(f'{name}solo{d}_{i}',fn,(i,False),d*math.pi/4,False,None)]
    for d in range(8):
        yaw=d*math.pi/4
        for i in range(STEPS):
            out+=[(f'drag{d}_{i}',drag,(i,),yaw,True,None),(f'point{d}_{i}',drag,(i,True),yaw,True,None),
                  (f'carry{d}_{i}',carry,(i,),yaw,True,None),
                  (f'solo{d}_{i}',solo,(i,),yaw,False,None),(f'solopoint{d}_{i}',solo,(i,True),yaw,False,None)]
        for i in range(STEPS):
            out+=[(f'stickrun{d}_{i}',stickrun,(i,),yaw,True,None),(f'stickrunsolo{d}_{i}',stickrun_solo,(i,),yaw,False,None)]
        for i in range(8):
            out+=[(f'run{d}_{i}',run,(i,),yaw,True,None),(f'runsolo{d}_{i}',run_solo,(i,),yaw,False,None)]
        for i in range(4):
            out+=[(f'hug{d}_{i}',hug,(i,),yaw,True,None),(f'look{d}_{i}',look,(i,),yaw,False,None)]
    for i in range(3):
        out+=[(f'tap_{i}',tap,(i,),0,True,None),(f'tapsolo_{i}',tap_solo,(i,),0,False,None)]
    for i in range(8):
        out+=[(f'climb_{i}',climb,(i,),math.pi,True,None),(f'climbsolo_{i}',climb_solo,(i,),math.pi,False,None)]
        for name,fn,fs in (('struggle',struggle,struggle_solo),('cheer',cheer,cheer_solo),('wave',wave,wave_solo),
                           ('chew',chew,chew_solo),('swing',swing,swing_solo)):
            out+=[(f'{name}_{i}',fn,(i,),0,True,None),(f'{name}solo_{i}',fs,(i,),0,False,None)]
        for kind in SNACKS:
            out+=[(f'eat{kind}_{i}',eat,(i,kind),0,True,None),(f'eat{kind}solo_{i}',eat,(i,kind,False),0,False,None)]
    for i in range(4):
        for name,fn,fs in (('scared',scared,scared_solo),('groom',groom,groom_solo)):
            out+=[(f'{name}_{i}',fn,(i,),0,True,None),(f'{name}solo_{i}',fs,(i,),0,False,None)]
        out+=[(f'sleep_{i}',sleep,(i,),0,True,i),(f'sleepsolo_{i}',sleep_solo,(i,),0,False,i)]
        out+=[(f'watch_{i}',watch,(i,),0,True,None),(f'watchsolo_{i}',watch_solo,(i,),0,False,None)]
        out+=[(f'wake_{i}',wake,(i,),0,True,None),(f'wakesolo_{i}',wake,(i,),0,False,None)]
    out+=[('blink_0',lambda_blink,(),0,True,None),('blinksolo_0',lambda_blink_solo,(),0,False,None)]
    # the same walking, sitting and eating again with a full tummy
    plump=[('f_'+j[0],)+j[1:] for j in out
           if j[0].startswith(('drag','hug','look','eat','blink')) or (j[0].startswith('solo') and not j[0].startswith('solopoint'))]
    out+=plump
    for i in range(4):
        out+=[(f'stuffed_{i}',stuffed,(i,),0,True,i),(f'stuffedsolo_{i}',stuffed_solo,(i,),0,False,i)]
    return out

def all_jobs():
    out=[(f'part_{k}',piece,(k,),0,True,None,'real') for k in ('head','body','limb','paw')]
    out+=[(f'snack_{k}',snack,(k,),0,True,None,'real') for k in SNACKS+FINDS]
    for style,prefix in (('real',''),('cute','c_')):
        for name,fn,args,yaw,toy,z in jobs():
            out.append((prefix+name,fn,args,yaw,toy,z,style))
    return out

def lambda_blink(): return hug(0,eyes='closed')
def lambda_blink_solo(): return look(0,eyes='closed')

if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    OUT.mkdir(exist_ok=True)
    for f in OUT.glob('*.png'): f.unlink()
    with ProcessPoolExecutor() as pool: list(pool.map(job,all_jobs(),chunksize=4))
    import draw_scenes
    draw_scenes.main(OUT)
