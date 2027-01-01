"""Writes anchors.json: for every picture, where a hat goes and where a cape hangs from.
Run after draw_frames.py if any pose changes. Builds the models without drawing them."""
import json, math
import numpy as np
import draw_frames as F

def project(point,yaw):
    v=F.rx(math.radians(24))@F.ry(yaw)@(point-np.array((0,F.CY,0)))
    return np.array((.5+v[0]*F.SCALE/F.N, .5-v[1]*F.SCALE/F.N))      # fractions, y downward

def anchor(item):
    name,fn,args,yaw,toy,z,style=item
    F.TOY,F.STYLE,F.FULL=toy,style,name.removeprefix('c_').startswith('f_')
    F.FUR,F.GOLD,F.FUR_D=F.COLOURS[style]
    F.HEADS.clear(); fn(*args)
    if not F.HEADS: return None
    a,kw=F.HEADS[-1]
    values=dict(zip(('m','pos','eyes','mouth','turn','tilt','nod'),a)); values.update(kw)
    turn,tilt,nod=(values.get(k,0) for k in ('turn','tilt','nod'))
    cute=style=='cute'
    R=F.ry(turn)@F.rz(tilt)@F.rx(nod if cute else nod-.24)
    size=1.0 if cute else F.HS
    p=np.array(values['pos'],float)
    middle=project(p,yaw)
    top=project(p+R@(np.array((0,15.0,0))*size),yaw)
    neck=project(p+R@(np.array((0,-15.0,-6))*size),yaw)
    roll=math.degrees(math.atan2(-(top[0]-middle[0]),-(top[1]-middle[1])))   # anticlockwise
    away=(F.ry(yaw)@np.array((0,0,1.0)))[2]<-.3                              # back towards us
    return [round(float(v),3) for v in (top[0],top[1],roll,neck[0],neck[1])]+[int(away)]

if __name__=='__main__':
    table={}
    for item in F.all_jobs():
        if item[0].startswith(('part_','snack_')): continue
        found=anchor(item)
        if found: table[item[0]]=found
    with open('anchors.json','w') as out: json.dump(table,out,separators=(',',':'))
    print(len(table),'anchors')
    # a still of each face, for choosing the style
    from PIL import Image
    for style,prefix in (('real',''),('cute','c_')):
        x,y,_,nx,ny,_ = table[prefix+'look0_0']
        cx,cy=(x+nx)/2,(y+ny)/2
        im=Image.open(F.OUT/f'{prefix}look0_0.png').convert('RGBA'); w=im.width; half=.15
        im.crop((round((cx-half)*w),round((cy-half)*w),round((cx+half)*w),round((cy+half)*w))).resize((192,192),Image.LANCZOS).save(F.OUT/f'face_{style}.png')
