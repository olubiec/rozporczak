"""Szkic nowego niesporczaka (docs/TARDIGRADE_UPDATE.md): 5 waleczkow wzdluz krzywej + 8 nog przypietych do podloza.
Tylko koncept: gra tego nie uzywa. Path = linia podloza, pose() = pozycja dla drogi s, render() = klatka RGBA."""
import numpy as np, math
from PIL import Image
P=dict(dk=(0x42,0x1E,0x12),a=(0xA6,0x4E,0x22),b=(0xDE,0x8B,0x35),c=(0xF5,0xBE,0x62),d=(0xFF,0xF0,0xC2),
       far=(0x7A,0x38,0x1A),gut=(0x7E,0xA8,0x4E),gutd=(0x52,0x7A,0x34),eye=(0x1A,0x07,0x04))
SKIN={'mis':P,
 'szkielko':dict(P,dk=(0x3A,0x34,0x3E),a=(0x8C,0x84,0x84),b=(0xC4,0xBC,0xB0),c=(0xE4,0xDE,0xCE),far=(0x66,0x5E,0x64)),
 'pancerz':dict(P,dk=(0x3E,0x12,0x12),a=(0x92,0x2E,0x22),b=(0xD2,0x5A,0x34),c=(0xF2,0x9A,0x5C),far=(0x6E,0x24,0x1C)),
 'drapiezny':dict(P,dk=(0x2C,0x22,0x1C),a=(0x7C,0x66,0x4A),b=(0xB8,0x9E,0x74),c=(0xDC,0xC8,0x9C),far=(0x58,0x48,0x38))}
def render(spine,feet,W,H,skin='mis',k=1.0,eye=True,gut=1.0,mouth=True,tiger=True,fold=1.0,armor=False,stylet=0,face=1,puff=1.0):
    """spine: Nx2 (tyl->przod); feet: lista (hip,foot,far:bool,back:bool,lift) ; face=+1: grzbiet po lewej stronie kierunku ruchu"""
    C=SKIN[skin]; out=np.zeros((H,W,4),np.uint8); yy,xx=np.mgrid[0:H,0:W]; Q=np.stack([xx+.5,yy+.5],-1)
    def cap(a,b,ra,rb):
        a=np.array(a,float);b=np.array(b,float);d=b-a; t=np.clip(((Q-a)@d)/max(1e-6,d@d),0,1)
        return np.linalg.norm(Q-(a+t[...,None]*d),axis=-1)-(ra+(rb-ra)*t),t
    def put(m,c): out[m,:3]=c; out[m,3]=255
    def edge(m):
        e=np.zeros_like(m); e[1:]|=m[:-1]; e[:-1]|=m[1:]; e[:,1:]|=m[:,:-1]; e[:,:-1]|=m[:,1:]; return e&~m
    def leg(L):
        hip,foot,far,back,lift=L; d,t=cap(hip,foot,2.0,1.15); m=d<0
        if far: put(edge(m),C['dk']); put(m,C['far'])
        else:
            put(edge(m)&(t>.45),C['dk']); put(m,C['b']); put(m&(t>.62),C['c'])
        # pazury: 2 jasne piksele, haki w strone ruchu
        fx,fy=foot; dirv=np.array(foot,float)-np.array(hip,float); dirv/=max(1e-6,np.linalg.norm(dirv)); s=np.array([-dirv[1],dirv[0]])*face
        for kx in ((-1.0,.9) if not far else (0.0,)):
            q=np.array(foot)+dirv*1.5+s*kx; x,y=int(math.floor(q[0])),int(math.floor(q[1]))
            if 0<=x<W and 0<=y<H: out[y,x]=(*(C['d'] if not far else C['a']),255)
    for L in feet:
        if L[2]: leg(L)
    # tulow
    sp=np.asarray(spine,float); seg=np.diff(sp,axis=0); ln=np.linalg.norm(seg,axis=1); s0=np.r_[0,np.cumsum(ln)]; T=s0[-1]
    def frame(u):
        x=u*T; c=np.array([np.interp(x,s0,sp[:,0]),np.interp(x,s0,sp[:,1])])
        a,b=[np.array([np.interp(q,s0,sp[:,0]),np.interp(q,s0,sp[:,1])]) for q in (max(0,x-3),min(T,x+3))]
        t=(b-a)/np.linalg.norm(b-a); return c,t,np.array([t[1],-t[0]])*face
    ROLL=[(.09,3.5,4.0),(.29,3.7,5.5),(.50,3.9,6.2),(.71,3.7,5.5),(.90,3.7,4.1)]
    full=np.zeros((H,W),bool); L_=[]
    for u,a,r in ROLL:
        c,t,n=frame(u); r=r*k*puff; la=((Q-c)@t)/a; v=((Q-c)@n)/r; m=np.abs(la)**2.3+np.abs(v)**2.3<1; full|=m; L_.append((la,v,m))
    c,t,n=frame(.90); la,p=(Q-c)@t,(Q-c)@n; sn=(np.abs(p+.7)<1.5)&(la>0)&(la<4.9); full|=sn
    put(edge(full),C['dk']); put(sn,C['c'])
    for i in (0,4,1,3,2):
        la,v,m=L_[i]; old=(out[...,3]>0)&full
        if i not in (0,4): put(edge(m)&old,C['a'] if not armor else C['dk'])
        put(m,C['b']); put(m&(v<-.58),C['a'])
        if tiger:
            for lo,hi in ((.04,.38),(-.42,-.12)): put(m&(v>lo)&(v<hi)&(abs(la)<.50),C['a'])
        put(m&(v>.46)&(abs(la)<.86),C['c'])
        if armor: put(m&(v>.0)&(v<.46)&(la<-.2),C['a'])
    if gut>0:
        c,t,n=frame(.47); la,p=(Q-c)@t,(Q-c)@n
        g=full&(np.abs(la/4.7)**2.5+np.abs((p+.4)/2.5)**2.5<1); mix=lambda c:tuple(int(.25*x+.75*y) for x,y in zip(C['b'],c))
        cre=(out[...,:3]==np.array(C['a'])).all(-1)&(edge(L_[2][2]))
        put(g,mix(C['gut'])); put(g&(p<-1.2),mix(C['gutd'])); put(g&cre,mix(C['gutd']))
    def loc(u,x,p,col):
        c,t,n=frame(u); q=c+t*x+n*p; x,y=int(math.floor(q[0])),int(math.floor(q[1]))
        if 0<=x<W and 0<=y<H: out[y,x]=(*col,255)
    loc(.29,0,4.2*k,C['d']); loc(.50,0,4.8*k,C['d'])
    if eye: loc(.90,1.4,1.1,C['eye'])
    if mouth: loc(.90,4.6,-.7,C['dk'])
    for j in range(stylet): loc(.90,5.6+j,-.7,C['d'])
    for L in feet:
        if not L[2]: leg(L)
    return Image.fromarray(out)
