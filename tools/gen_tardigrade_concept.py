import numpy as np, sys
from PIL import Image
W,H=128,84
rng=np.random.default_rng(7)
Y,X=np.mgrid[0:H,0:W].astype(float)
def blob(cx,cy,rx,ry,hs):
    dx=(X-cx)/rx; dy=(Y-cy)/ry; d=dx*dx+dy*dy
    m=d<1; h=np.where(m,np.sqrt(np.clip(1-d,0,1))*hs,0); return m,h
def capsule(p0,p1,r0,r1):
    p0=np.array(p0,float);p1=np.array(p1,float)
    v=p1-p0;L=v@v
    t=np.clip(((X-p0[0])*v[0]+(Y-p0[1])*v[1])/L,0,1)
    cx=p0[0]+t*v[0];cy=p0[1]+t*v[1];r=r0+(r1-r0)*t
    d=np.hypot(X-cx,Y-cy)/r
    m=d<1; return m,np.where(m,np.sqrt(np.clip(1-d*d,0,1))*r,0)
def shade(h,m,L=(-0.55,-0.65,0.55)):
    gy,gx=np.gradient(h); n=np.dstack([-gx*1.2,-gy*1.2,np.ones_like(h)])
    n/=np.linalg.norm(n,axis=2,keepdims=True)
    l=np.array(L);l/=np.linalg.norm(l)
    return np.clip(n@l,0,1), n
