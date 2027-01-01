"""The snack bucket and the two zoo backdrops for the window."""
import math, random
from PIL import Image, ImageDraw, ImageFilter

def bucket(out):
    """A glossy blue plastic bucket with a white handle, heaped with diced vegetables and fruit."""
    S=4; W=320; im=Image.new('RGBA',(W*S,W*S),(0,0,0,0)); r=random.Random(11)
    def P(pts): return [(x*S,y*S) for x,y in pts]
    def box(x,y,rx,ry): return [(x-rx)*S,(y-ry)*S,(x+rx)*S,(y+ry)*S]
    def soft(shape,blur):
        layer=Image.new('RGBA',im.size,(0,0,0,0)); shape(ImageDraw.Draw(layer))
        im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur*S)))
    cx,top,base,wt,wb,ry=160,108,240,94,68,27
    soft(lambda d:d.ellipse(box(cx+6,base+9,wb+16,15),fill=(0,0,0,90)),5)
    # body: wider at the top, lit from the upper left
    body=Image.new('L',im.size,0); m=ImageDraw.Draw(body)
    m.polygon(P([(cx-wt,top),(cx+wt,top),(cx+wb,base),(cx-wb,base)]),fill=255); m.ellipse(box(cx,base,wb,17),fill=255)
    stops=[(0,(24,92,168)),(.16,(70,160,232)),(.24,(150,208,250)),(.34,(52,142,222)),(.62,(30,112,196)),(.88,(16,76,146)),(1,(34,100,170))]
    strip=Image.new('RGB',(W*S,1))
    for x in range(W*S):
        t=min(max((x/S-(cx-wt))/(2*wt),0),1)
        for (t0,c0),(t1,c1) in zip(stops,stops[1:]):
            if t0<=t<=t1:
                u=(t-t0)/(t1-t0); strip.putpixel((x,0),tuple(int(a+(b-a)*u) for a,b in zip(c0,c1))); break
    im.paste(strip.resize(im.size),(0,0),body)
    d=ImageDraw.Draw(im)
    d.arc(box(cx,base-7,wb+2,16),8,172,fill=(20,84,156),width=3*S)            # moulded ring near the foot
    d.ellipse(box(cx,top,wt,ry),fill=(18,78,148))                              # the inside
    d.ellipse(box(cx,top+3,wt-10,ry-6),fill=(12,56,112))
    def cube(x,y,col):
        a=r.uniform(0,1.57); s=r.uniform(7,11)
        q=[(x+math.cos(a+k*1.571)*s,y+math.sin(a+k*1.571)*s*.72) for k in range(4)]
        low=sorted(q,key=lambda p:-p[1])[:2]
        d.polygon(P([low[0],low[1],(low[1][0],low[1][1]+s*.55),(low[0][0],low[0][1]+s*.55)]),fill=tuple(int(v*.66) for v in col))
        d.polygon(P(q),fill=col,outline=tuple(int(v*.82) for v in col),width=S)
        d.line(P([q[2],q[3]]),fill=tuple(min(255,int(v*1.22)) for v in col),width=S)
    foods=[(234,116,34),(246,142,42),(248,224,150),(240,206,110),(196,222,118),(226,238,170),(132,134,66),(206,52,46)]
    heap=[]
    for _ in range(170):
        a=r.uniform(0,6.283); t=math.sqrt(r.random())
        x=cx+math.cos(a)*t*(wt-18); y=top+3+math.sin(a)*t*(ry-9)-(1-t*t)*22
        heap.append((y,x,r.choice(foods)))
    for y,x,col in sorted(heap): cube(x,y,col)
    # the wide rim: its far side was drawn by the opening, the near lip goes over the food
    d.arc(box(cx,top,wt+3,ry+2),180,360,fill=(92,178,240),width=5*S)
    d.arc(box(cx,top+2,wt+6,ry+5),0,180,fill=(36,120,204),width=12*S)
    d.arc(box(cx,top,wt+4,ry+2),0,180,fill=(120,196,248),width=5*S)
    d.arc(box(cx,top,wt+3,ry+1),100,168,fill=(214,240,255),width=2*S)
    for x in (cx-wt-1,cx+wt+1): d.ellipse(box(x,top+2,8,7),fill=(36,120,204))
    # white handle, dropped down in front
    path=[(cx+(wt+1)*math.cos(math.pi*(1-t/60)), top+4+86*math.sin(math.pi*t/60)**.8) for t in range(61)]
    soft(lambda l:l.line(P([(x+3,y+6) for x,y in path]),fill=(0,0,0,80),width=7*S,joint='curve'),3)
    d=ImageDraw.Draw(im)
    d.line(P(path),fill=(176,188,204),width=8*S,joint='curve')
    d.line(P([(x,y-1) for x,y in path]),fill=(242,246,250),width=5*S,joint='curve')
    d.line(P([(x,y-2) for x,y in path[8:30]]),fill=(255,255,255),width=2*S,joint='curve')
    d.line(P(path[24:37]),fill=(206,214,226),width=11*S,joint='curve')        # grip
    d.line(P([(x,y-2) for x,y in path[24:37]]),fill=(250,252,255),width=6*S,joint='curve')
    for x in (cx-wt-1,cx+wt+1):
        d.ellipse(box(x,top+4,9,9),fill=(190,200,214)); d.ellipse(box(x-1,top+3,7,7),fill=(246,249,252))
        d.ellipse(box(x-1,top+3,2.5,2.5),fill=(170,182,198))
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
