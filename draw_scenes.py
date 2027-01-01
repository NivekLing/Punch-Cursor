"""The snack bucket and the two zoo backdrops for the window."""
import math, random
from PIL import Image, ImageDraw, ImageFilter

def bucket(out):
    """A cartoon blue bucket full of diced food. The app draws the handle, so it can move."""
    S=4; W=320; im=Image.new('RGBA',(W*S,W*S),(0,0,0,0)); d=ImageDraw.Draw(im); r=random.Random(11)
    def P(pts): return [(x*S,y*S) for x,y in pts]
    def box(x,y,rx,ry): return [(x-rx)*S,(y-ry)*S,(x+rx)*S,(y+ry)*S]
    cx,top,base,wt,wb,ry=160,122,250,94,68,26
    ink,blue,light,dark=(22,54,104),(66,152,232),(128,196,250),(44,116,196)
    d.ellipse(box(cx,base+8,wb+14,12),fill=(0,0,0,55))
    d.ellipse(box(cx,base,wb+5,20),fill=ink)                                   # outline
    d.polygon(P([(cx-wt-5,top),(cx+wt+5,top),(cx+wb+5,base),(cx-wb-5,base)]),fill=ink)
    d.ellipse(box(cx,base,wb,15),fill=blue)
    d.polygon(P([(cx-wt,top),(cx+wt,top),(cx+wb,base),(cx-wb,base)]),fill=blue)
    d.polygon(P([(cx-wt+14,top+20),(cx-wt+34,top+24),(cx-wb+28,base+4),(cx-wb+12,base)]),fill=light)
    d.polygon(P([(cx+wt-30,top+22),(cx+wt,top+4),(cx+wb,base),(cx+wb-24,base+10)]),fill=dark)
    d.ellipse(box(cx,top,wt+9,ry+8),fill=ink)
    d.ellipse(box(cx,top,wt+4,ry+3),fill=light)
    d.ellipse(box(cx,top+2,wt-7,ry-6),fill=(30,82,150))
    def cube(x,y,col):
        a=r.uniform(0,1.57); s=r.uniform(9,13)
        q=[(x+math.cos(a+k*1.571)*s,y+math.sin(a+k*1.571)*s*.74) for k in range(4)]
        d.polygon(P(q),fill=col)
        d.line(P(q+[q[0],q[1]]),fill=tuple(int(v*.55) for v in col),width=int(1.8*S),joint='curve')
    foods=[(244,128,36),(252,222,120),(176,214,90),(222,60,54),(252,160,56)]
    heap=[]
    for _ in range(80):
        a=r.uniform(0,6.283); t=math.sqrt(r.random())
        x=cx+math.cos(a)*t*(wt-22); y=top+2+math.sin(a)*t*(ry-10)-(1-t*t)*24
        heap.append((y,x,r.choice(foods)))
    for y,x,col in sorted(heap): cube(x,y,col)
    d.arc(box(cx,top,wt+4,ry+3),8,172,fill=light,width=9*S)                    # near lip
    d.arc(box(cx,top,wt+9,ry+8),0,180,fill=ink,width=5*S)
    for x in (cx-wt-1,cx+wt+1):
        d.ellipse(box(x,top+4,11,11),fill=ink); d.ellipse(box(x,top+4,7,7),fill=(240,244,250))
    im.resize((W,W),Image.LANCZOS).save(out/'bucket.png')