bayer=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16.0
bay=np.tile(bayer,(H//4+1,W//4+1))[:H,:W]
# palettes (dark->light)
body=[(66,30,18),(122,59,24),(166,78,34),(222,139,53),(238,166,72),(245,190,98),(255,240,194)]
gutp=[(70,58,22),(104,90,34),(140,124,52),(176,158,78)]
legp=[(122,59,24),(166,78,34),(204,114,44),(236,160,72),(250,204,118),(255,240,194)]
claw=[(200,150,90),(255,240,194),(255,252,232)]
OUT=(80,36,18)
img=np.zeros((H,W,4),np.uint8)
def paint(mask,idx,pal,outline=True):
    for i,c in enumerate(pal):
        s=mask&(idx==i); img[s]=(*c,255)
def quant(lit,n,bias=0.0):
    v=lit*(n-1)+ (bay-0.5)*0.7 + bias
    return np.clip(np.round(v),0,n-1).astype(int)
ground=74
def leg(x,top,bot_x,far,w=7.0):
    # tapered stubby leg: thick at body, slightly narrower at foot, with foot pad
    m1,h1=capsule((x,top),(bot_x,ground-5),w,w*0.72)
    m2,h2=blob(bot_x,ground-3.5,w*0.85,4.2,4.5)
    return m1|m2, np.maximum(h1,h2)
def claws(bx,far,back=0):
    out=[]
    for k in range(4 if back else 3):
        ang=0.25+k*0.5-(0.0 if back else 0.15)
        x0=bx+1.5+k*1.6-2; y0=ground-1.5
        out.append((x0,y0,x0+1.6+(k*0.2),ground+1.4))
    return out
# ---- layers: far legs, body, near legs, head details
legsx=[(78,'f'),(60,'f'),(44,'f'),(28,'f')]
layers=[]
def draw_leg_set(xs,far):
    global img
    for i,(x,tilt) in enumerate(xs):
        back=(i==len(xs)-1)
        bot=x+(-5 if back else (1+i*-0.5))
        m,h=leg(x,ground-15,bot,far,6.6 if not back else 7.0)
        lit,_=shade(h,m)
        idx=quant(lit,len(legp),-0.35 if far else 0)
        if far: idx=np.clip(idx-1,0,len(legp)-1)
        # outline
        from scipy.ndimage import binary_dilation
        ol=binary_dilation(m,iterations=1)&~m
        # leg outline is drawn BEFORE paint so body overlap hides
        img[ol|m]=(*OUT,255); paint(m&~binary_dilation(~m,iterations=1)|m&(h>0.8),idx,legp)
        # re-paint interior properly
        paint(m,idx,legp)
        # claws (solid curved hooks)
        bx=bot; n=4 if back else 3
        for k in range(n):
            cx=int(round(bx-3+k*2.4)); cy=ground-1
            col=claw[1] if not far else claw[0]
            for (dx,dy,cc) in [(0,0,col),(0,1,col),(1,2,claw[2] if not far else claw[1]),(1,1,col)]:
                img[cy+dy,cx+dx]=(*cc,255)
            img[cy+3,cx+1]=(*OUT,255); img[cy+2,cx]=(*OUT,255)

from scipy.ndimage import binary_dilation, gaussian_filter
far_x=[(84,0),(66,0),(50,0),(33,0)]
near_x=[(81,0),(63,0),(47,0),(30,0)]
draw_leg_set([(x+3,t) for x,t in far_x],True)
# ---- body
segs=[ # cx,cy,rx,ry,height
 (31,49,15,13,13),(47,45,16,17,17),(63,44,16,18,18),(79,46,15,16,16),(24,53,11,9,9)]
mask=np.zeros((H,W),bool);h=np.zeros((H,W))
for cx,cy,rx,ry,hs in segs:
    m,hh=blob(cx,cy,rx,ry,hs); mask|=m; h=np.maximum(h,hh)
# head (front, lower, rounder, snouted)
hm,hh=blob(97,51,14.5,13,13.0); mask|=hm; h=np.maximum(h,hh)
sn,sh=blob(108,56,6.5,5.5,6.5); mask|=sn; h=np.maximum(h,sh)
h=gaussian_filter(h,0.7)
# fine cuticle wrinkles: grooves
wr=np.sin(Y*0.9+np.sin(X*0.35)*2.0)*0.35
h=h+np.where(mask,wr*(h>2),0)
lit,n=shade(h,mask)
# edge refraction rim (lighter at silhouette)
inner=gaussian_filter(mask.astype(float),1.6)
rim=np.clip(1-inner*1.25,0,1)
bottom_glow=np.clip((Y-52)/10,0,1)*0.25
t=0.50+lit*0.45+rim*0.30+bottom_glow*0.8
idx=quant(t,len(body),0.15)
# translucent gut tube
gut=np.zeros((H,W),bool)
gx=np.linspace(28,90,60)
for gxx in gx:
    gy=47+ (gxx-24)*0.0 +np.sin(gxx*0.12)*1.2 - (4 if gxx<90 else 1)*0
    r=1.6+2.6*np.sin((gxx-24)/74*np.pi)
    gut|=((X-gxx)**2+(Y-(gy+2))**2)<r*r
gut&=mask&(inner>0.9)
gl=quant(np.clip(0.35+lit*0.6,0,1),len(gutp))
paint(mask,idx,body)
paint(gut,gl,gutp)
# storage cells (light speckles inside gut)
cells=(rng.random((H,W))<0.06)&gut&(gaussian_filter(gut.astype(float),1)>0.9)
cd=binary_dilation(cells,iterations=0)
img[cells]=(*gutp[3],255)
sp=np.roll(cells,1,axis=1)&gut&~cells
img[sp]=(*gutp[0],255)
hi=np.roll(cells,(-1,-1),axis=(0,1))&gut&~cells
# outline
ol=binary_dilation(mask,iterations=1)&~mask
img[ol]=(*OUT,255)
# segment crease line accents (dark thin curves between segments)
for cx in (38,54,70,86):
    for y in range(18,60):
        pass
# dorsal sheen highlight (top-left specks)
hl=(lit>0.93)&mask&(Y<44)&(bay>0.35)
img[hl]=(*body[6],255)
# near legs
draw_leg_set([(x,t) for x,t in near_x],False)
# re-outline body bottom over near legs is skipped (legs in front)
# head details
def px(x,y,c):
    x=int(x);y=int(y)
    if 0<=x<W and 0<=y<H: img[y,x]=(*c,255)
# mouth ring at snout tip
for (dx,dy,c) in [(0,0,(66,30,18)),(0,1,(66,30,18)),(1,0,(66,30,18)),(1,1,(66,30,18)),(0,-1,(122,59,24)),(1,-1,(122,59,24)),(0,2,(122,59,24)),(1,2,(122,59,24))]:
    px(112+dx,56+dy,c)
# big eyes: near eye + far eye peeking, with 2 highlights
for ex,ey,r2,col in [(93,45,5.2,(48,22,14)),(101,44,7.6,(48,22,14))]:
    for dx in range(-4,5):
        for dy in range(-4,5):
            if dx*dx+dy*dy<=r2: px(ex+dx,ey+dy,col)
px(100,42,(255,240,194)); px(101,42,(255,240,194)); px(100,43,(255,240,194)); px(103,46,(245,190,98)); px(92,43,(255,240,194)); px(93,43,(255,240,194))
# cirrus/papilla stubs on head
for (x,y) in [(90,36),(100,36)]:
    px(x,y,(246,222,184)); px(x,y-1,OUT)
# cheek blush for friendliness
for (x,y) in [(96,52),(97,52),(98,52),(95,53),(96,53),(97,53),(98,53)]:
    px(x,y,(240,120,70))
# ground shadow
sh=Image.new('RGBA',(W,H),(0,0,0,0))
im=Image.fromarray(img,'RGBA')
bg=Image.new('RGBA',(W,H),(8,14,11,255))
sd=np.zeros((H,W,4),np.uint8)
ell=((X-62)/48)**2+((Y-ground-1)/3.2)**2<1
sd[ell]=(3,6,4,255)
halo=np.exp(-(((X-62)/52)**2+((Y-48)/34)**2)*1.6)
hl_=np.zeros((H,W,4),np.uint8); hl_[...,0]=222; hl_[...,1]=139; hl_[...,2]=53; hl_[...,3]=(halo*70).astype(np.uint8)
bg=Image.alpha_composite(bg,Image.fromarray(hl_,'RGBA'))
bg=Image.alpha_composite(bg,Image.fromarray(sd,'RGBA'))
# ground strip
g=np.zeros((H,W,4),np.uint8); g[ground+2:]=(46,36,28,255); g[ground+2]=(78,138,72,255); g[ground+3]=(45,89,53,255)
bg=Image.alpha_composite(bg,Image.fromarray(g,'RGBA'))
out=Image.alpha_composite(bg,im)
d='/home/user/rozporczak/assets/sprites/player/concept/'
im.save(d+'tardigrade_side_concept_1x.png')
out.resize((W*7,H*7),Image.NEAREST).save(d+'tardigrade_side_concept_preview.png')
