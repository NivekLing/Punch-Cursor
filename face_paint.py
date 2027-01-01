"""Punch's realistic face, painted from nothing but shapes and colours (no photograph).
320x360, eyes level at y=160, between-eyes point at (160,160)."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

K=3                                   # painted large, then shrunk
W,H=320,360

def _mask(draw,blur):
    m=Image.new('L',(W*K,H*K),0); draw(ImageDraw.Draw(m))
    return m.filter(ImageFilter.GaussianBlur(blur*K)) if blur else m

def _fill(im,colour,draw,blur=0,alpha=1.0):
    m=_mask(draw,blur).point(lambda v:int(v*alpha))
    im.paste(Image.new('RGB',im.size,colour),(0,0),m)

def S(*v): return [x*K for x in v]
def oval(cx,cy,rx,ry): return lambda d: d.ellipse(S(cx-rx,cy-ry,cx+rx,cy+ry),fill=255)
def poly(pts): return lambda d: d.polygon([(x*K,y*K) for x,y in pts],fill=255)

def _hairs(d,rng,count,cx,cy,rx,ry,colours,length,width,flow):
    for _ in range(count):
        a=rng.uniform(0,2*math.pi); r=math.sqrt(rng.uniform(0,1))
        x=cx+math.cos(a)*rx*r; y=cy+math.sin(a)*ry*r
        ang=flow(x,y)+rng.normal(0,.22); n=length*rng.uniform(.6,1.4)
        col=colours[rng.integers(len(colours))]
        d.line(S(x,y,x+math.cos(ang)*n,y+math.sin(ang)*n),fill=col,width=max(1,int(width*K)))

def paint(eyes='open',mouth='smile'):
    rng=np.random.default_rng(11)
    im=Image.new('RGB',(W*K,H*K),(116,92,64))
    out=lambda x,y: math.atan2(y-190,x-160)                 # fur flows away from the face
    d=ImageDraw.Draw(im)
    _hairs(d,rng,5200,160,180,170,190,[(92,72,48),(128,104,70),(158,134,92),(66,52,36),(180,160,122)],17,.9,out)
    for x in (77,243):                                      # dark sideburns
        _fill(im,(54,36,22),oval(x,205,29,60),13,.95)
    d=ImageDraw.Draw(im)
    for x in (77,243):
        _hairs(d,rng,330,x,205,27,58,[(26,18,14),(44,32,24),(70,52,36)],13,.8,out)

    # the bare pink face: two eye rounds, a narrow cheek and a rounded muzzle
    def face(d):
        oval(122,160,46,40)(d); oval(198,160,46,40)(d)
        poly([(92,178),(228,178),(212,250),(108,250)])(d)
        oval(160,262,60,52)(d)
    _fill(im,(198,142,128),face,5)
    _fill(im,(236,184,150),oval(123,160,34,30),8,.95)      # pale rings round the eyes
    _fill(im,(236,184,150),oval(197,160,34,30),8,.95)
    _fill(im,(218,144,136),poly([(150,150),(170,150),(174,238),(146,238)]),8,.7)   # nose bridge
    _fill(im,(214,156,146),oval(160,262,42,30),14,.9)
    _fill(im,(214,178,170),oval(160,300,44,22),7,.95)       # pale chin
    for x in (108,212):
        _fill(im,(222,156,124),oval(x,218,20,22),14,.55)    # a little colour in the cheeks
        _fill(im,(150,106,94),oval(x+(8 if x<160 else -8),250,9,30),9,.4)

    # mottled skin
    noise=rng.normal(0,1,(H*K//6,W*K//6))
    fine=rng.normal(0,1,(H*K//2,W*K//2))
    g=lambda a: np.array(Image.fromarray(((a*40)+128).clip(0,255).astype(np.uint8)).resize((W*K,H*K),Image.BICUBIC),float)-128
    skin=np.array(_mask(face,6),float)[...,None]/255
    px=np.array(im,float)+(g(noise)*.16+g(fine)*.11)[...,None]*skin
    im=Image.fromarray(px.clip(0,255).astype(np.uint8))

    for s_ in (-1,1):                                       # shadow either side of the nose
        _fill(im,(150,100,92),poly([(160+s_*9,156),(160+s_*17,188),(160+s_*22,228),(160+s_*13,230),(160+s_*8,190)]),4,.55)
    _fill(im,(230,168,156),poly([(156,152),(164,152),(168,236),(152,236)]),3,.75)

    # eyes
    for x,side in ((125.5,-1),(194.5,1)):
        _fill(im,(150,96,84),oval(x,157,25,19),6,.55)       # socket shade
        d=ImageDraw.Draw(im)
        if eyes in ('closed','happy'):
            _fill(im,(212,166,152),oval(x,160,21,15),3)
            d=ImageDraw.Draw(im)
            if eyes=='closed': d.arc(S(x-18,147,x+18,170),25,155,fill=(66,40,32),width=4*K)
            else: d.arc(S(x-18,155,x+18,178),205,335,fill=(66,40,32),width=4*K)
        else:
            big=1.1 if eyes=='wide' else 1.0
            ex,ey=20*big,17.5*big
            def almond(d,grow=0,x=x,side=side):                  # rounded, outer corner a touch higher
                pts=[]
                for a in np.linspace(0,2*math.pi,60):
                    u=math.cos(a); v=math.sin(a)
                    pts.append((x+u*(ex+grow), 160+v*(ey+grow)*(1-.12*u*u)-side*u*1.8))
                d.polygon([(px_*K,py_*K) for px_,py_ in pts],fill=255)
            _fill(im,(240,180,154),lambda d: almond(d,6),2.5,.9)     # pink lids
            _fill(im,(112,66,36),lambda d: almond(d,1.6),.8)          # thin dark rim
            ball=Image.new('RGB',im.size,(150,96,40)); bd=ImageDraw.Draw(ball)
            r=17.5*big
            bd.ellipse(S(x-r,160-r,x+r,160+r),fill=(62,38,20))
            bd.ellipse(S(x-r+2.4,162-r,x+r-2.4,156+r),fill=(114,74,34))
            bd.ellipse(S(x-r*.58,160-r*.58,x+r*.58,160+r*.58),fill=(132,94,56))
            flecks=Image.new('RGB',im.size,0); fm=Image.new('L',im.size,0)
            fd=ImageDraw.Draw(flecks); md=ImageDraw.Draw(fm)
            for _ in range(130):                                     # mottled olive and warm brown
                a=rng.uniform(0,2*math.pi); rr=r*math.sqrt(rng.uniform(.04,.8)); q=rng.uniform(1,2.8)
                col=[(128,84,32),(108,74,34),(84,52,22),(148,110,62),(102,60,24),(122,96,56)][rng.integers(6)]
                box=S(x+math.cos(a)*rr-q,160+math.sin(a)*rr-q,x+math.cos(a)*rr+q,160+math.sin(a)*rr+q)
                fd.ellipse(box,fill=col); md.ellipse(box,fill=200)
            ball.paste(flecks,(0,0),fm)
            ball=ball.filter(ImageFilter.GaussianBlur(1.6*K)).point(lambda v:int(v*.98))
            soft=Image.new('L',im.size,0); ImageDraw.Draw(soft).ellipse(S(x-6.4,153.6,x+6.4,166.4),fill=255)
            ball.paste(Image.new('RGB',im.size,(28,17,10)),(0,0),soft.filter(ImageFilter.GaussianBlur(1.3*K)))
            im.paste(ball,(0,0),_mask(almond,.8))
            _fill(im,(52,34,24),poly([(x-ex,159),(x-ex*.7,148),(x,142),(x+ex*.7,148),(x+ex,159),(x+ex*.5,149),(x,146),(x-ex*.5,149)]),1.8,.55)
            d=ImageDraw.Draw(im)
            d.ellipse(S(x-2,150.6,x+6,156.4),fill=(240,238,236))
        d=ImageDraw.Draw(im)
        d.arc(S(x-26,136,x+26,184),208,332,fill=(150,98,86),width=int(2.4*K))   # upper lid crease
        d.arc(S(x-23,146,x+23,184),40,140,fill=(168,114,100),width=int(1.6*K))
        d.arc(S(x-27,150,x+27,194),55,125,fill=(180,128,112),width=K)

    if eyes in ('sad','angry'):                              # heavy slanting lids
        for x,side in ((125.5,-1),(194.5,1)):
            inner,outer=x-side*25,x+side*25
            low_in,low_out=(146,162) if eyes=='sad' else (164,145)
            _fill(im,(206,146,124),poly([(inner,132),(outer,132),(outer,low_out),(inner,low_in)]),1.5)
            d=ImageDraw.Draw(im)
            d.line(S(inner,low_in,outer,low_out),fill=(74,42,32),width=int(3.6*K))
    # nose
    _fill(im,(234,134,120),oval(160,239,19,14),6,.9)
    _fill(im,(255,214,196),oval(160,232,7,6),4,.7)
    for s in (-1,1):
        _fill(im,(108,52,44),poly([(160+s*4,246),(160+s*7,240),(160+s*12,237),(160+s*11,241),(160+s*7,246)]),.9)
    d=ImageDraw.Draw(im)
    d.line(S(160,248,160,268),fill=(166,112,98),width=int(1.6*K))
    for s in (-1,1):
        d.arc(S(160+s*14-12,226,160+s*14+12,252),300 if s>0 else 180,360 if s>0 else 240,fill=(166,110,96),width=int(1.5*K))

    _fill(im,(132,52,44),oval(163,243,4,3.4),1.2,.85)
    d=ImageDraw.Draw(im)
    for s_ in (-1,1):                                       # creases under the eyes and by the muzzle
        for k in range(4):
            d.arc(S(160+s_*35-30,138+k*6,160+s_*35+30,196+k*7),55,125,fill=(186,122,100),width=K)
        for k in range(9):
            x0=160+s_*rng.uniform(16,34); y0=198+k*6+rng.normal(0,2)
            d.line(S(x0,y0,x0+s_*rng.uniform(10,22),y0+rng.uniform(4,11)),fill=(184,124,104),width=K)

    # mouth
    lip=(138,86,82)
    if mouth=='frown':
        d=ImageDraw.Draw(im)
        d.line([((160+t*27)*K,(279+t*t*13)*K) for t in np.linspace(-1,1,40)],fill=(104,56,54),width=int(4*K),joint='curve')
    elif mouth in ('open','small'):
        rx_,ry_=(14,13) if mouth=='open' else (7,6)
        _fill(im,(96,38,36),oval(160,283,rx_,ry_),1)
        _fill(im,(170,84,82),oval(160,283+ry_*.45,rx_*.6,ry_*.35),2)
    else:
        d=ImageDraw.Draw(im)
        pts=[]
        for t in np.linspace(-1,1,40):
            y=283+(math.sin(t*7)*2.4 if mouth=='wobble' else -(t*t)*4+1)
            pts.append(((160+t*35)*K,y*K))
        d.line(pts,fill=lip,width=int(2.6*K),joint='curve')
        _fill(im,(202,126,114),oval(160,288,17,4),3,.6)
    _fill(im,(168,118,102),oval(160,296,18,4),4,.45)

    _fill(im,(44,32,26),poly([(62,142),(92,104),(134,96),(160,108),(188,96),(236,104),(264,150),(226,122),(196,120),(172,132),(160,142),(146,132),(122,120),(92,124)]),7,.93)
    for x_,pts in ((0,[(92,166),(108,190),(104,232),(114,262),(96,290),(62,262),(56,190)]),
                   (1,[(228,166),(212,190),(218,232),(208,262),(232,296),(276,258),(270,180)])):
        _fill(im,(50,32,20),poly(pts),10,.88)
    d=ImageDraw.Draw(im)
    for s_ in (-1,1):
        _hairs(d,rng,260,160+s_*66,126,50,22,[(36,26,20),(56,40,28),(88,66,42)],17,.7,
               lambda x,y: math.atan2(y-170,x-160))
    _hairs(d,rng,700,160,64,96,40,[(160,124,72),(128,100,62),(96,76,52),(188,160,112)],20,.7,
           lambda x,y: math.atan2(y-175,x-160))
    _hairs(d,rng,420,34,222,34,104,[(214,196,166),(190,168,136),(160,136,104)],20,.7,
           lambda x,y: math.atan2(y-150,x-160))
    # soft hairs over the edges, the brow tuft, and a few fine whiskers
    _fill(im,(44,36,36),poly([(128,100),(192,100),(170,138),(160,154),(150,138)]),6,.95)
    d=ImageDraw.Draw(im)
    for s in (-1,1):                                        # dark line of the brow
        _fill(im,(74,50,36),poly([(160+s*4,136),(160+s*30,121),(160+s*62,134),(160+s*62,141),(160+s*30,130),(160+s*6,146)]),3,.8)
    d=ImageDraw.Draw(im)
    _hairs(d,rng,520,160,104,108,30,[(84,64,42),(128,100,62),(166,134,82),(62,46,32)],17,.8,
           lambda x,y: math.atan2(y-170,x-160))
    for s in (-1,1):
        _hairs(d,rng,170,160+s*83,198,9,62,[(92,70,48),(128,102,70),(60,44,32)],11,.6,
               lambda x,y,s=s: math.pi*(.5-s*.28))
    for _ in range(70):
        x=rng.uniform(122,198); y=rng.uniform(262,310)
        d.line(S(x,y,x+rng.normal(0,2),y+rng.uniform(3,7)),fill=(222,200,178),width=1)
    _fill(im,(56,36,22),poly([(70,146),(94,112),(132,108),(160,118),(188,108),(226,112),(252,150),(222,134),(196,132),(176,140),(160,154),(144,140),(124,132),(96,134)]),4,.93)
    d=ImageDraw.Draw(im)
    for s_ in (-1,1):
        _hairs(d,rng,200,160+s_*46,121,40,13,[(30,21,17),(48,34,25),(74,54,34)],13,.6,
               lambda x,y: math.atan2(y-175,x-160))
    d=ImageDraw.Draw(im)
    _hairs(d,rng,60,160,134,11,17,[(168,156,150),(196,186,178),(130,116,108)],11,.45,
           lambda x,y: -math.pi/2+(x-160)*.05)
    d=ImageDraw.Draw(im)
    for s_ in (-1,1):                                       # ragged fur edges on the sideburns
        _hairs(d,rng,240,160+s_*78,214,24,62,[(24,17,13),(40,28,20),(62,44,30)],10,.6,
               lambda x,y,s_=s_: math.pi*(.5-s_*.22))
    if eyes in ('sad','angry'):                              # brows that say how he feels
        d=ImageDraw.Draw(im)
        for s_ in (-1,1):
            inner,outer=((104,136) if eyes=='sad' else (150,108))
            d.line(S(160+s_*10,inner,160+s_*34,(inner+outer)/2-3,160+s_*64,outer),fill=(38,25,18),width=int(8*K),joint='curve')
    im=im.resize((W,H),Image.LANCZOS)
    px=np.array(im,float)/255                               # same lift and sharpening as before
    px=np.clip((px**.86)*np.array((1.03,1.0,.99)),0,1)
    return Image.fromarray((px*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.55)).filter(ImageFilter.UnsharpMask(2,90,2))
