"""Kadry koncepcyjne 320x180 (nie zrzuty z gry). Uzycie: concept.py <repo> <out>"""
import sys, math, random
import numpy as np
from PIL import Image
REPO,OUT=sys.argv[1],sys.argv[2]
W,H=320,180
hx=lambda s:tuple(int(s[i:i+2],16) for i in (0,2,4))
BAY=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16+1/32
class C:
    def __init__(s,w=W,h=H,bg='000000'): s.w,s.h=w,h; s.a=np.zeros((h,w,3),np.uint8); s.a[:]=hx(bg)
    def px(s,x,y,c):
        x,y=int(x),int(y)
        if 0<=x<s.w and 0<=y<s.h: s.a[y,x]=c if isinstance(c,tuple) else hx(c)
    def bands(s,cols,y0=0,y1=None,curve=lambda x:0):
        y1=y1 or s.h; n=len(cols)-1
        for y in range(s.h):
            for x in range(s.w):
                v=min(max((y+curve(x)-y0)/(y1-y0),0),.9999)*n
                s.a[y,x]=hx(cols[min(n,int(v)+(1 if v%1>.5+.5*(BAY[y%4,x%4]-.0)*.9 else 0))])
def bez(p0,p1,p2,t): return tuple((1-t)**2*a+2*t*(1-t)*b+t*t*c for a,b,c in zip(p0,p1,p2))
def leaf(c,p0,p1,p2,wd,pal,outline=None,cells=False,hair=0,seed=0,curl=0,costa=True):
    """pal: [cien, srodek, swiatlo, krawedz]; strona swiatla = gora"""
    r=random.Random(seed); pts={}
    n=int(math.dist(p0,p1)+math.dist(p1,p2))*2+4
    for i in range(n+1):
        t=i/n; x,y=bez(p0,p1,p2,t); x2,y2=bez(p0,p1,p2,min(1,t+.01)); x1,y1=bez(p0,p1,p2,max(0,t-.01))
        dx,dy=x2-x1,y2-y1; L=math.hypot(dx,dy) or 1; nx,ny=-dy/L,dx/L
        if ny>0: nx,ny=-nx,-ny
        w=wd*(min(1,(t+.06)/.2)**.6)*(max(0,1-max(0,t-.16)/.84)**.8)+.35
        m=int(w*2)+2
        for j in range(-m,m+1):
            u=j/m; q=(round(x+nx*w*u),round(y+ny*w*u)); pts[q]=(u,t,w)
    if outline:
        for (x,y) in pts:
            for d in ((1,0),(-1,0),(0,1),(0,-1)):
                if (x+d[0],y+d[1]) not in pts: c.px(x+d[0],y+d[1],outline)
    ph=r.random()*9
    for (x,y),(u,t,w) in pts.items():
        k=1
        if u>.12: k=2
        if u<-.55: k=0
        if cells and k==2 and .12<t<.62 and w>4:   # siatka komorek tylko w przeswietlonym platku
            row=int((1-u)*w/3); col=int(t*n/2+row*4)
            if math.sin(t*9+ph)>.1 and (col%8==0): k=1
        if (x,y-1) not in pts and u>0: k=3
        if costa and abs(u-.05)<.5/max(w,1) and t<.8: k=3 if (w>3 and t<.5 and pal[3]!=pal[2]) else 0
        if w<2.2 and k==0: k=1
        c.px(x,y,pal[k])
    if hair:
        dx,dy=p2[0]-p1[0],p2[1]-p1[1];L=math.hypot(dx,dy) or 1
        for i in range(hair):
            c.px(round(p2[0]+dx/L*i),round(p2[1]+dy/L*i+ (i/hair)**2*4*curl),'DCEBD8' if i<hair*.6 or i%2 else 'A9C4B4')
def stem(c,p0,p1,p2,w0,w1,pal,outline=None,nodes=True,seed=0):
    n=int(math.dist(p0,p1)+math.dist(p1,p2))*2
    for ps in ((1,) if outline else ())+(0,):
        for i in range(n+1):
            t=i/n;x,y=bez(p0,p1,p2,t);w=w0+(w1-w0)*t+ps
            for j in range(-int(w),int(w)+1):
                u=j/w; k=2 if u<-.45 else (1 if u<.4 else 0)
                if u<=-.9+.0 and w>3:k=3
                if nodes and int(t*n/2+seed*7)%23==0 and abs(u)<.8:k=0
                c.px(round(x+j),round(y),outline if ps else pal[k])