def costumes(out):
    """Holiday hats and a cape. Each hat sits on the point (128, 196) of a 256 square;
    the cape hangs from (128, 40)."""
    S=4
    def canvas():
        im=Image.new('RGBA',(256*S,256*S),(0,0,0,0)); return im,ImageDraw.Draw(im)
    def P(*p): return [(x*S,y*S) for x,y in p]
    def E(d,x,y,rx,ry,fill): d.ellipse([(x-rx)*S,(y-ry)*S,(x+rx)*S,(y+ry)*S],fill=fill)
    def save(im,name): im.resize((256,256),Image.LANCZOS).save(out/name,optimize=True)
    # Christmas: red cap flopping over, white fur brim and bobble
    im,d=canvas()
    d.polygon(P((56,190),(78,122),(112,76),(150,62),(186,78),(212,122),(220,160),(196,150),(176,116),(190,188)),fill=(196,32,40))
    d.polygon(P((56,190),(78,122),(112,76),(150,62),(112,100),(92,188)),fill=(226,58,60))
    r=random.Random(3)
    for x in range(52,196,9): E(d,x,190+r.uniform(-2,2),13,14,(238,240,244))
    for x in range(56,192,9): E(d,x,187+r.uniform(-2,2),10,10,(255,255,255))
    E(d,216,164,21,21,(230,232,238)); E(d,212,160,16,16,(255,255,255))
    save(im,'hat_santa.png')
    # New Year: striped party hat with a pom-pom
    im,d=canvas()
    d.polygon(P((70,196),(128,50),(186,196)),fill=(250,196,52))
    for a,b in ((72,94),(118,142),(166,188)):
        t0,t1=(a-50)/146,(b-50)/146
        d.polygon(P((128-58*t0,a),(128+58*t0,a-8),(128+58*t1,b-8),(128-58*t1,b)),fill=(66,120,226))
    E(d,128,196,60,11,(232,72,112))
    for k in range(9):
        a=k*math.pi*2/9; E(d,128+math.cos(a)*11,50+math.sin(a)*11,9,9,(232,72,112))
    E(d,128,50,11,11,(252,110,140))
    save(im,'hat_party.png')
    # Halloween: crooked witch hat
    im,d=canvas()
    E(d,128,192,104,24,(48,30,70)); E(d,128,187,98,18,(74,48,104))
    d.polygon(P((74,188),(104,108),(128,58),(176,38),(206,58),(164,70),(156,112),(182,188)),fill=(60,38,90))
    d.polygon(P((74,188),(104,108),(128,58),(140,80),(112,188)),fill=(84,56,122))
    d.polygon(P((84,164),(172,162),(182,188),(74,188)),fill=(244,132,34))
    d.rectangle([116*S,164*S,140*S,186*S],outline=(255,214,80),width=5*S)
    save(im,'hat_witch.png')
    # Lunar New Year: red festive cap with gold trim and a tassel
    im,d=canvas()
    d.pieslice([62*S,108*S,194*S,264*S],180,360,fill=(206,36,36))
    d.pieslice([74*S,116*S,150*S,250*S],180,270,fill=(230,62,52))
    d.rounded_rectangle([58*S,176*S,198*S,200*S],radius=11*S,fill=(240,188,52))
    for x in range(72,190,22): E(d,x,188,5,5,(206,36,36))
    E(d,128,106,17,17,(240,188,52)); E(d,123,101,6,6,(255,232,150))
    d.line(P((140,106),(180,118),(196,150)),fill=(240,188,52),width=5*S,joint='curve')
    for dx in (-7,0,7): d.line(P((196,150),(196+dx,184)),fill=(226,56,40),width=5*S)
    save(im,'hat_lunar.png')
    # Halloween cape: purple outside, orange lining, scalloped hem
    im,d=canvas()
    hem=[(34,204),(66,188),(96,214),(128,196),(160,214),(190,188),(222,204)]
    d.polygon(P((90,40),(166,40),(196,110),*hem[::-1],(60,110)),fill=(72,40,110))
    d.polygon(P((90,40),(112,44),(86,196),(66,188),(34,204),(60,110)),fill=(236,122,34))
    d.polygon(P((166,40),(144,44),(170,196),(190,188),(222,204),(196,110)),fill=(236,122,34))
    d.polygon(P((90,40),(112,38),(128,56),(144,38),(166,40),(152,62),(128,66),(104,62)),fill=(52,28,82))
    E(d,128,60,9,9,(255,208,70))
    save(im,'cape.png')
    # Lunar New Year: a red collar with a gold coin, pinned at (128, 60)
    im,d=canvas()
    d.polygon(P((70,46),(104,40),(128,58),(152,40),(186,46),(166,84),(128,96),(90,84)),fill=(212,34,34))
    d.line(P((70,46),(104,40),(128,58),(152,40),(186,46)),fill=(250,200,60),width=9*S,joint='curve')
    d.line(P((90,84),(128,96),(166,84)),fill=(250,200,60),width=7*S,joint='curve')
    E(d,128,104,22,22,(250,200,60)); E(d,128,104,15,15,(255,226,130)); d.rectangle([122*S,98*S,134*S,110*S],fill=(196,140,30))
    save(im,'collar.png')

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
    bucket(out); costumes(out); zoo(out,False); zoo(out,True)
