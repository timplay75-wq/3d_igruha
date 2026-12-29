"""Собирает остальных врагов без магии: рыцарей со щитом и копьём, сильного рыцаря, молотобойца, лучников, воров и гоблинов.
Тела, копьё, молот и кинжал Quaternius (CC0), щиты, шлемы, рога, лук и колчан строятся здесь.
python3 tools/build_foes.py tools/source/hooded.glb tools/source/monarch.glb assets/models [имена моделей]"""
import sys,math,os
import numpy as np
from rig import Src,write_glb
from glbinfo import G
import build_knight as bk
from build_knight import one,sword,helmet,pauldron
from build_mage import hexc,part,flat,merge,skirt,belt,collar,blob,ring_part,grid,mantle,W4,ss

ANIMS={'Idle_Neutral','Idle_Sword','Run','Run_Back','Run_Left','Run_Right','Walk','Sword_Slash','HitRecieve','HitRecieve_2','Death'}

def tube(src,path,radii,bone,color,n=6,emis=0.0,squash=1.0,grad=None):
    """труба вдоль ломаной: рога, шипы, дуга лука, древки"""
    P=np.array(path,float); rings=[]
    side=np.array([0.31,0.77,0.55])
    for i,p in enumerate(P):
        d=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; d/=np.linalg.norm(d)
        a=np.cross(d,side); a/=np.linalg.norm(a); b=np.cross(d,a)
        rings.append([p+radii[i]*(a*math.cos(2*math.pi*u/n)+b*squash*math.sin(2*math.pi*u/n)) for u in range(n)])
    return ring_part(src,rings,one(src,bone),color,True,emis,False,0.05)