def dew(c,x,y,r,bright=True):
    if r<4: return art(c,x,y+3,[' kkk ','kwbbk','kbbbk','kbllk',' kkk '],{'k':'123E4C','w':'FFFFFF','b':'2B8CA0','l':'7FE3EE'})
    for j in range(-r,r+1):
        for i in range(-r,r+1):
            d=math.hypot(i,j)
            if d<=r+(.3 if r>3 else -.1):
                col='2B8CA0' if j<r*.3 else '7FE3EE'
                if d>r-.8 and r>3: col='123E4C'
                c.px(x+i,y+j,col)
    if bright:
        c.px(x-r//2,y-r//2,'FFFFFF'); 
        if r>3: c.px(x-r//2+1,y-r//2,'D6FBFF');c.px(x-r//2,y-r//2+1,'D6FBFF')
def art(c,x,y,rows,pal,flip=False):
    """(x,y) = srodek dolu"""
    w=max(map(len,rows))
    for j,row in enumerate(rows):
        for i,ch in enumerate(row):
            if ch in pal: c.px(x-w//2+((w-1-i) if flip else i),y-len(rows)+1+j,pal[ch])
K='0A1416'
POL={'k':K,'y':'FFE36E','o':'D99A2B','w':'FFFBD8','b':'F7C94A'}
POLLEN=[" kkk   kkk "," kbyk kbyk ","kbwyykbwyyk","koyyyyyyyok"," kkoyyyokk ","   koook   ","    kkk    "]
POL_S=["  kk  "," kwyk ","kyyyok"," kook ","  kk  "]
ALG={'k':'062420','a':'1E9C7A','l':'5CF0B4','w':'F0FFF4','d':'11604F'}
ALGAE=["     kkk        ","    klwak  kk   "," kk kaadk klwk  ","klwkkkddkkkaadk ","kaaakklwakkddkkk","kaddkkaaadkklwak"," kddkkaddkdkkadk","  kkkkkkkkkkkkk "]
ALG_S=["  kkk   "," klwakk ","kkaadlwk","klkkkaak"," kkkkkk "]
hero=Image.open(REPO+'/assets/sprites/player/tardigrade_sheet.png').convert('RGBA')
def put_hero(c,x,y,flip=False,ang=0):
    f=hero.crop((4,1,36,33)); a=np.asarray(f)
    if flip:f=f.transpose(0)
    if ang:f=f.rotate(ang,0)
    a=np.asarray(f); ys=np.where((a[...,3]>99).any(1))[0].max()
    for j in range(32):
        for i in range(32):
            if a[j,i,3]>99:c.px(x-16+i,y-ys+j,tuple(int(v) for v in a[j,i,:3]))
def silh(c,x,base,top,col,seed,ln=34,wd=5,sw=3):
    r=random.Random(seed);b=r.uniform(-30,30);p=((x,base),(x+b*.2,(base+top)/2),(x+b,top))
    stem(c,*p,sw,sw*.5,[col]*4,nodes=False)
    y=0
    for i in range(int((base-top)/13)):
        t=i/((base-top)/13);q=bez(*p,t);s=1 if i%2 else -1;l=ln*r.uniform(.7,1.2)*(1-.35*t)
        leaf(c,q,(q[0]+s*l*.45,q[1]-l*.5),(q[0]+s*l*.95,q[1]-l*r.uniform(.3,.75)),wd,[col]*4,costa=False)
def rim(c,f,x0,x1,col,skip=None): pass
def save(c,n,sc=4):
    im=Image.fromarray(c.a);im.save(f'{OUT}/{n}_1x.png');im.resize((c.w*sc,c.h*sc),0).save(f'{OUT}/{n}.png');return im

G=['1E4A2E','2F6B3A','4F9A45','A6DC62']; G2=['17392A','255A36','3F8440','8CCB52']; GD=['10271F','16342A','1C4232','24523B']
Y=['4A4A22','7A7030','B8923A','F0CE72']; Y2=['3E4A22','5E5E28','8A7A32','D2AE58']; YD=['191F16','222A1B','2B3520','364226']
B=['33241A','4F3725','74502F','B98A52']; BD=['140F0D','1C1511','251C15','30241A']
ST=['34401F','56602C','7C863A','A9B050'];STB=['2A1D14','44301F','644629','8C6238']

def korona():
    c=C();r=random.Random(4)
    c.bands(['3E6A58','335C50','284B44','1D3A37','142A2A'],0,190,lambda x:12*math.sin(x*.012+1))
    for i,x in enumerate(range(-10,340,38)): silh(c,x+r.randint(-8,8),200,r.randint(10,60),'2C5149',i,38,5,3)
    for i,x in enumerate((22,118,196,292)): silh(c,x,200,r.randint(20,70),'203F3A',50+i,52,7,5)
    f=lambda x:122-16*math.sin((x+20)*.0125)+5*math.sin(x*.05)
    # wnetrze: ciemna szczelina + pedy w srodku
    for x in range(W):
        for y in range(int(f(x))+6,H): c.px(x,y,'0C1A19' if (y-f(x))>26 or BAY[y%4,x%4]<(y-f(x))/26 else '10241F')
    for i in range(20):
        x=r.randint(-10,330);y=r.randint(150,196);s=r.choice((-1,1));l=r.randint(40,80)
        leaf(c,(x,y),(x+s*l*.4,y-l*.42),(x+s*l,y-l*.35),r.randint(5,8),GD,'0A1614',seed=i)
    for i,(x,b) in enumerate(((46,26),(140,-22),(232,28),(300,10))):
        stem(c,(x-b,190),(x-b*.4,160),(x,f(x)+8),8,5,['22301C','35421F','47542A','5A6A34'],'0A1614',seed=i)
    # wielkie listki-pomost: kazdy z obrysem, dachowkowo, krawedz idzie po konturze kolizji
    L=[]
    x=-60;i=0
    while x<330:
        l=r.randint(66,104);L.append((x,l,i));x+=r.randint(24,42);i+=1
    for (x,l,i) in L:   # rzad dolny (opadajacy)
        y=f(max(0,x+20))+17;leaf(c,(x+18,y),(x+18+l*.45,y+6),(x+18+l*.95,y+r.randint(20,34)),8,G2,'0A1614',cells=i%3==0,seed=i+90)
    for (x,l,i) in L:
        x2=x+l;leaf(c,(x,f(x)+13),(x+l*.5,f(x+l*.5)+3),(x2,f(x2)-r.randint(0,3)),r.randint(8,10),G if i%2 else G2,'0A1614',cells=True,hair=r.randint(8,20),seed=i,curl=-.6)
    # wolne czubki nad gruntem
    for i,(x,s,l) in enumerate(((52,-1,42),(238,1,50),(262,1,34),(150,-1,26))):
        y=f(x)+8;leaf(c,(x,y),(x+s*l*.2,y-l*.6),(x+s*l*.8,y-l*.95),6,G,'0A1614',cells=True,hair=16,seed=i+9)
    dew(c,95,int(f(95))-2,5);dew(c,277,82,6)
    put_hero(c,176,int(f(176))+4)
    y=int(f(214));art(c,214,y+4,POLLEN,POL);art(c,223,y+4,POL_S,POL);art(c,205,y+5,POL_S,POL)
    art(c,124,int(f(124))+4,POL_S,POL)
    # smuga swiatla + kropelki pylku w powietrzu (dekor: ciemne)
    for y in range(0,120):
        for x in range(W):
            if 70<x+y*.45<104 and BAY[y%4,x%4]<.3:
                p=c.a[y,x].astype(int)
                if p.sum()<330:c.a[y,x]=np.minimum(p+[26,26,12],255)
    return c

def gestwina():
    c=C();r=random.Random(11)
    c.bands(['24433C','1D3733','162B2A','101F20'],0,180,lambda x:9*math.sin(x*.02))
    for i,x in enumerate(range(-6,340,46)): silh(c,x+r.randint(-9,9),200,-20,'1B3430',i+3,40,6,4)
    for i,x in enumerate((84,186,300)): silh(c,x,200,-20,'14282A',i+30,56,8,6)
    f=lambda x:133+7*math.sin(x*.021+.6)+3*math.sin(x*.07)
    for x in range(W):
        for y in range(int(f(x))+7,H): c.px(x,y,'0B1413' if (y-f(x))>22 or BAY[y%4,x%4]<(y-f(x))/22 else '121C17')
    for i in range(14):
        x=r.randint(-10,330);y=r.randint(160,196);s=r.choice((-1,1));l=r.randint(40,70)
        leaf(c,(x,y),(x+s*l*.4,y-l*.3),(x+s*l,y-l*.2),r.randint(4,7),YD,'090F0E',seed=i)
    # nitki ryzoidow w szczelinach
    for i in range(9):
        x=r.randint(0,320);y=150
        for k in range(34): c.px(x+3*math.sin(k*.2+i),y+k,'6E3517')
    # sufit z lisci
    for i in range(9):
        x=-20+i*42;leaf(c,(x,-8),(x+22,10+r.randint(-4,8)),(x+50,16+r.randint(-4,14)),8,Y2 if i%2 else G2,'0A1214',cells=i%2==0,seed=i)
    # lodygi glowne
    stem(c,(60,150),(54,80),(66,-10),10,8,ST,'0A1214',seed=1);stem(c,(262,150),(272,70),(258,-10),8,6,ST,'0A1214',seed=2)
    # liscie z lodyg
    leaf(c,(256,84),(228,50),(196,58),8,Y,'0A1214',cells=True,seed=5,hair=10,curl=1)
    leaf(c,(268,60),(296,34),(330,46),8,Y2,'0A1214',cells=True,seed=6)
    leaf(c,(54,58),(30,28),(-6,40),9,Y2,'0A1214',cells=True,seed=7)
    # NORKA: kat lisciowy - wielki zolty lisc zwiniety nad wneka
    for x in range(64,142):
        t=(x-64)/78; roof=64+52*t**2.2
        for y in range(int(roof),int(f(x))+6):
            d=math.hypot((x-90)/46,(y-122)/48); v=max(0,1-d)*4
            q=int(v)+(1 if v%1>BAY[y%4,x%4] else 0)
            if q: c.px(x,y,['','2A2A1C','43321C','644522','8A6028'][min(q,4)])
    leaf(c,(64,70),(118,46),(144,130),12,Y,'0A1214',cells=True,seed=8,hair=12,curl=1)
    # podloga
    L=[];x=-50;i=0
    while x<330:l=r.randint(60,96);L.append((x,l,i));x+=r.randint(26,44);i+=1
    for(x,l,i)in L: leaf(c,(x+10,f(x+10)+17),(x+10+l*.5,f(x)+25),(x+10+l,f(x)+r.randint(30,40)),7,Y2,'090F0E',seed=i+70)
    for(x,l,i)in L:
        x2=x+l;leaf(c,(x,f(x)+11),(x+l*.5,f(x+l*.5)+3),(x2,f(x2)),r.randint(7,9),[Y,Y2,Y2][i%3],'090F0E',cells=i%2==0,seed=i)
    # woda w kacie liscia + poslanie
    by=int(f(96))+2
    for x in range(69,86):   # wklesly menisk miedzy lodyga a lisciem
        e=(x-69)/16; top=by-17+int(17*(1-(1-e)**2.4))
        for y in range(top,int(f(x))+4): c.px(x,y,'2B8CA0' if y<top+4 else '1B6478')
        c.px(x,top,'D6FBFF'); c.px(x,top+1,'7FE3EE')
    bed=["       hh       hh          ","    hhhffh  hhhhffhhh       ","  hhffffmmmmmmmmmmfffhh  h  "," hffmmmmddddddddddmmmmfhhfh ","hffmmddddddddddddddddmmmfffh","kfmmmmddddddddddddddmmmmmmfk"," kmmrmmmmmrmmmmmmrmmmmrmmmk ","  kkrkkkkkrkkkkkkrkkkkrkkk  ","    r  r  r   r  r  r  r    "]
    art(c,106,by+2,bed,{'h':'FFF1C4','f':'EBD29C','m':'C0935A','d':'5A3A20','r':'C26A2E','k':'1A120C'})
    # UPRAWA: skorupka ameby (Arcella) jako misa
    pot=["  kkkkkkkkkkkk  "," kTTTTTTTTTTTTk ","kttmmttttttmtttk","kbttttmmttttttbk"," kbbtttttttbbbk ","  kkbbbbbbbkkk  "]
    y=int(f(166))+4;art(c,166,y,pot,{'k':'0A1214','T':'F0CE92','t':'C08A48','b':'7A4E26','m':'99683A'})
    art(c,166,y-4,ALGAE,ALG);dew(c,170,y-14,3)
    put_hero(c,206,int(f(206))+4)
    art(c,244,int(f(244))+4,POL_S,POL);art(c,249,int(f(249))+5,POL_S,POL)
    return c

def quartz(c,x,y,rx,ry,seed,warm=False):
    r=random.Random(seed);n=r.randint(6,8);P=[]
    for i in range(n):
        a=2*math.pi*i/n+r.uniform(-.25,.25);P.append((x+math.cos(a)*rx*r.uniform(.85,1.1),y+math.sin(a)*ry*r.uniform(.85,1.1)))
    P=[(round(p),round(q)) for p,q in P];ctr=(round(x+rx*.12),round(y-ry*.18))
    pal=['4A4638','6E6852','989074','F2E8C8'] if warm else ['37454A','55686A','82958F','EAF2DE']
    def ins(p,a,b,d):
        s=lambda p,q,r_:(p[0]-r_[0])*(q[1]-r_[1])-(q[0]-r_[0])*(p[1]-r_[1])
        u,v,w=s(p,a,b),s(p,b,d),s(p,d,a);return (u>=0 and v>=0 and w>=0) or (u<=0 and v<=0 and w<=0)
    S={}
    for i in range(n):
        a,b=P[i],P[(i+1)%n];mx,my=(a[0]+b[0])/2-x,(a[1]+b[1])/2-y;L=math.hypot(mx/rx,my/ry) or 1
        lit=(-.5*mx/rx-.85*my/ry)/L;k=2 if lit>.45 else(1 if lit>-.35 else 0)
        for yy in range(int(min(a[1],b[1],ctr[1])),int(max(a[1],b[1],ctr[1]))+2):
            for xx in range(int(min(a[0],b[0],ctr[0])),int(max(a[0],b[0],ctr[0]))+2):
                if ins((xx,yy),a,b,ctr):S[(xx,yy)]=k
    for(xx,yy)in S:
        for d in((1,0),(-1,0),(0,1),(0,-1)):
            if(xx+d[0],yy+d[1])not in S:c.px(xx+d[0],yy+d[1],'090C0D')
    for(xx,yy),k in S.items():
        col=pal[k]
        if (xx,yy-1) not in S: col=pal[3]
        elif (xx,yy+3) not in S and k==0: col=pal[1]
        c.px(xx,yy,col)
    for i in range(r.randint(2,4)): c.px(x+r.randint(-rx//2,rx//2),y+r.randint(-ry//3,ry//2),pal[0])
def podloze():
    c=C();r=random.Random(21)
    c.bands(['1A2628','151E21','10171A','0C1113'],0,180,lambda x:14*math.sin(x*.016+2))
    for i,x in enumerate((30,110,180,268)): silh(c,x,200,-20,'172225',i+3,44,7,6)
    for i,(x,y,a,b) in enumerate(((66,92,30,24),(236,96,38,28),(150,118,26,18))):
        for yy in range(-b,b):
            for xx in range(-a,a):
                if (xx/a)**2+(yy/b)**2<1+.12*math.sin(math.atan2(yy,xx)*5+i): c.px(x+xx,y+yy,'1B2629' if yy>-b*.4 else '223033')
    f=lambda x:134-9*math.sin(x*.017+.4)+3*math.sin(x*.06)
    pool=(196,268)
    g=lambda x:f(x)+(15*math.sin(math.pi*(x-pool[0])/(pool[1]-pool[0])) if pool[0]<x<pool[1] else 0)
    for x in range(W):
        for y in range(int(g(x))+3,H): c.px(x,y,'0B0908' if (y-g(x))>20 or BAY[y%4,x%4]<(y-g(x))/20 else '17110E')
    for i in range(16):
        x=r.randint(-10,320);y=r.randint(158,186);l=r.randint(34,70);leaf(c,(x,y),(x+l*.5,y-r.randint(2,9)),(x+l,y+r.randint(-3,5)),r.randint(4,6),BD,'080606',seed=i)
    # sufit: ryzoidy + martwe liscie
    for i in range(8):
        x=-20+i*46;leaf(c,(x,-6),(x+26,6+r.randint(0,8)),(x+56,10+r.randint(-4,10)),8,B if i%3==0 else BD,'080606',seed=i)
    for i in range(26):
        x=r.randint(0,319);l=r.randint(18,54);ph=r.random()*6;col=r.choice(['8A3F1A','5A2A14','5A2A14','C26A2E'])
        for k in range(l): c.px(x+(k*.12*(1 if i%2 else -1))+2.2*math.sin(k*.13+ph),8+k,col)
    for i,(x,y,a,b,w) in enumerate(((22,150,24,19,0),(92,166,17,13,1),(142,152,11,9,0),(286,142,27,24,0),(188,164,14,10,1),(252,172,19,12,0))): quartz(c,x,y,a,b,i+5,w)
    # woda
    lv=int(max(f(pool[0]),f(pool[1])))+1
    for x in range(pool[0]-3,pool[1]+4):
        e=min(x-pool[0]+3,pool[1]+3-x);top=lv-(2 if e<3 else(1 if e<7 else 0))
        for y in range(top,int(g(x))+5):
            c.px(x,y,'2B8CA0' if y<top+4 else '1B6478' if y<top+9 else '123E4C')
        c.px(x,top,'D6FBFF')
    # podloga: martwe liscie
    x=-40;i=0
    while x<330:
        l=r.randint(44,76)
        m=x+l/2
        if not(pool[0]-l*.7<m<pool[1]+l*.3): leaf(c,(x,g(x)+7),(x+l*.5,g(x+l*.5)+2),(x+l,g(x+l)+1),r.randint(5,6),B,'080606',seed=i)
        x+=r.randint(22,34);i+=1
    quartz(c,134,int(f(134))+1,13,10,61,True);quartz(c,300,int(f(300))+2,20,17,78)
    # okruchy humusu
    for i in range(40):
        x=r.randint(0,319)
        if pool[0]<x<pool[1]: continue
        y=int(g(x))+r.randint(2,6);k=r.randint(1,2)
        for a in range(k+1):
            for b in range(k): c.px(x+a,y-b,r.choice(['33241A','4F3725','1C1511']))
    # krawedz chodzenia: ciagla, najjasniejsza linia podloza
    for x in range(W):
        if not pool[0]-2<x<pool[1]+2:
            y=int(g(x))+3
            if c.a[y,x].sum()<130 and c.a[y-1,x].sum()<130: c.px(x,y,'8F6A3E'); c.px(x,y+1,'4F3725')
    # pusta skorupka ameby (dekor)
    art(c,54,int(f(54))+4,["  kkkk  "," kttttk ","ktbkkbtk"," kbbbbk ","  kkkk  "],{'k':'090807','t':'6A5238','b':'46341F'})
    put_hero(c,164,int(f(164))+4)
    art(c,204,int(g(204))+3,ALGAE,ALG);art(c,218,int(g(218))+4,ALG_S,ALG);art(c,96,int(f(96))+4,ALG_S,ALG)
    return c

def karta():
    """Jezyk wizualny: 3 klasy obiektow + etapy, x8"""
    c=C(320,84,'16292A')
    fl=lambda x0,x1,y,p:leaf(c,(x0,y+6),((x0+x1)/2,y+3),(x1,y+4),5,p,'0A1214',seed=1)
    fl(2,60,30,G);art(c,20,35,POL_S,POL);art(c,32,36,POLLEN,POL);art(c,42,35,POL_S,POL)
    fl(66,124,30,Y2);art(c,86,36,ALGAE,ALG);art(c,104,36,ALG_S,ALG)
    pot=["  kkkkkkkkkkkk  "," kTTTTTTTTTTTTk ","kttmmttttttmtttk","kbttttmmttttttbk"," kbbtttttttbbbk ","  kkbbbbbbbkkk  "];pp={'k':'0A1214','T':'F0CE92','t':'C08A48','b':'7A4E26','m':'99683A'}
    for i,x in enumerate((150,214,278)):
        fl(x-26,x+26,30,Y2);art(c,x,36,pot,pp)
        if i==0:
            for q in range(-5,6): c.px(x+q,32,'2B8CA0')
        if i==1: art(c,x,32,ALG_S,ALG)
        if i==2: art(c,x,32,ALGAE,ALG);dew(c,x+4,22,3)
    return c
ims=[]
for n,fn in(('concept_korona',korona),('concept_gestwina',gestwina),('concept_podloze',podloze),('concept_obiekty',karta)): save(fn(),n)
