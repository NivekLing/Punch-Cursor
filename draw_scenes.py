"""The snack bucket and the two zoo backdrops for the window."""
import math, random
from PIL import Image, ImageDraw, ImageFilter

def bucket(out):
    """The keepers' blue plastic bucket, heaped with diced vegetables and fruit."""
    S=4; im=Image.new('RGBA',(320*S,320*S),(0,0,0,0)); d=ImageDraw.Draw(im); r=random.Random(11)
    def P(*pts): return [(x*S,y*S) for x,y in pts]
    def E(x,y,rx,ry,fill,outline=None,w=0):
        d.ellipse([(x-rx)*S,(y-ry)*S,(x+rx)*S,(y+ry)*S],fill=fill,outline=outline,width=w*S)
    blue,dark,light=(96,176,224),(58,130,184),(160,214,244)
    E(160,244,62,12,(0,0,0,60))
    d.polygon(P((90,140),(230,140),(212,236),(108,236)),fill=blue)
    E(160,236,52,11,blue)
    d.polygon(P((94,146),(112,146),(124,236),(112,234)),fill=light+(255,))      # shine
    d.polygon(P((206,146),(228,146),(212,236),(198,240)),fill=dark+(255,))      # shade
    E(160,140,72,21,(70,142,194))                                               # inside
    def cube(x,y,col):
        a=r.uniform(0,1.57); s=r.uniform(6,9)
        pts=[(x+math.cos(a+k*1.571)*s,y+math.sin(a+k*1.571)*s*.82) for k in range(4)]
        d.polygon(P(*pts),fill=col,outline=tuple(int(v*.72) for v in col),width=S)
    foods=[(234,116,34),(246,142,42),(248,224,150),(240,206,110),(206,228,140),(230,240,176),(128,128,62)]
    for _ in range(190):                                                        # the heap
        a=r.uniform(0,6.283); t=math.sqrt(r.random())
        x=160+math.cos(a)*t*60; y=137+math.sin(a)*t*14-(1-t)*14
        col=r.choice(foods); cube(x,y,col)
        if col==(248,224,150) and r.random()<.6: E(x,y-4,5,2,(206,52,46))       # apple skin
    d.arc([88*S,119*S,232*S,161*S],0,180,fill=light,width=9*S)                  # front rim
    d.arc([88*S,119*S,232*S,161*S],180,360,fill=(120,192,234),width=4*S)
    d.arc([84*S,112*S,236*S,212*S],12,168,fill=(196,230,250),width=6*S)         # handle
    for x in (90,230): E(x,160,6,8,dark)
    im.resize((320,320),Image.LANCZOS).save(out/'bucket.png')

def zoo(out,night):
    """Monkey Mountain: rocks, ropes, trees and a sandy floor."""
    W,H=1000,600; r=random.Random(5)
    top,low=((24,30,62),(70,78,118)) if night else ((150,205,238),(226,240,240))
    im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im,'RGBA')
    for y in range(H):
        t=y/H; d.line([(0,y),(W,y)],fill=tuple(int(a+(b-a)*t) for a,b in zip(top,low)))
    if night:
        for _ in range(90):
            x,y=r.randrange(W),r.randrange(230); d.ellipse([x,y,x+2,y+2],fill=(255,255,230,r.randrange(90,230)))
        d.ellipse([820,60,884,124],fill=(250,240,200)); d.ellipse([842,48,906,112],fill=top)
    else:
        for x,y,k in ((180,90,1.1),(640,60,.8),(880,130,.9)):
            for dx,dy,s in ((0,0,44),(46,8,34),(-44,12,30)):
                d.ellipse([x+dx*k-s*k,y+dy*k-s*k*.7,x+dx*k+s*k,y+dy*k+s*k*.7],fill=(255,255,255,190))
    shade=lambda c: tuple(int(v*(.42 if night else 1)+(18 if night else 0)) for v in c)
    for _ in range(120):                                   # trees behind
        x=r.randrange(-40,W+40); y=r.randrange(230,330); s=r.randrange(30,70)
        d.ellipse([x-s,y-s,x+s,y+s],fill=shade(r.choice([(92,140,76),(112,158,82),(76,122,70)])))
    def rock(cx,base,w,h,tone):
        pts=[(cx-w/2,base)]
        for k in range(1,8):
            t=k/8; pts.append((cx-w/2+w*t+r.uniform(-18,18), base-h*math.sin(t*math.pi)**.6*r.uniform(.82,1.08)))
        pts.append((cx+w/2,base)); d.polygon(pts,fill=shade(tone))
        for a,b in zip(pts[1:-1],pts[2:-1]):
            j=r.randrange(-14,16)
            d.polygon([a,b,((a[0]+b[0])/2+r.uniform(-30,30),base-h*.25)],fill=shade(tuple(v+j for v in tone)))
    rock(180,450,420,260,(150,136,120)); rock(830,450,460,300,(140,128,114)); rock(520,455,520,170,(166,150,130))
    for x0,y0,x1,y1 in ((90,215,380,265),(660,190,960,240)):             # ropes and posts
        for x,y in ((x0,y0),(x1,y1)): d.line([(x,y-14),(x,450)],fill=shade((118,86,56)),width=13)
        pts=[(x0+(x1-x0)*t/20, y0+(y1-y0)*t/20+34*math.sin(math.pi*t/20)) for t in range(21)]
        d.line(pts,fill=shade((196,160,106)),width=5)
    for y in range(440,H):
        t=(y-440)/(H-440); d.line([(0,y),(W,y)],fill=shade((int(206-24*t),int(182-28*t),int(140-30*t))))
    for _ in range(500):
        x,y=r.randrange(W),r.randrange(446,H); s=r.randrange(2,7); j=r.randrange(-24,22)
        d.ellipse([x-s,y-s/2,x+s,y+s/2],fill=shade(tuple(v+j for v in (176,154,120))))
    for side in (0,W):                                     # leaves framing the view
        for _ in range(46):
            x=side+r.uniform(-90,90); y=r.uniform(-30,190)-abs(x-side)*.6
            d.ellipse([x-34,y-15,x+34,y+15],fill=shade(r.choice([(70,124,62),(96,150,70),(58,104,56)])))
    im=im.filter(ImageFilter.GaussianBlur(1.6))
    glow=Image.new('L',(W,H),0); ImageDraw.Draw(glow).ellipse([310,200,690,580],fill=120 if night else 90)
    glow=glow.filter(ImageFilter.GaussianBlur(70))         # soft light where Punch stands
    im=Image.composite(Image.new('RGB',(W,H),(255,224,170) if night else (255,250,232)),im,glow)
    im.save(out/('zoo_night.png' if night else 'zoo_day.png'),optimize=True)

def main(out):
    bucket(out); zoo(out,False); zoo(out,True)