def shield(src,field,rim,cross):
    """щит на левом предплечье. В позе покоя рука вытянута вбок ладонью вниз: наружу смотрит +y, верх щита +z, вдоль руки x"""
    c=src.pos('Wrist.L')+[-0.03,0.10,0.0]; nu,nv=9,10; top,low=0.42,-0.54
    def wide(z): return 0.31 if z>-0.02 else 0.31*max(0.0,1-((-0.02-z)/0.53)**1.7)**0.62
    def sheet(out,grow=1.0):
        P=np.zeros((nv,nu,3))
        for v in range(nv):
            t=v/(nv-1); z=top+(low-top)*t**0.9
            for u in range(nu):
                s=2*u/(nu-1)-1; x=s*max(wide(z),0.012)*grow; zz=z*grow+(0.035*(1-s*s) if v==0 else 0)
                P[v,u]=[x,out-0.95*x*x-0.16*zz*zz,zz]
        return P
    def add(P,colors,flip):
        F=grid(P,False,flip); V=P.reshape(-1,3)+c; i=F.reshape(-1); J,W=one(src,'Wrist.L')(V)
        return flat(V[i],J[i],W[i],colors(F),0.0,0.04,(0,1,1,1))
    def face(F):
        u=(F%nu).mean(1); v=(F//nu).mean(1); col=np.broadcast_to(field,(len(F),3)).copy()
        col[(np.abs(u-(nu-1)/2)<0.9)|((v>2)&(v<4))]=cross
        col[(u<1)|(u>nu-2)|(v<1)|(v>nv-2)]=rim
        return col.repeat(3,0).reshape(-1,3)
    ps=[add(sheet(0.030),face,False),add(sheet(-0.012,0.985),lambda F:np.broadcast_to(bk.IRON,(len(F)*3,3)),True)]
    # кромка между лицом и изнанкой
    A,B=sheet(0.030),sheet(-0.012,0.985); loop=lambda Q:np.concatenate([Q[0],Q[1:,-1],Q[-1,-2::-1],Q[-2:0:-1,0]])
    for flip in (False,): ps.append(ring_part(src,[loop(A)+c,loop(B)+c],one(src,'Wrist.L'),rim,True,0.0,flip))
    ps.append(blob(src,c+[0,0.045,0.06],0.070,'Wrist.L',rim,0.0,8,(1,0.7,1)))
    return ps

def weapon(src,name,side='R',grow=(1,1,1),turn=1,tint=None,shift=0.0):
    """готовое оружие в кулаке: рукоять в нуле, остриё вверх. Место то же, что у вещей героя (MageVisual._give). turn=-1: остриём назад, обратным хватом"""
    g=G(os.path.join(os.path.dirname(os.path.abspath(__file__)),'source',name+'.glb')); a=g.j['meshes'][0]['primitives'][0]; A=a['attributes']
    V=g.acc(A['POSITION']).astype(float)*grow; C=g.acc(A['COLOR_0']).astype(float)[:,:3]
    if C.max()>1.01: C/=255
    i=g.acc(a['indices']).reshape(-1).astype(int) if 'indices' in a else np.arange(len(V))
    q=1.0 if side=='L' else -1.0; k=src.pos('Middle2.'+side); fist=np.array([k[0]-q*0.024,k[1]-0.033,(src.pos('Index2.'+side)[2]+src.pos('Pinky2.'+side)[2])/2])
    up=V[i][:,1]
    M=np.array([[q,0,0],[0,0,-q],[0,1,0]],float)@np.diag([turn,turn,1.0])
    V=(M@(V+[0,shift,0]).T).T+fist; J,W=one(src,'Wrist.'+side)(V)
    C=C[i]; emis=0.0
    if tint is not None:                                                          # клинок светится: светлые грани красим
        hot=(C.mean(1)>0.45)&(np.repeat(up.reshape(-1,3).mean(1),3)>0.05*grow[1]); C=np.where(hot[:,None],tint,C); emis=np.where(hot,0.55,0.0)
    return flat(V[i],J[i],W[i],C,emis,0.03,(0,1,1,1))

def body(src,cloth):
    ps=[part(src,('King_Body','Blue'),cloth),part(src,('King_Body','Metal'),bk.STEEL),part(src,('King_Body','Metal_Dark'),bk.STEEL_D),part(src,('King_Body','Beige'),bk.IRON),part(src,('King_Body','Skin'),bk.IRON)]
    return ps+[part(src,('King_Legs','DarkBrown'),bk.IRON),part(src,('King_Legs','Metal'),bk.STEEL),part(src,('King_Legs','Metal_Dark'),bk.STEEL_D),part(src,('King_Feet','Metal'),bk.STEEL_D)]

def shieldman(src,hooded,out):
    """щитоносец: сталь светлее, накидка песочная с красным, гребня нет, поэтому сверху не спутать с мечником"""
    bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#8f97a0'),hexc('#565d67'),hexc('#3b4049')
    sand,sand_d=hexc('#a8905e'),hexc('#5e4c30'); ps=body(src,sand)
    ps+=skirt(src,1.03,0.52,0.190,0.325,0.30,0.42,20,5,sand,sand_d,folds=7,amp=0.08,rag=0.02)
    ps+=skirt(src,1.03,0.56,0.186,0.300,0,0,6,5,bk.RED,bk.RED_D,folds=5,amp=0.05,rag=0.015,front=(0.42,0.44))
    ps+=belt(src,1.035,0.07,0.180,0.152,0.052,bk.LEATHER)+collar(src,bk.STEEL_D,y=1.47,r=0.118,h=0.05,lean=0.02)
    for s in 'LR': ps+=pauldron(src,s)
    ps+=helmet(src,False)
    # поперёк шлема красная полоса
    ps.append(ring_part(src,[[[x,1.735+0.185*math.sin(a),0.052+0.158*math.cos(a)] for x in(-0.03,0.03)] for a in np.linspace(0.35,2.6,9)],one(src,'Head'),bk.RED,False,0.0,True))
    ps+=sword(src,hooded,1.18,1.15)+shield(src,bk.RED,bk.STEEL,sand)
    write_glb(out,src,[merge('shieldman',ps,True)],ANIMS)

def heavy(src,hooded,out):
    """сильный рыцарь: чернёная сталь с золотом, рога, наплечники с шипами, пластины на бёдрах, двуручный меч"""
    bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#50555f'),hexc('#30343c'),hexc('#25282e')
    gold,bone=hexc('#b98a3a'),hexc('#cbbd9c'); red,red_d=hexc('#6e1d22'),hexc('#35101a'); ps=body(src,red)
    ps+=skirt(src,1.03,0.40,0.196,0.360,0.30,0.46,20,6,red,red_d,folds=8,amp=0.10,rag=0.05)
    # набедренные пластины внахлёст
    for k,(y0,y1,r) in enumerate([(1.02,0.86,0.225),(0.90,0.72,0.262)]):
        ps+=skirt(src,y0,y1,r-0.03,r+0.03,0.40,0.46,14,3,bk.STEEL if k==0 else bk.STEEL_D,None,folds=6,amp=0.05)
    ps+=belt(src,1.045,0.09,0.190,0.162,0.052,gold)+[blob(src,[0,1.045,0.232],0.050,'Hips',bone,0.0)]
    # нагрудник поверх кирасы
    ps.append(ring_part(src,[[[w*math.sin(t),y,0.045+d*math.cos(t)] for t in np.linspace(-1.15,1.15,8)] for y,w,d in [(1.47,.150,.135),(1.40,.195,.178),(1.28,.190,.190),(1.16,.160,.160)]],one(src,'Chest'),bk.STEEL,False,0.0,False))
    ps.append(ring_part(src,[[[0.200*math.sin(t),y,0.047+0.186*math.cos(t)] for t in np.linspace(-1.15,1.15,8)] for y in(1.405,1.372)],one(src,'Chest'),gold,False,0.0,False))
    ps+=collar(src,gold,y=1.48,r=0.135,h=0.08,lean=0.03)
    for s,q in(('L',1),('R',-1)):
        for p in pauldron(src,s):
            m=np.array([q*0.225,1.45,0.058]); p['V']=(p['V']-m)*[1.38,1.45,1.42]+m+[q*0.02,0.0,0]; ps.append(p)
        for x,y,h in((0.225,1.555,0.13),(0.315,1.525,0.15)): ps.append(tube(src,[[q*x,y,0.058],[q*(x+0.035),y+h*0.55,0.058],[q*(x+0.09),y+h,0.05]],[.032,.020,.002],'Shoulder.'+s,bone))
        ps.append(tube(src,[[q*0.115,1.775,0.05],[q*0.195,1.795,0.055],[q*0.255,1.865,0.075],[q*0.262,1.960,0.115],[q*0.225,2.030,0.155]],[.040,.036,.029,.018,.002],'Head',bone,7))
        ps.append(tube(src,[[q*0.108,1.772,0.05],[q*0.142,1.780,0.052]],[.050,.046],'Head',gold,7))
    ps+=helmet(src,False)
    ps.append(ring_part(src,[[[0.147*math.sin(t)*1.0,y,0.055+0.160*math.cos(t)] for t in np.linspace(0,2*math.pi,16,endpoint=False)] for y in(1.775,1.742)],one(src,'Head'),gold))
    ps+=sword(src,hooded,1.72,1.75)
    write_glb(out,src,[merge('heavy',ps,True)],ANIMS)

MOSS=dict(cloth='#5f6b3c',cloth_d='#353c24',leather='#6b4c33',leather_d='#41301f',coal='#33322f',skin='#a77d62',sash='#8c2a2c',wood='#a5713c',feather='#e6ded0',eyes=None)

def ranger(src,q,long=0.66):
    """тело без лат: капюшон, кожа, пояс. q: цвета"""
    c={k:hexc(v) if v else bk.EYES for k,v in q.items()}
    ps=[part(src,('Medieval_Body','Black'),c['coal']),part(src,('Medieval_Body','LightBrown'),c['cloth']),part(src,('Medieval_Body','DarkBrown'),c['leather']),part(src,('Medieval_Body','Skin'),c['skin'],grad=(0,1,1,1)),part(src,('Medieval_Body','Gold'),c['leather_d']),part(src,('Medieval_Body','Metal'),c['leather_d'])]
    ps+=[part(src,('Medieval_Feet','LightBrown'),c['leather_d']),part(src,('Medieval_Feet','DarkBrown'),c['leather']),part(src,('Medieval_Legs','Black'),c['coal'])]
    ps+=[part(src,('Medieval_Head','DarkBrown'),c['cloth'],jitter=0.07,grad=(0,1,1,1)),part(src,('Medieval_Head','Skin'),hexc('#1c1712'),grad=(0,1,1,1)),part(src,('Medieval_Head','Black'),c['coal'])]
    for s in(-1,1): ps.append(blob(src,[s*0.036,1.700,0.155],0.0145,'Head',c['eyes'],1.0,squash=(1.25,0.7,0.8)))
    ps+=skirt(src,1.10,long,0.160,0.265,0.22,0.36,18,5,c['cloth'],c['cloth_d'],folds=6,amp=0.08,rag=0.03)
    ps+=belt(src,1.09,0.065,0.163,0.138,0.062,c['sash'])+mantle(src,c['cloth_d'],None,y_top=1.55,drop=0.16,r_bot=0.235)
    return ps,c

def bowman(src,q,thick=1.0):
    """лучник: капюшон, колчан за спиной, лук в левой руке"""
    ps,c=ranger(src,q); leather,leather_d,wood,red,feather=c['leather'],c['leather_d'],c['wood'],c['sash'],c['feather']
    # ремень колчана через грудь
    ps.append(ring_part(src,[[[x,y,z+0.0],[x-0.03,y-0.035,z]] for x,y,z in [(-0.12,1.50,0.10),(-0.06,1.42,0.205),(0.03,1.29,0.225),(0.12,1.17,0.17)]],one(src,'Chest'),leather_d,False))
    a,b=np.array([0.13,1.13,-0.135]),np.array([-0.15,1.52,-0.165]); d=(b-a)/np.linalg.norm(b-a)
    ps.append(tube(src,[a,a+(b-a)*0.03,b,b+d*0.02],[.045,.062,.074,.080],'Chest',leather,8))
    ps.append(tube(src,[b-d*0.03,b+d*0.012],[.082,.084],'Chest',red,8))
    r=np.random.default_rng(3)
    for k in range(6):
        o=np.array([math.cos(k*1.05),0.5*math.sin(k*1.05),math.sin(k*1.05)])*0.040; h=0.15+0.05*r.random()
        ps.append(tube(src,[b+o,b+o+d*h],[.007,.007],'Chest',wood,4)); ps.append(tube(src,[b+o+d*(h-0.085),b+o+d*(h-0.07),b+o+d*h],[.006,.026,.022],'Chest',feather if k%3 else red,4))
    # лук: в кулаке, концами к стрелку (в позе покоя рука вдоль x, верх лука +z)
    g=src.pos('Wrist.L')+[0.075,-0.012,0.0]; path=[]; rad=[]
    for t in np.linspace(-1,1,13):
        q=abs(t); path.append(g+[0.03-0.20*q**1.7+(0.07*max(0,q-0.82)/0.18),0,0.72*t]); rad.append((0.021-0.010*q)*thick)
    ps.append(tube(src,path,rad,'Wrist.L',wood,6)); ps.append(tube(src,[g+[0.03,0,-0.075],g+[0.03,0,0.075]],[.027,.027],'Wrist.L',leather_d,6))
    print('лук: концы',np.round(path[0]-src.pos('Wrist.L'),3),np.round(path[-1]-src.pos('Wrist.L'),3))
    return ps,c,path

def archer(src,out):
    write_glb(out,src,[merge('archer',bowman(src,MOSS)[0],True)],ANIMS)

def marksman(src,out):
    """сильный лучник: тёмно-синий с золотом, латный наплечник, на луке золотые накладки, на капюшоне обруч с пером"""
    ps,c,path=bowman(src,dict(MOSS,cloth='#2f4668',cloth_d='#1b2740',leather='#4a3a34',leather_d='#2c2422',sash='#c0913a',wood='#6e2f24',feather='#e8c25a'),1.35)
    gold=hexc('#c0913a'); bk.STEEL,bk.STEEL_D=hexc('#8f97a0'),gold; ps+=pauldron(src,'L')
    ps+=mantle(src,gold,None,y_top=1.405,drop=0.022,r_top=0.225,r_bot=0.245)
    for i,j in((0,2),(12,10)): ps.append(tube(src,[path[i],path[(i+j)//2],path[j]],[.019,.024,.026],'Wrist.L',gold,6))
    # обруч и перо
    ps.append(ring_part(src,[[[0.139*math.sin(t),y+0.02*math.cos(t),0.035+0.150*math.cos(t)] for t in np.linspace(0,2*math.pi,16,endpoint=False)] for y in(1.800,1.772)],one(src,'Head'),gold))
    ps.append(tube(src,[[0.125,1.785,0.03],[0.165,1.89,-0.05],[0.180,1.955,-0.17],[0.170,1.935,-0.29]],[.012,.034,.036,.003],'Head',hexc('#e8e0d0'),5,squash=0.35))
    write_glb(out,src,[merge('marksman',ps,True)],ANIMS)

def thief(src,out,strong=False):
    """вор: тёмная одежда в обтяжку, маска, длинный шарф, по кинжалу в каждой руке. У сильного клинки зелёные от яда, на груди склянки"""
    q=dict(MOSS,cloth='#4b4257',cloth_d='#282331',leather='#3a3036',leather_d='#231d22',coal='#242228',sash='#b06a2c',eyes='#ffd75a')
    if strong: q.update(cloth='#2b3130',cloth_d='#151a19',leather='#3b3a2c',leather_d='#1f1f18',coal='#191b1c',sash='#5f9a3a',eyes='#a6ff5a')
    ps,c=ranger(src,q,0.84); scarf=c['sash']; dark=scarf*0.62
    ps+=collar(src,scarf,y=1.485,r=0.112,h=0.075,lean=0.03)
    # концы шарфа летят за спиной
    for x,l in((0.05,0.42),(-0.035,0.56)):
        ps.append(ring_part(src,[[[x-w,y,z],[x+w,y,z-0.012]] for y,z,w in[(1.51,-0.075,.030),(1.45,-0.165,.046),(1.45-l*0.5,-0.215,.050),(1.45-l,-0.245,.040)]],one(src,'Chest'),scarf if x>0 else dark,False))
    # маска до глаз
    ps.append(ring_part(src,[[[r*math.sin(t),y,0.040+(r+0.012)*math.cos(t)] for t in np.linspace(-1.2,1.2,8)] for y,r in[(1.678,.112),(1.63,.114),(1.575,.092)]],one(src,'Head'),c['leather_d'],False))
    steel=None
    if strong:
        steel=hexc('#7dff4a')
        ps.append(ring_part(src,[[[x,y,z],[x-0.045,y-0.03,z]] for x,y,z in [(0.13,1.50,0.10),(0.07,1.42,0.205),(-0.02,1.29,0.225),(-0.11,1.17,0.17)]],one(src,'Chest'),c['leather'],False))
        for x,y,z in((0.055,1.40,0.225),(0.0,1.31,0.240),(-0.055,1.23,0.215)): ps.append(blob(src,[x,y,z],0.032,'Chest',steel,0.7,6,(0.8,1.2,0.8)))
        bk.STEEL,bk.STEEL_D=hexc('#3d4442'),hexc('#262b2a')
        for s in 'LR': ps+=pauldron(src,s)
    for s in 'RL': ps.append(weapon(src,'dagger',s,(1.55,1.30,1.7),-1 if s=='L' else 1,steel))
    write_glb(out,src,[merge('thief',ps,True)],ANIMS)

def kettle(src,brim,rim):
    """шлем с широкими полями: сверху виден круг, ни с кем не спутать"""
    ring=lambda y,r:[[r*math.sin(t),y-0.012*math.cos(2*t),0.050+r*1.04*math.cos(t)] for t in np.linspace(0,2*math.pi,18,endpoint=False)]
    return [ring_part(src,[ring(1.800,.128),ring(1.758,.262)],one(src,'Head'),brim),ring_part(src,[ring(1.758,.262),ring(1.744,.250)],one(src,'Head'),rim),ring_part(src,[ring(1.744,.250),ring(1.770,.128)],one(src,'Head'),bk.IRON)]

def lance(src,main,gold,light):
    """турнирное копьё в правом кулаке: толстый конус в косую полоску, чашка перед рукой, противовес сзади"""
    k=src.pos('Middle2.R'); f=np.array([k[0]+0.024,k[1]-0.033,(src.pos('Index2.R')[2]+src.pos('Pinky2.R')[2])/2]); at=lambda z:f+[0,0,z]; B='Wrist.R'
    ps=[tube(src,[at(-0.62),at(-0.58),at(-0.20),at(-0.12)],[.020,.060,.056,.030],B,bk.LEATHER,8),tube(src,[at(-0.13),at(0.13)],[.026,.026],B,bk.IRON,6)]
    ps+=[tube(src,[at(0.10),at(0.13),at(0.20)],[.050,.215,.235],B,gold,12),tube(src,[at(0.20),at(0.185),at(0.19)],[.235,.200,.080],B,bk.STEEL_D,12)]
    n=9; r=lambda z:0.120-0.095*((z-0.19)/1.76)
    for i in range(n):
        a,b=0.19+1.76*i/n,0.19+1.76*(i+1)/n; ps.append(tube(src,[at(a),at(b)],[r(a),r(b)],B,main if i%2==0 else light,9))
    ps+=[tube(src,[at(1.93),at(1.97)],[.040,.040],B,gold,8),tube(src,[at(1.96),at(2.00),at(2.20)],[.030,.036,.003],B,bk.BLADE,6)]
    return ps

def spearman(src,out,strong=False):
    """копейщик: зелёно-синяя накидка, шлем с полями, щит того же цвета. Сильный: чернёная сталь с золотом, султан на шлеме, турнирное копьё"""
    if strong: bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#565c68'),hexc('#343943'),hexc('#262a31')
    else: bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#8f97a0'),hexc('#565d67'),hexc('#3b4049')
    teal,teal_d=(hexc('#1f5a5c'),hexc('#0f2f33')) if strong else (hexc('#3d8280'),hexc('#1f4648')); gold=hexc('#a07432'); white=hexc('#d8d2c0'); mark=gold if strong else white
    ps=body(src,teal)+skirt(src,1.03,0.52,0.190,0.325,0.30,0.42,20,5,teal,teal_d,folds=7,amp=0.08,rag=0.02)
    ps+=skirt(src,1.03,0.56,0.186,0.300,0,0,6,5,mark,mark*0.6,folds=5,amp=0.05,rag=0.015,front=(0.42,0.44))
    ps+=belt(src,1.035,0.07,0.180,0.152,0.052,bk.LEATHER)+collar(src,gold if strong else bk.STEEL_D,y=1.47,r=0.118,h=0.05,lean=0.02)
    for s,q in(('L',1),('R',-1)):
        for p in pauldron(src,s):
            if strong: m=np.array([q*0.225,1.45,0.058]); p['V']=(p['V']-m)*1.22+m
            ps.append(p)
    ps+=helmet(src,False)+kettle(src,bk.STEEL,gold if strong else bk.STEEL_D)
    if strong:
        for a in(-0.35,0,0.35): ps.append(tube(src,[[0.02*a,1.89,0.02],[0.10*a,2.02,-0.04],[0.26*a,2.04,-0.17],[0.34*a,1.93,-0.30]],[.014,.036,.040,.003],'Head',teal if a else white,5,squash=0.5))
    ps+=shield(src,teal,gold if strong else bk.STEEL,mark)
    if not strong: pole=[weapon(src,'spear','R',(1.55,1.06,1.55))]
    else: pole=lance(src,teal,gold,white)
    write_glb(out,src,[merge('spearman',ps,True)],ANIMS,[merge('Spear',pole,True)])

def hammerer(src,out):
    """молотобоец: ржавое железо и мех, шлем ведром, огромные наплечники, кожаный фартук, двуручный молот"""
    bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#7a736c'),hexc('#4b4540'),hexc('#2f2b29'); rust,rust_d=hexc('#a3562a'),hexc('#55290f'); fur=hexc('#8d7a62'); hide=hexc('#5a4130')
    ps=body(src,rust)+skirt(src,1.03,0.44,0.205,0.375,0.30,0.46,20,6,rust,rust_d,folds=8,amp=0.09,rag=0.05)
    ps+=skirt(src,1.05,0.46,0.205,0.330,0,0,8,6,hide,hide*0.6,folds=4,amp=0.05,rag=0.03,front=(0.62,0.70))
    ps+=belt(src,1.050,0.11,0.205,0.178,0.052,bk.IRON)+[blob(src,[0,1.050,0.250],0.062,'Hips',bk.STEEL,0.0,8,(1,1,0.5))]
    # бочонок кирасы: он шире всех
    ps.append(ring_part(src,[[[w*math.sin(t),y,0.040+d*math.cos(t)] for t in np.linspace(0,2*math.pi,14,endpoint=False)] for y,w,d in [(1.50,.150,.140),(1.42,.215,.200),(1.28,.232,.228),(1.14,.205,.195),(1.06,.190,.180)]],one(src,'Chest'),bk.STEEL,True))
    r=np.random.default_rng(5)
    for k in range(16):                                                            # меховой ворот
        t=2*math.pi*k/16; c=np.array([0.185*math.sin(t),1.500+0.012*r.normal(),0.030+0.165*math.cos(t)]); w=np.array([math.sin(t),0,math.cos(t)])
        ps.append(tube(src,[c-w*0.05+[0,0.03,0],c+w*0.02+[0,0.02,0],c+w*0.10+[0,-0.06-0.03*r.random(),0]],[.034,.048,.004],'Chest',fur*(0.85+0.3*r.random()),5))
    for s,q in(('L',1),('R',-1)):
        for p in pauldron(src,s):
            m=np.array([q*0.225,1.45,0.058]); p['V']=(p['V']-m)*[1.62,1.55,1.72]+m+[q*0.035,-0.005,0]; ps.append(p)
    # ведро вместо шлема с клювом: плоский верх, крест на лице
    ring=lambda y,k:[[k*0.150*math.sin(t),y,0.050+k*0.165*math.cos(t)] for t in np.linspace(0,2*math.pi,12,endpoint=False)]
    ps+=helmet(src,False)
    ps.append(ring_part(src,[ring(1.925,0.02),ring(1.920,0.86),ring(1.880,1.00),ring(1.74,1.06),ring(1.715,1.06)],one(src,'Head'),bk.STEEL))
    ps.append(ring_part(src,[ring(1.79,1.09),ring(1.745,1.11)],one(src,'Head'),bk.IRON))
    ps.append(ring_part(src,[[[x,1.945*1.0 if z<0.18 else y,z] for x in(-0.022,0.022)] for y,z in((1.93,-0.09),(1.93,0.05),(1.93,0.17),(1.86,0.235),(1.60,0.262),(1.50,0.225))],one(src,'Head'),rust,False))
    ps.append(weapon(src,'hammer','R',(1.75,1.50,2.1)))
    write_glb(out,src,[merge('hammerer',ps,True)],ANIMS)

def club(src,wood,wood_d,wrap,long=0.90,thick=1.0,iron=None):
    """корявая дубина в правом кулаке, толще к концу, с наростами. iron: обручи и шипы"""
    k=src.pos('Middle2.R'); f=np.array([k[0]+0.024,k[1]-0.033,(src.pos('Index2.R')[2]+src.pos('Pinky2.R')[2])/2]); at=lambda z,x=0.0,y=0.0:f+[x,y,z]; B='Wrist.R'; q=long/0.90; t=thick
    ps=[tube(src,[at(-0.15*q),at(-0.13*q),at(0.12*q),at(0.32*q,.012),at(0.52*q,-.006,.010),at(0.74*q,.010),at(0.86*q,.004),at(0.90*q)],[.018,.034,.030,.044*t,.066*t,.092*t,.082*t,.030*t],B,wood,7)]
    ps.append(tube(src,[at(-0.075),at(0.075)] if iron is None else [at(-0.17),at(0.30)],[.037,.037] if iron is None else [.040,.046],B,wrap,7))
    for i,(z,a) in enumerate(((0.50,0.6),(0.62,2.7),(0.72,4.4),(0.80,1.4),(0.66,5.6),(0.76,3.3),(0.58,1.9),(0.83,5.2))[:5 if iron is None else 8]):
        d=np.array([math.cos(a),math.sin(a),0.25 if iron is None else 0.10]); e=0.0 if iron is None else 0.045
        ps.append(tube(src,[at(z*q)+d*0.045*t,at(z*q)+d*0.092*t,at(z*q)+d*(0.118*t+e)],[.036,.026,.006] if iron is None else [.034,.030,.003],B,wood_d if iron is None else iron,5))
    if iron is not None:
        for z,w in((0.545,.074),(0.70,.094)): ps.append(tube(src,[at((z-0.022)*q),at((z+0.022)*q)],[w*t,(w+.003)*t],B,iron*0.6,8))
    return ps

def pouch(src,leather,dark,stone):
    """мешок с камнями на правом бедре, лямка через левое плечо, сверху торчат камни"""
    c=np.array([-0.205,0.945,0.085]); B='Hips'
    ring=lambda y,a,b:[[c[0]+a*math.sin(2*math.pi*u/9),c[1]+y,c[2]+b*math.cos(2*math.pi*u/9)] for u in range(9)]
    ps=[ring_part(src,[ring(0.105,.088,.100),ring(0.085,.074,.086),ring(0.03,.105,.120),ring(-0.06,.115,.132),ring(-0.125,.080,.092),ring(-0.145,.004,.004)],one(src,B),leather),ring_part(src,[ring(0.082,.080,.092),ring(0.066,.082,.094)],one(src,B),dark)]
    for i,(x,y,z,q) in enumerate(((-.030,.105,.040,.046),(.034,.110,.010,.042),(-.010,.112,-.045,.048),(.008,.142,.020,.038))): ps.append(blob(src,c+[x,y,z],q,B,stone*(0.85+0.1*i),0.0,6,(1.1,0.85,1.0)))
    def strap(V):
        w=W4(src,len(V)); k=ss(1.02,1.22,V[:,1]); return w.add('Hips',1-k).add('Chest',k).out()
    path=[(-.165,1.03,.140),(-.090,1.14,.232),(.000,1.27,.196),(.085,1.42,.156),(.128,1.515,.060),(.100,1.45,-.062),(.000,1.28,-.058),(-.110,1.12,-.050),(-.172,1.03,.020)]
    ps.append(ring_part(src,[[[x-.020,y+.016,z],[x+.020,y-.016,z]] for x,y,z in path],strap,dark,False))
    return ps

def gob_head(src,green,dark,pale,bone,nose=1.0,ears=1.0,size=1.0):
    """голова: широкий плоский череп, тяжёлые брови, острый подбородок, уши торчком, нос крючком, клыки снизу"""
    # голова: широкий плоский череп, тяжёлые брови, острый подбородок
    ps=[]; loop=lambda y,rx,rz,zc,n=12:[[rx*math.sin(2*math.pi*u/n),y,zc+rz*math.cos(2*math.pi*u/n)] for u in range(n)]
    H=one(src,'Head'); skull=[(1.909,.001,.001,.045),(1.905,.030,.035,.045),(1.880,.098,.105,.045),(1.820,.152,.150,.048),(1.750,.168,.162,.055),(1.690,.158,.158,.068),(1.625,.128,.138,.082),(1.570,.082,.102,.095),(1.540,.035,.050,.110)]
    ps.append(ring_part(src,[loop(*r) for r in skull],H,green)); ps.append(tube(src,[[0,1.49,0.040],[0,1.62,0.055]],[.056,.056],'Neck',dark,7))
    for q in(-1,1):
        ps.append(tube(src,[[q*0.010,1.755,0.232],[q*0.070,1.772,0.222],[q*0.140,1.800,0.150]],[.020,.028,.012],'Head',dark,5))              # бровь
        ps.append(blob(src,[q*0.066,1.727,0.193],0.034,'Head',hexc('#ffd23a'),0.85,8,(1.15,0.80,0.75))); ps.append(blob(src,[q*0.062,1.724,0.217],0.012,'Head',hexc('#1a1408'),0.0,6,(0.8,1.5,0.6)))
        # ухо: лист от виска вбок и чуть назад, внутри светлее
        def ear(k,z,c,q=q):
            top=[[.140,1.790],[.235,1.855],[.345,1.905],[.500,1.935]]; low=[[.150,1.690],[.240,1.725],[.350,1.810],[.500,1.930]]; back=[0.0,-.030,-.065,-.120]; A=[]; B=[]
            top=[[.140+(x-.140)*ears,1.79+(y-1.79)*ears] for x,y in top]; low=[[.150+(x-.150)*ears,1.69+(y-1.69)*(0.35+0.65*ears)] for x,y in low]; low[-1]=[top[-1][0],top[-1][1]-.005]
            for a,b,d in zip(top,low,back):
                mid=[(a[0]+b[0])/2,(a[1]+b[1])/2]; A.append([q*(mid[0]+(a[0]-mid[0])*k),mid[1]+(a[1]-mid[1])*k,.050+d+z]); B.append([q*(mid[0]+(b[0]-mid[0])*k),mid[1]+(b[1]-mid[1])*k,.050+d+z])
            M=[[(a[0]+b[0])/2,(a[1]+b[1])/2,a[2]-0.022] for a,b in zip(A,B)]
            return ring_part(src,[A,M,B],H,c,False,0.0,q<0)
        ps+=[ear(1.0,0.0,green),ear(0.62,0.012,hexc('#b08a55'))]
        ps.append(tube(src,[[q*0.052,1.588,0.190],[q*0.056,1.622,0.203],[q*0.058,1.650,0.206]],[.013,.011,.001],'Head',bone,4))             # клык торчит снизу
    # длинный нос крючком и щель рта
    ps.append(tube(src,[[0,1.752+(y-1.752)*(0.4+0.6*nose),0.190+(z-0.190)*nose] for y,z in((1.752,0.190),(1.728,0.262),(1.690,0.335),(1.640,0.378),(1.612,0.372))],[.026,.036,.034,.024,.004],'Head',pale,7))
    for q in(-1,1): ps.append(blob(src,[q*0.026,1.690,0.258],0.022,'Head',pale,0.0,6))
    ps.append(tube(src,[[-0.088,1.622,0.176],[-0.045,1.606,0.204],[0,1.602,0.214],[0.045,1.606,0.204],[0.088,1.622,0.176]],[.003,.012,.013,.012,.003],'Head',hexc('#2b1a16'),4,squash=0.8))
    m=np.array([0,1.60,0.050])
    for p in ps: p['V']=(p['V']-m)*size+m
    return ps

def goblin(src,out):
    """гоблин: тощий, зелёный и лысый, голова велика для тела. Из одежды тряпка на верёвке. Дубинка и мешок с камнями отдельными узлами: игра показывает что-то одно"""
    green,dark,pale=hexc('#668f38'),hexc('#466628'),hexc('#8aa950'); rag,rag_d,rope=hexc('#7d5a36'),hexc('#45301d'),hexc('#b39a68'); wood,wood_d=hexc('#8a5f36'),hexc('#553a22'); bone=hexc('#e6dcb8')
    def loop(y,rx,rz,zc,n=12,back=1.0): return [[rx*math.sin(2*math.pi*u/n),y,zc+rz*math.cos(2*math.pi*u/n)*(back if math.cos(2*math.pi*u/n)<0 else 1.0)] for u in range(n)]
    def spine(V):
        w=W4(src,len(V)); y=V[:,1]; left=np.ones(len(V))
        for b,at in(('Hips',1.09),('Abdomen',1.20),('Torso',1.33)): k=ss(at-0.05,at+0.05,y); w.add(b,left*(1-k)); left=left*k
        return w.add('Chest',left).out()
    # впалая грудь и круглый живот
    ps=[ring_part(src,[loop(*r) for r in[(1.545,.050,.050,.045),(1.500,.095,.070,.042),(1.450,.158,.092,.045),(1.370,.150,.105,.055),(1.270,.124,.108,.074),(1.170,.140,.140,.092),(1.090,.138,.126,.080),(1.010,.118,.098,.060),(0.955,.055,.055,.055)]],spine,green)]
    for q,s in((1,'L'),(-1,'R')):
        A=lambda n:src.pos(n+'.'+s); u,l,w=A('UpperArm'),A('LowerArm'),A('Wrist'); arm=[]
        for t,r in((-0.25,.050),(0.05,.056),(0.45,.044),(0.92,.036),(1.08,.040),(1.35,.048),(1.85,.032),(2.02,.034)):
            c=u+(l-u)*t if t<=1 else l+(w-l)*(t-1); arm.append([[c[0],c[1]+r*math.cos(2*math.pi*k/7),c[2]+r*math.sin(2*math.pi*k/7)] for k in range(7)])
        def aw(V,s=s,a=abs(l[0]),b=abs(w[0])):
            x=np.abs(V[:,0]); k=ss(a-0.03,a+0.03,x); m=ss(b-0.02,b+0.02,x); return W4(src,len(V)).add('UpperArm.'+s,1-k).add('LowerArm.'+s,k*(1-m)).add('Wrist.'+s,k*m).out()
        ps.append(ring_part(src,arm,aw,green,True,0.0,q<0)); ps.append(blob(src,u+[0,0.005,0],0.062,'UpperArm.'+s,green,0.0,7))
        # тряпица на запястье
        ps.append(tube(src,[l+(w-l)*0.74,l+(w-l)*0.96],[.043,.041],'LowerArm.'+s,rag,7))
        hip,knee=A('UpperLeg'),A('LowerLeg'); ank=np.array([knee[0],0.085,0.045]); leg=[]
        for t,r in((-0.02,.040),(0.05,.066),(0.14,.078),(0.55,.060),(0.93,.045),(1.03,.054),(1.20,.050),(1.45,.052),(1.85,.031),(2.03,.036)):
            c=hip+(knee-hip)*t if t<=1 else knee+(ank-knee)*(t-1); leg.append([[c[0]+r*math.sin(2*math.pi*k/7),c[1],c[2]+r*math.cos(2*math.pi*k/7)] for k in range(7)])
        def lw(V,s=s,a=knee[1]): k=1-ss(a-0.05,a+0.05,V[:,1]); return W4(src,len(V)).add('UpperLeg.'+s,1-k).add('LowerLeg.'+s,k).out()
        ps.append(ring_part(src,leg,lw,green))
        # большие босые ступни, три пальца
        f=one(src,'Foot.'+s); x=ank[0]; foot=lambda z,wd,h:[[x+wd*math.sin(2*math.pi*k/8),max(0.0,h*0.5+h*0.62*math.cos(2*math.pi*k/8)),z] for k in range(8)]
        ps.append(ring_part(src,[foot(-0.035,.012,.05),foot(-0.02,.042,.09),foot(0.05,.050,.125),foot(0.14,.064,.075),foot(0.20,.066,.055),foot(0.215,.030,.030)],f,dark,True,0.0,True))
        for d in(-0.045,0,0.045): ps.append(blob(src,[x+d,0.026,0.222-abs(d)*0.3],0.027,'Foot.'+s,green,0.0,6,(0.85,0.95,1.5)))
    # кисти от прежнего тела, крупнее
    h=part(src,('Medieval_Body','Skin'),green,grad=(0,1,1,1)); m=np.abs(h['V'][:,0])>0.50
    keep=m.reshape(-1,3).all(1); pick=np.repeat(keep,3); h={k:(v[pick] if k!='F' else np.arange(pick.sum()).reshape(-1,3)) for k,v in h.items()}
    for q,s in((1,'L'),(-1,'R')): w=src.pos('Wrist.'+s); i=h['V'][:,0]*q>0; h['V'][i]=(h['V'][i]-w)*[1.10,1.35,1.22]+w
    ps.append(h)
    ps+=gob_head(src,green,dark,pale,bone)
    # верёвка и тряпка: спереди длинный лоскут, сзади короткий
    ps+=belt(src,1.045,0.035,0.140,0.118,0.070,rope,n=12); ps.append(blob(src,[0.075,1.045,0.182],0.028,'Hips',rope,0.0,6))
    ps+=skirt(src,1.045,0.66,0.138,0.215,0,0,7,5,rag,rag_d,folds=5,amp=0.07,rag=0.035,front=(0.62,0.50),zoff=0.075)
    b=skirt(src,1.045,0.74,0.138,0.205,0,0,7,4,rag_d,rag_d*0.7,folds=5,amp=0.07,rag=0.035,front=(0.80,0.62),zoff=-0.066)
    for p in b: p['V'][:,2]*=-1; p['N'][:,2]*=-1; p['F']=p['F'][:,::-1]
    ps+=b
    for q in(-1,1): ps.append(ring_part(src,[[[q*0.105,1.055,0.128],[q*0.140,1.055,0.080]],[[q*0.128,0.955,0.135],[q*0.166,0.965,0.075]],[[q*0.150,0.875,0.110],[q*0.158,0.880,0.090]]],one(src,'Hips'),rag,False))
    write_glb(out,src,[merge('goblin',ps,True)],ANIMS,[merge('Club',club(src,wood,wood_d,rag),True),merge('Pouch',pouch(src,hexc('#8a6238'),hexc('#4a3220'),hexc('#9aa0a8')),True)])

def hobgoblin(src,out):
    """хобгоблин: ростом и сложением с человека, кожа темнее, уши и нос короче. Штаны и сапоги, меховая юбка, ремень и наплечник, на макушке чёрный хвост волос, в кулаке дубина с железом"""
    green,dark,pale=hexc('#4a6236'),hexc('#2f4126'),hexc('#5f7843'); fur,fur_d=hexc('#6d5a48'),hexc('#3a2e26'); hide,hide_d=hexc('#5c3f2c'),hexc('#33231a'); hair=hexc('#1c1a1e'); iron=hexc('#8b9099'); bone=hexc('#e0d5b0')
    ps=[part(src,('Medieval_Legs','Black'),hexc('#3b332f')),part(src,('Medieval_Feet','LightBrown'),hide_d),part(src,('Medieval_Feet','DarkBrown'),hide)]
    def spine(V):
        w=W4(src,len(V)); y=V[:,1]; left=np.ones(len(V))
        for b,at in(('Hips',1.09),('Abdomen',1.20),('Torso',1.33)): k=ss(at-0.05,at+0.05,y); w.add(b,left*(1-k)); left=left*k
        return w.add('Chest',left).out()
    loop=lambda y,rx,rz,zc,n=14:[[rx*math.sin(2*math.pi*u/n),y,zc+rz*math.cos(2*math.pi*u/n)] for u in range(n)]
    # широкие плечи, грудь бочкой, узкий пояс
    ps.append(ring_part(src,[loop(*r) for r in[(1.560,.070,.068,.035),(1.520,.135,.095,.030),(1.465,.215,.128,.035),(1.390,.222,.150,.050),(1.300,.196,.142,.055),(1.200,.166,.124,.058),(1.110,.162,.120,.058),(1.020,.168,.125,.050)]],spine,green))
    C=one(src,'Chest'); A=one(src,'Abdomen')
    for q in(-1,1):
        ps.append(blob(src,[q*0.086,1.402,0.142],0.090,'Chest',pale,0.0,8,(1.10,0.72,0.62)))
        for y in(1.225,1.165): ps.append(blob(src,[q*0.046,y,0.158],0.046,'Abdomen',pale,0.0,6,(0.95,0.68,0.55)))
    for q,s in((1,'L'),(-1,'R')):
        P=lambda n:src.pos(n+'.'+s); u,l,w=P('UpperArm'),P('LowerArm'),P('Wrist'); arm=[]
        for t,r in((-0.15,.070),(0.10,.086),(0.45,.080),(0.90,.056),(1.08,.062),(1.32,.070),(1.80,.045),(2.02,.044)):
            c=u+(l-u)*t if t<=1 else l+(w-l)*(t-1); arm.append([[c[0],c[1]+r*math.cos(2*math.pi*k/8),c[2]+r*math.sin(2*math.pi*k/8)] for k in range(8)])
        def aw(V,s=s,a=abs(l[0]),b=abs(w[0])):
            x=np.abs(V[:,0]); k=ss(a-0.03,a+0.03,x); m=ss(b-0.02,b+0.02,x); return W4(src,len(V)).add('UpperArm.'+s,1-k).add('LowerArm.'+s,k*(1-m)).add('Wrist.'+s,k*m).out()
        ps.append(ring_part(src,arm,aw,green,True,0.0,q<0)); ps.append(blob(src,u+[q*0.02,0.012,0],0.098,'UpperArm.'+s,green,0.0,8))
        ps.append(tube(src,[l+(w-l)*0.45,l+(w-l)*0.92],[.076,.056],'LowerArm.'+s,hide,8)); ps.append(tube(src,[l+(w-l)*0.60,l+(w-l)*0.68],[.079,.074],'LowerArm.'+s,iron,8))
    h=part(src,('Medieval_Body','Skin'),green,grad=(0,1,1,1)); keep=(np.abs(h['V'][:,0])>0.50).reshape(-1,3).all(1); pick=np.repeat(keep,3)
    h={k:(v[pick] if k!='F' else np.arange(pick.sum()).reshape(-1,3)) for k,v in h.items()}
    for q,s in((1,'L'),(-1,'R')): w=src.pos('Wrist.'+s); i=h['V'][:,0]*q>0; h['V'][i]=(h['V'][i]-w)*[1.10,1.40,1.25]+w
    ps.append(h); ps.append(tube(src,[[0,1.47,0.030],[0,1.62,0.050]],[.092,.074],'Neck',green,8))
    ps+=gob_head(src,green,dark,pale,bone,0.55,0.62,0.86)
    # чёрный хвост волос и бакенбарды
    ps.append(tube(src,[[0,1.835,0.03],[0,1.905,-0.01]],[.050,.034],'Head',hair,7)); ps.append(tube(src,[[0,1.895,0.0],[0,1.950,-0.06],[0,1.900,-0.160],[0,1.740,-0.205]],[.026,.046,.044,.004],'Head',hair,6)); ps.append(tube(src,[[0,1.878,0.008],[0,1.905,-0.012]],[.042,.040],'Head',iron,7))
    # ремень через грудь, один наплечник из меха и железа
    ps.append(ring_part(src,[[[x-.030,y-.022,z],[x+.030,y+.022,z]] for x,y,z in [(.150,1.10,.130),(.085,1.24,.205),(.0,1.375,.212),(-.110,1.485,.155),(-.150,1.545,.035),(-.110,1.480,-.090),(.0,1.36,-.105),(.110,1.20,-.080),(.165,1.08,-.02)]],spine,hide,False))
    bk.STEEL,bk.STEEL_D=iron*0.8,hide_d
    for p in pauldron(src,'R'): m=np.array([-0.225,1.45,0.058]); p['V']=(p['V']-m)*[1.25,1.30,1.35]+m+[-0.01,0.015,0]; ps.append(p)
    for x,h_ in((-0.215,0.10),(-0.300,0.12)): ps.append(tube(src,[[x,1.545,0.058],[x-0.03,1.545+h_*0.6,0.058],[x-0.075,1.545+h_,0.05]],[.026,.017,.002],'Shoulder.R',bone))
    r=np.random.default_rng(9)
    for k in range(14):
        t=2*math.pi*k/14; c=np.array([0.150*math.sin(t),1.520,0.030+0.120*math.cos(t)]); o=np.array([math.sin(t),0,math.cos(t)]); ps.append(tube(src,[c-o*0.05+[0,.02,0],c+o*0.02+[0,.012,0],c+o*0.075+[0,-0.05-0.03*r.random(),0]],[.026,.038,.003],'Chest',fur*(0.85+0.3*r.random()),5))
    # пояс с железной бляхой, меховая юбка до середины бедра
    ps+=skirt(src,1.05,0.70,0.172,0.255,0.0,0.0,18,4,fur,fur_d,folds=9,amp=0.10,rag=0.05); ps+=skirt(src,1.05,0.60,0.182,0.275,0,0,6,5,hide,hide_d,folds=4,amp=0.05,rag=0.03,front=(0.42,0.36))
    ps+=belt(src,1.050,0.085,0.180,0.142,0.052,hide_d)+[blob(src,[0,1.050,0.205],0.050,'Hips',iron,0.0,8,(1,1,0.5))]
    write_glb(out,src,[merge('hobgoblin',ps+club(src,hexc('#6f4c2e'),hexc('#3f2b1a'),hide,1.22,1.42,iron),True)],ANIMS)

if __name__=='__main__':
    king=lambda:Src(sys.argv[2]); hood=lambda:Src(sys.argv[1]); out=sys.argv[3]
    made=dict(knight_shield=lambda f:shieldman(king(),hood(),f),knight_heavy=lambda f:heavy(king(),hood(),f),archer=lambda f:archer(hood(),f),
        knight_spear=lambda f:spearman(king(),f),knight_spear_strong=lambda f:spearman(king(),f,True),knight_hammer=lambda f:hammerer(king(),f),
        marksman=lambda f:marksman(hood(),f),thief=lambda f:thief(hood(),f),thief_strong=lambda f:thief(hood(),f,True),goblin=lambda f:goblin(hood(),f),hobgoblin=lambda f:hobgoblin(hood(),f))
    for n in sys.argv[4:] or made: made[n](out+'/%s.glb'%n)