# ---- chod po sciezce
LEN=24.0     # os ciala (z promieniami ~27 px)
HIP={'4':-11.5,'3':-5.6,'2':.8,'1':6.8}; PH={'3':0,'2':1/3,'1':2/3+.03,'4':1/3}
DUTY=.72; STEP=6.5; CYC=STEP/DUTY
class Path:
    def __init__(s,pts):
        p=np.array(pts,float); 
        for _ in range(4):
            q=[p[0]]
            for a,b in zip(p[:-1],p[1:]): q+=[a*.75+b*.25,a*.25+b*.75]
            q.append(p[-1]); p=np.array(q)
        s.p=p; s.s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    def at(s,x): return np.array([np.interp(x,s.s,s.p[:,0]),np.interp(x,s.s,s.p[:,1])])
    def nrm(s,x,h=2.0):
        d=s.at(x+h)-s.at(x-h); d/=max(1e-6,np.linalg.norm(d)); return np.array([d[1],-d[0]])
def pose(path,s,ride=8.3,calm=False,off=(0,0),**kw):
    off=np.array(off,float); sp=[]
    puls=1+.035*math.cos(2*math.pi*3*s/CYC) if not calm else 1
    f=1.0
    for _ in range(4):
        sp=[]
        for t in np.linspace(-.5,.5,13):
            x=s+t*LEN*puls*f; n=sum(path.nrm(x+o,3) for o in (-5,-2.5,0,2.5,5)); n/=np.linalg.norm(n)
            c=sum(path.at(x+o) for o in (-4,-2,0,2,4))/5
            lift=ride-1.3*max(0,(-t-.15)/.35)**1.5-1.0*max(0,(t-.15)/.35)**1.5+(.6*max(0,(t-.1)/.4)*math.sin(2*math.pi*s/CYC) if not calm else 0)
            sp.append(c+n*lift-off)
        L=np.linalg.norm(np.diff(np.array(sp),axis=0),axis=1).sum(); f=min(1.35,max(.6,f*LEN*puls/L))
    feet=[]
    for far in (True,False):
        for l in '4321':
            p=((s/CYC+PH[l]+(.5 if far else 0))%1.0) if not calm else .36
            h=HIP[l]*f+(1.2 if far else 0); sw=DUTY*CYC
            if p<DUTY: fs=h+sw/2-p*CYC; up=0
            else: q=(p-DUTY)/(1-DUTY); fs=h-sw/2+sw*(3*q*q-2*q**3); up=2.2*math.sin(math.pi*q)
            x=s+fs+(-2.2 if l=='4' else .6); foot=path.at(x)+path.nrm(x)*(1.9+up)-off
            i=(h/f/LEN+.5)*12; i=min(12,max(0,i)); j=int(min(11,i)); hc=sp[j]+(sp[j+1]-sp[j])*(i-j)
            n=path.nrm(s+h,3); hip=hc-n*(4.3 if l!='4' else 1.6)
            if far: hip=hip+n*.6; foot=foot+n*.7
            feet.append((hip,foot,far,l=='4',up))
    return np.array(sp),feet
