"""Собирает остальных врагов без магии: рыцарей со щитом и копьём, сильного рыцаря, молотобойца, лучников, воров и гоблинов.
Тела, копьё, молот и кинжал Quaternius (CC0), щиты, шлемы, рога, лук и колчан строятся здесь.
python3 tools/build_foes.py tools/source/hooded.glb tools/source/monarch.glb assets/models [имена моделей]"""
import sys,math,os
import numpy as np
from rig import Src,write_glb
from glbinfo import G
import build_knight as bk
from build_knight import one,sword,helmet,pauldron
from build_mage import hexc,sleeve,part,flat,merge,skirt,belt,collar,blob,ring_part,grid,mantle,W4,ss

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

def bow_set(src,c,thick=1.0):
    """лук в левом кулаке и колчан за спиной"""
    ps=[]; leather,leather_d,wood,red,feather=c['leather'],c['leather_d'],c['wood'],c['sash'],c['feather']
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
    return ps,path

def bowman(src,q,thick=1.0):
    """лучник: капюшон, колчан за спиной, лук в левой руке"""
    ps,c=ranger(src,q)
    bow,path=bow_set(src,c,thick)
    return ps+bow,c,path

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

def club(src,wood,wood_d,wrap,long=0.90,thick=1.0):
    """корявая дубина в правом кулаке, толще к концу, с наростами"""
    k=src.pos('Middle2.R'); f=np.array([k[0]+0.024,k[1]-0.033,(src.pos('Index2.R')[2]+src.pos('Pinky2.R')[2])/2]); at=lambda z,x=0.0,y=0.0:f+[x,y,z]; B='Wrist.R'; q=long/0.90; t=thick
    ps=[tube(src,[at(-0.15*q),at(-0.13*q),at(0.12*q),at(0.32*q,.012),at(0.52*q,-.006,.010),at(0.74*q,.010),at(0.86*q,.004),at(0.90*q)],[.018,.034,.030,.044*t,.066*t,.092*t,.082*t,.030*t],B,wood,7)]
    ps.append(tube(src,[at(-0.075*q*q),at(0.075 if q<1.1 else 0.28)],[.037,.037 if q<1.1 else .046],B,wrap,7))
    for z,a in((0.50,0.6),(0.62,2.7),(0.72,4.4),(0.80,1.4),(0.66,5.6)):
        d=np.array([math.cos(a),math.sin(a),0.25]); ps.append(tube(src,[at(z*q)+d*0.045*t,at(z*q)+d*0.092*t,at(z*q)+d*0.118*t],[.036*t,.026*t,.006],B,wood_d,5))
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

def gob_head(src,green,dark,pale,bone,nose=1.0,ears=1.0,size=1.0,fangs=True):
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
        if fangs: ps.append(tube(src,[[q*0.052,1.588,0.190],[q*0.056,1.622,0.203],[q*0.058,1.650,0.206]],[.013,.011,.001],'Head',bone,4))             # клык торчит снизу
    # длинный нос крючком и щель рта
    ps.append(tube(src,[[0,1.752+(y-1.752)*(0.4+0.6*nose),0.190+(z-0.190)*nose] for y,z in((1.752,0.190),(1.728,0.262),(1.690,0.335),(1.640,0.378),(1.612,0.372))],[.026,.036,.034,.024,.004],'Head',pale,7))
    for q in(-1,1): ps.append(blob(src,[q*0.026,1.690,0.258],0.022,'Head',pale,0.0,6))
    ps.append(tube(src,[[-0.088,1.622,0.176],[-0.045,1.606,0.204],[0,1.602,0.214],[0.045,1.606,0.204],[0.088,1.622,0.176]],[.003,.012,.013,.012,.003],'Head',hexc('#2b1a16'),4,squash=0.8))
    m=np.array([0,1.60,0.050])
    for p in ps: p['V']=(p['V']-m)*size+m
    return ps

GOB=dict(green='#668f38',dark='#466628',pale='#8aa950',rag='#7d5a36',rag_d='#45301d',rope='#b39a68')
def gob_body(src,q,bulk=0.0,nose=1.0,ears=1.0,head=1.0,fangs=True):
    """голый лысый гоблин: из одежды тряпка на верёвке. bulk: 0 тощий с круглым животом, 1 здоровяк с широкой грудью"""
    q=dict(GOB,**q); green,dark,pale,rag,rag_d,rope=[hexc(q[k]) for k in('green','dark','pale','rag','rag_d','rope')]; bone=hexc('#e6dcb8'); m=bulk
    mix=lambda A,B:[tuple(np.array(a)*(1-m)+np.array(b)*m) for a,b in zip(A,B)]
    def loop(y,rx,rz,zc,n=12): return [[rx*math.sin(2*math.pi*u/n),y,zc+rz*math.cos(2*math.pi*u/n)] for u in range(n)]
    def spine(V):
        w=W4(src,len(V)); y=V[:,1]; left=np.ones(len(V))
        for b,at in(('Hips',1.09),('Abdomen',1.20),('Torso',1.33)): k=ss(at-0.05,at+0.05,y); w.add(b,left*(1-k)); left=left*k
        return w.add('Chest',left).out()
    thin=[(1.545,.050,.050,.045),(1.500,.095,.070,.042),(1.450,.158,.092,.045),(1.370,.150,.105,.055),(1.270,.124,.108,.074),(1.170,.140,.140,.092),(1.090,.138,.126,.080),(1.010,.118,.098,.060),(0.955,.055,.055,.055)]
    wide=[(1.560,.075,.070,.035),(1.520,.135,.095,.030),(1.465,.220,.130,.035),(1.390,.226,.156,.050),(1.290,.200,.150,.058),(1.180,.182,.150,.070),(1.090,.176,.142,.066),(1.010,.160,.120,.055),(0.940,.075,.070,.050)]
    ps=[ring_part(src,[loop(*r) for r in mix(thin,wide)],spine,green)]
    if m>0.3:
        for q_ in(-1,1): ps.append(blob(src,[q_*(0.066+0.022*m),1.402,0.096+0.052*m],0.050+0.044*m,'Chest',pale,0.0,8,(1.10,0.72,0.62)))
    if m>0.8: ps.append(tube(src,[[0,1.47,0.030],[0,1.62,0.050]],[.092,.074],'Neck',green,8))
    for q_,s in((1,'L'),(-1,'R')):
        A=lambda n:src.pos(n+'.'+s); u,l,w=A('UpperArm'),A('LowerArm'),A('Wrist'); arm=[]
        for t,r in mix(((-0.25,.050),(0.05,.056),(0.45,.044),(0.92,.036),(1.08,.040),(1.35,.048),(1.85,.032),(2.02,.034)),((-0.15,.072),(0.10,.088),(0.45,.082),(0.90,.056),(1.08,.062),(1.32,.072),(1.80,.046),(2.02,.045))):
            c=u+(l-u)*t if t<=1 else l+(w-l)*(t-1); arm.append([[c[0],c[1]+r*math.cos(2*math.pi*k/8),c[2]+r*math.sin(2*math.pi*k/8)] for k in range(8)])
        def aw(V,s=s,a=abs(l[0]),b=abs(w[0])):
            x=np.abs(V[:,0]); k=ss(a-0.03,a+0.03,x); e=ss(b-0.02,b+0.02,x); return W4(src,len(V)).add('UpperArm.'+s,1-k).add('LowerArm.'+s,k*(1-e)).add('Wrist.'+s,k*e).out()
        ps.append(ring_part(src,arm,aw,green,True,0.0,q_<0)); ps.append(blob(src,u+[q_*0.02*m,0.005+0.007*m,0],0.062+0.038*m,'UpperArm.'+s,green,0.0,8))
        ps.append(tube(src,[l+(w-l)*0.74,l+(w-l)*0.96],[.043+.016*m,.041+.012*m],'LowerArm.'+s,rag,7))
        hip,knee=A('UpperLeg'),A('LowerLeg'); ank=np.array([knee[0],0.085,0.045]); leg=[]
        for t,r in mix(((-0.02,.040),(0.05,.066),(0.14,.078),(0.55,.060),(0.93,.045),(1.03,.054),(1.20,.050),(1.45,.052),(1.85,.031),(2.03,.036)),((-0.02,.060),(0.05,.095),(0.14,.112),(0.55,.096),(0.93,.066),(1.03,.074),(1.20,.074),(1.45,.082),(1.85,.050),(2.03,.052))):
            c=hip+(knee-hip)*t if t<=1 else knee+(ank-knee)*(t-1); leg.append([[c[0]+r*math.sin(2*math.pi*k/8),c[1],c[2]+r*math.cos(2*math.pi*k/8)] for k in range(8)])
        def lw(V,s=s,a=knee[1]): k=1-ss(a-0.05,a+0.05,V[:,1]); return W4(src,len(V)).add('UpperLeg.'+s,1-k).add('LowerLeg.'+s,k).out()
        ps.append(ring_part(src,leg,lw,green))
        # большие босые ступни, три пальца
        g=1+0.22*m; f=one(src,'Foot.'+s); x=ank[0]; foot=lambda z,wd,h:[[x+g*wd*math.sin(2*math.pi*k/8),max(0.0,h*0.5+h*0.62*math.cos(2*math.pi*k/8)),z] for k in range(8)]
        ps.append(ring_part(src,[foot(-0.035,.012,.05),foot(-0.02,.042,.09),foot(0.05,.050,.125),foot(0.14,.064,.075),foot(0.20,.066,.055),foot(0.215,.030,.030)],f,dark,True,0.0,True))
        for d in(-0.045,0,0.045): ps.append(blob(src,[x+d*g,0.026,0.222-abs(d)*0.3],0.027*g,'Foot.'+s,green,0.0,6,(0.85,0.95,1.5)))
    # кисти от прежнего тела, крупнее
    h=part(src,('Medieval_Body','Skin'),green,grad=(0,1,1,1)); keep=(np.abs(h['V'][:,0])>0.50).reshape(-1,3).all(1); pick=np.repeat(keep,3); h={k:(v[pick] if k!='F' else np.arange(pick.sum()).reshape(-1,3)) for k,v in h.items()}
    for q_,s in((1,'L'),(-1,'R')): w=src.pos('Wrist.'+s); i=h['V'][:,0]*q_>0; h['V'][i]=(h['V'][i]-w)*[1.10,1.35+0.08*m,1.22+0.06*m]+w
    ps.append(h)
    ps+=gob_head(src,green,dark,pale,bone,nose,ears,head,fangs)
    # верёвка и тряпка: спереди длинный лоскут, сзади короткий
    k=1+0.30*m
    ps+=belt(src,1.045,0.035,0.140*k,0.118*k,0.070-0.006*m,rope,n=12); ps.append(blob(src,[0.075*k,1.045,0.070+0.112*k],0.028,'Hips',rope,0.0,6))
    f=skirt(src,1.045,0.66,0.138,0.215,0,0,7,5,rag,rag_d,folds=5,amp=0.07,rag=0.035,front=(0.62,0.50),zoff=0.075)
    b=skirt(src,1.045,0.74,0.138,0.205,0,0,7,4,rag_d,rag_d*0.7,folds=5,amp=0.07,rag=0.035,front=(0.80,0.62),zoff=-0.066)
    for p in b: p['V'][:,2]*=-1; p['N'][:,2]*=-1; p['F']=p['F'][:,::-1]
    for p in f+b: p['V']=(p['V']-[0,0,0.066])*[k,1,k]+[0,0,0.066]
    ps+=f+b
    for q_ in(-1,1): ps.append(ring_part(src,[[[k*q_*x,y,0.066+k*(z-0.066)] for x,y,z in row] for row in [[(.105,1.055,.128),(.140,1.055,.080)],[(.128,.955,.135),(.166,.965,.075)],[(.150,.875,.110),(.158,.880,.090)]]],one(src,'Hips'),rag,False))
    return ps

def goblin(src,out):
    """мелкий гоблин: тощий, голова велика для тела. Дубинка и мешок с камнями отдельными узлами: игра показывает что-то одно"""
    ps=gob_body(src,{})
    write_glb(out,src,[merge('goblin',ps,True)],ANIMS,[merge('Club',club(src,hexc('#8a5f36'),hexc('#553a22'),hexc('#7d5a36')),True),merge('Pouch',pouch(src,hexc('#8a6238'),hexc('#4a3220'),hexc('#9aa0a8')),True)])

def goblin_big(src,out):
    """гоблин покрупнее: крепче и чуть темнее мелкого. Лук с колчаном и кинжал отдельными узлами"""
    ps=gob_body(src,dict(green='#567d34',dark='#3a5725',pale='#74953f',rag='#6b4a34',rag_d='#38261b'),0.45,0.90,0.85,0.93)
    c={k:hexc(v) if v else None for k,v in dict(MOSS,leather='#7a4f2e',leather_d='#3f2a1c',wood='#8a5a30',sash='#a8502c').items()}
    knife=[weapon(src,'dagger','R',(1.9,1.75,2.0),-1)]
    write_glb(out,src,[merge('goblin_big',ps,True)],ANIMS,[merge('Bow',bow_set(src,c,1.2)[0],True),merge('Dagger',knife,True)])

def goblin_shaman(src,out):
    """шаман-самоучка: чужая мантия огненного мага велика, рвана и волочится, на поясе книга вверх ногами, в кулаке кривая палка с привязанным светящимся камнем"""
    ps=gob_body(src,dict(green='#567d34',dark='#3a5725',pale='#74953f',rag='#6b4a34',rag_d='#38261b'),0.45,1.0,0.90,0.95,False)
    red,red_d,patch,gold,wood,wood_d,rope=[hexc(c) for c in('#8a3428','#45201c','#6d6238','#a8853c','#7d5a36','#4c3622','#b39a64')]; glow=hexc('#ff7a1e')
    # мантия: спереди распахнута, подол рваный и лежит на земле
    ps+=skirt(src,1.16,0.035,0.172,0.47,0.34,0.62,20,8,red,red_d,folds=7,amp=0.13,rag=0.05,zoff=0.070)
    top=lambda y,rx,rz,g:[[rx*math.sin(t),y,0.055+rz*math.cos(t)] for t in np.linspace(g,2*math.pi-g,15)]
    def cw(V):
        k=ss(1.16,1.30,V[:,1]); return W4(src,len(V)).add('Hips',1-k).add('Chest',k).out()
    ps.append(ring_part(src,[top(1.50,.150,.110,.55),top(1.42,.202,.140,.50),top(1.30,.186,.146,.42),top(1.15,.176,.156,.36)],cw,red,False))
    for s in 'LR': ps+=sleeve(src,s,red_d,None,0.075,0.165,0.30,0.60,droop=0.10)
    ps+=mantle(src,red_d,None,y_top=1.535,drop=0.17,r_top=0.10,r_bot=0.275,front_open=0.5)+collar(src,red,y=1.475,r=0.125,h=0.075,lean=0.06)
    ps+=belt(src,1.115,0.045,0.188,0.166,0.070,rope,n=12)
    # заплаты и остатки золотой каймы
    for x,y,z,a in((0.150,1.34,0.150,0.75),(-0.175,1.24,0.020,-1.5)):
        u=np.array([math.cos(a),0,-math.sin(a)])*0.045; c=np.array([x,y,z])+np.array([math.sin(a),0,math.cos(a)])*0.018
        ps.append(ring_part(src,[[c-u+[0,.05,0],c+u+[0,.042,0]],[c-u*0.9-[0,.045,0],c+u*1.05-[0,.05,0]]],one(src,'Chest'),patch,False))
    for q in(-1,1): ps.append(tube(src,[[q*0.082,1.49,0.150],[q*0.090,1.36,0.196],[q*0.072,1.20,0.216]],[.013,.013,.010],'Chest',gold,5))
    # книга вверх ногами: корешок вниз, страницы видны сверху
    b=np.array([0.235,0.985,0.090])
    def box(c,h,col): 
        x,y,z=h; R=lambda yy:[[c[0]+a*x,c[1]+yy,c[2]+d*z] for a,d in((-1,-1),(-1,1),(1,1),(1,-1))]
        return ring_part(src,[[[c[0],c[1]+y,c[2]]]*4,R(y),R(-y),[[c[0],c[1]-y,c[2]]]*4],one(src,'Hips'),col)
    ps+=[box(b,(0.040,0.095,0.075),hexc('#4a2f5e')),box(b+[0.0,0.008,0.004],(0.030,0.098,0.070),hexc('#d8c9a0')),box(b+[0.042,-0.028,0],(0.004,0.030,0.030),gold)]
    ps.append(tube(src,[b+[-.02,.10,0],b+[-.045,.145,-.01]],[.010,.010],'Hips',rope,4))
    # палка: кривая, наверху рогулька, к ней верёвкой примотан камень
    k=src.pos('Middle2.R'); f=np.array([k[0]+0.024,k[1]-0.033,(src.pos('Index2.R')[2]+src.pos('Pinky2.R')[2])/2]); at=lambda z,x=0.0,y=0.0:f+[x,y,z]; B='Wrist.R'
    ps.append(tube(src,[at(-0.98,.05),at(-0.70,-.02,.02),at(-0.38,.025),at(-0.10),at(0.12),at(0.34,.03,.015),at(0.52,-.015)],[.016,.023,.026,.026,.027,.030,.034],B,wood,6))
    ps+=[tube(src,[at(0.50,-.015),at(0.62,.075),at(0.76,.085),at(0.84,.045)],[.030,.022,.016,.004],B,wood_d,5),tube(src,[at(0.50,-.015),at(0.60,-.090),at(0.70,-.100)],[.028,.020,.004],B,wood_d,5)]
    ps.append(blob(src,at(0.665,-.005),0.074,B,glow,1.0,6,(0.95,0.85,1.15)))
    for z in(0.60,0.665): ps.append(ring_part(src,[[at(z+dz,-.005+(0.080)*math.cos(2*math.pi*i/8),0.074*math.sin(2*math.pi*i/8)) for i in range(8)] for dz in(-.010,.010)],one(src,B),rope))
    ps+=[tube(src,[at(0.47,-.012),at(0.54,-.012)],[.042,.042],B,rope,7),tube(src,[at(0.50,-.012,-.035),at(0.42,-.020,-.075),at(0.33,.0,-.070)],[.009,.008,.005],B,rope,4)]
    write_glb(out,src,[merge('goblin_shaman',ps,True)],ANIMS|{'Punch_Right','Punch_Left'})

def hobgoblin(src,out):
    """хобгоблин: просто большой, здоровый и тёмный гоблин. Та же тряпка, на шее меховое ожерелье, в кулаке большая гладкая дубина"""
    ps=gob_body(src,dict(green='#435530',dark='#2b3a22',pale='#56693c',rag='#5a4030',rag_d='#2e2018',rope='#8d7a54'),1.0,1.05,1.0,0.94,False)
    fur=hexc('#6d5a48'); r=np.random.default_rng(9)
    for k in range(14):
        t=2*math.pi*k/14; c=np.array([0.150*math.sin(t),1.520,0.030+0.120*math.cos(t)]); o=np.array([math.sin(t),0,math.cos(t)]); ps.append(tube(src,[c-o*0.05+[0,.02,0],c+o*0.02+[0,.012,0],c+o*0.075+[0,-0.05-0.03*r.random(),0]],[.026,.038,.003],'Chest',fur*(0.85+0.3*r.random()),5))
    write_glb(out,src,[merge('hobgoblin',ps+club(src,hexc('#6f4c2e'),hexc('#3f2b1a'),hexc('#5a4030'),1.22,1.50),True)],ANIMS)

def cleaver(src):
    """длинный тесак: толстый обух, широкое тёмное лезвие с рваной заточкой, скошенный конец. Режущая сторона туда, куда смотрят костяшки"""
    k=src.pos('Middle2.R'); f=np.array([k[0]+0.024,k[1]-0.033,(src.pos('Index2.R')[2]+src.pos('Pinky2.R')[2])/2]); B='Wrist.R'; r=np.random.default_rng(4)
    at=lambda z,x=0.0,y=0.0:f+[x,y,z]; iron,dark,edge,wrap,bone=[hexc(c) for c in('#4d4a4c','#2c2a2e','#c9c6bd','#5b3a26','#d6caa4')]
    ps=[tube(src,[at(-.20),at(-.18),at(.10),at(.16)],[.020,.034,.031,.036],B,wrap,7),tube(src,[at(-.235),at(-.20),at(-.175)],[.012,.048,.030],B,dark,6)]
    ps.append(tube(src,[at(.115,.060),at(.125,-.01),at(.120,-.105)],[.030,.036,.020],B,dark,5))
    # станции вдоль клинка: z, обух, заточка без зубьев
    Z=[.15,.22,.34,.47,.55,.68,.80,.90,1.02,1.12,1.22,1.30]; back=[.030,.046,.050,.042,.052,.056,.040,.050,.054,.046,.020,-.060]; cut=[-.040,-.075,-.100,-.118,-.112,-.135,-.150,-.158,-.170,-.168,-.172,-.150]
    b=lambda z:np.interp(z,Z,back); c=lambda z:np.interp(z,Z,cut)
    zs=sorted(set(Z+[.28,.41,.61,.74,.85,.96,1.07,1.17])); T=lambda z:.017*(1-.45*z/1.3)
    ring=lambda z:[at(z,b(z),T(z)),at(z,c(z)+.045,T(z)*.9),at(z,c(z)+.012,.003),at(z,c(z)+.045,-T(z)*.9),at(z,b(z),-T(z))]
    ps.append(ring_part(src,[ring(z) for z in zs]+[[at(1.31,-.10)]*5],one(src,B),iron,True,0.0,False,0.10))
    # зубья: неровные, разной длины, смотрят чуть назад, часть выбита
    z=.245
    while z<1.25:
        w=.052+.040*r.random(); h=.030+.040*r.random()
        if r.random()>.14:
            A=[at(z,c(z)+.022,.006),at(z+w,c(z+w)+.022,.006),at(z+w,c(z+w)+.022,-.006),at(z,c(z)+.022,-.006)]; tip=at(z+w*.22,c(z)-h)
            ps.append(ring_part(src,[A,[tip]*4],one(src,B),edge,True,0.0,False,0.08))
        z+=w*.94
    for z0,x0 in((.50,.046),(.86,.046)): ps.append(tube(src,[at(z0-.03,x0-.012),at(z0,x0+.045),at(z0+.05,x0+.012)],[.016,.012,.003],B,dark,4))
    ps.append(tube(src,[at(-.215,.0,-.02),at(-.27,.02,-.07),at(-.33,.0,-.09)],[.010,.010,.006],B,wrap,4)); ps.append(blob(src,at(-.345,.0,-.095),.028,B,bone,0.0,6))
    return ps

def orc(src,out):
    """орк: серо-бурая кожа, тяжёлая челюсть с бивнями, чёрный хвост волос, шипастое плечо, ремни и мех, красная боевая раскраска, длинный зазубренный тесак"""
    bk.STEEL,bk.STEEL_D,bk.IRON=hexc('#56535a'),hexc('#34323a'),hexc('#29272c')
    skin=dict(green='#6f6a4a',dark='#4b4733',pale='#857e59',rag='#4a2d24',rag_d='#241512',rope='#3a2a20'); bone,red,hair,hide,fur=[hexc(c) for c in('#e8dfbe','#a3201c','#17141a','#4b3323','#5b4636')]; green,dark=hexc(skin['green']),hexc(skin['dark'])
    ps=gob_body(src,skin,1.75,0.34,0.46,0.98,False); r=np.random.default_rng(3); H=one(src,'Head')
    # челюсть вперёд и бивни
    ps.append(blob(src,[0,1.612,0.125],0.105,'Head',green,0.0,8,(1.18,0.62,0.98))); ps.append(tube(src,[[-.082,1.640,.196],[0,1.632,.232],[.082,1.640,.196]],[.006,.014,.006],'Head',hexc('#2b1a16'),4,squash=0.8))
    for q in(-1,1):
        ps.append(tube(src,[[q*.068,1.618,.200],[q*.086,1.672,.232],[q*.090,1.728,.226]],[.024,.019,.002],'Head',bone,5))
        ps.append(tube(src,[[q*.015,1.775,.206],[q*.080,1.786,.200],[q*.150,1.800,.118]],[.030,.036,.014],'Head',dark,5))
        ps.append(ring_part(src,[[[q*x,y,z] for y,z in((1.735,.226),(1.700,.236))] for x,z in((.070,.0),)]+[[[q*.135,1.715,.170],[q*.135,1.690,.172]]],H,red,False,0.0,q<0))
    # хвост волос: собран на макушке, падает на спину
    ps.append(tube(src,[[0,1.875,.030],[0,1.945,.000]],[.056,.040],'Head',hair,7)); ps.append(tube(src,[[0,1.925,.008],[0,1.950,-.002]],[.046,.046],'Head',hide,7))
    for k in range(7):
        a=(k-3)/3.0; ps.append(tube(src,[[a*.020,1.945,0],[a*.045,2.015,-.055],[a*.075,1.930,-.160],[a*.085,1.760-.05*r.random(),-.200],[a*.080,1.600-.07*r.random(),-.185]],[.026,.034,.032,.024,.003],'Head',hair,5))
    # меховой ворот
    for k in range(18):
        t=2*math.pi*k/18; c=np.array([0.200*math.sin(t),1.520+0.012*r.normal(),0.022+0.150*math.cos(t)]); o=np.array([math.sin(t),0,math.cos(t)]); ps.append(tube(src,[c-o*.05+[0,.03,0],c+o*.03+[0,.02,0],c+o*.10+[0,-.07-.04*r.random(),0]],[.034,.050,.004],'Chest',fur*(0.85+0.3*r.random()),5))
    # ремни крест-накрест и пряжка
    def strap(V):
        w=W4(src,len(V)); k=ss(1.02,1.22,V[:,1]); return w.add('Hips',1-k).add('Chest',k).out()
    for q in(-1,1):
        path=[(-.19,1.06,.150),(-.11,1.18,.236),(.00,1.30,.238),(.11,1.41,.222),(.185,1.50,.090),(.13,1.42,-.110),(.00,1.28,-.124),(-.13,1.14,-.100),(-.205,1.06,.030)]
        ps.append(ring_part(src,[[[q*(x-.026),y+.020,z],[q*(x+.026),y-.020,z]] for x,y,z in path],strap,hide,False,0.0,q<0))
    ps.append(blob(src,[0,1.30,.246],.046,'Chest',bk.STEEL,0.0,8,(1,1,.5)))
    # левое плечо: железо с шипами, на правом мех
    for p in pauldron(src,'L'):
        m=np.array([0.225,1.45,0.058]); p['V']=(p['V']-m)*[1.75,1.60,1.75]+m+[.045,.010,0]; ps.append(p)
    for x,y,z,h in((.235,1.590,.058,.15),(.330,1.560,.110,.14),(.330,1.560,.0,.14),(.400,1.490,.058,.12)): ps.append(tube(src,[[x,y,z],[x+h*.30,y+h*.55,z],[x+h*.62,y+h,z]],[.032,.021,.002],'Shoulder.L',bone,5))
    for s,q in(('L',1),('R',-1)):
        l,w=src.pos('LowerArm.'+s),src.pos('Wrist.'+s); P=lambda t:l+(w-l)*t
        ps.append(tube(src,[P(.30),P(.34),P(.92),P(.96)],[.074,.086,.066,.060],'LowerArm.'+s,bk.STEEL_D,8)); ps.append(tube(src,[P(.56),P(.68)],[.083,.080],'LowerArm.'+s,hide,8))
        for t in(.44,.80): ps.append(tube(src,[P(t)+[0,.060,0],P(t)+[q*.02,.135,0]],[.022,.002],'LowerArm.'+s,bone,5))
        k=src.pos('LowerLeg.'+s); ps.append(tube(src,[[k[0],.36,.030],[k[0],.33,.032],[k[0],.13,.040]],[.086,.094,.076],'LowerLeg.'+s,fur,8))
        for y in(.30,.20): ps.append(tube(src,[[k[0],y+.014,.034],[k[0],y-.014,.036]],[.098,.096],'LowerLeg.'+s,hide,8))
    # пояс с черепом и меховая юбка поверх тряпки
    ps+=belt(src,1.060,.085,.205,.172,.056,hide,n=14)+skirt(src,1.040,.70,.196,.300,.55,.62,18,5,fur,fur*.55,folds=9,amp=.12,rag=.06)
    sk=np.array([0,1.050,.236]); ps+=[blob(src,sk,.060,'Hips',bone,0.0,8,(1,1,.8)),blob(src,sk-[0,.050,-.008],.036,'Hips',bone,0.0,6,(1,.8,.8))]+[blob(src,sk+[q*.023,-.004,.040],.017,'Hips',hexc('#1a1512'),0.0,6) for q in(-1,1)]
    # полосы краски на груди
    for q,x in((-1,.085),(-1,.125),(-1,.165)): ps.append(tube(src,[[q*x,1.475,.155-.25*(x-.085)],[q*(x+.008),1.41,.205-.3*(x-.085)],[q*(x+.002),1.34,.212-.35*(x-.085)]],[.005,.011,.004],'Chest',red,4))
    write_glb(out,src,[merge('orc',ps+cleaver(src),True)],ANIMS)

if __name__=='__main__':
    king=lambda:Src(sys.argv[2]); hood=lambda:Src(sys.argv[1]); out=sys.argv[3]
    made=dict(knight_shield=lambda f:shieldman(king(),hood(),f),knight_heavy=lambda f:heavy(king(),hood(),f),archer=lambda f:archer(hood(),f),
        knight_spear=lambda f:spearman(king(),f),knight_spear_strong=lambda f:spearman(king(),f,True),knight_hammer=lambda f:hammerer(king(),f),
        marksman=lambda f:marksman(hood(),f),thief=lambda f:thief(hood(),f),thief_strong=lambda f:thief(hood(),f,True),goblin=lambda f:goblin(hood(),f),hobgoblin=lambda f:hobgoblin(hood(),f),orc=lambda f:orc(hood(),f),goblin_big=lambda f:goblin_big(hood(),f),goblin_shaman=lambda f:goblin_shaman(hood(),f))
    for n in sys.argv[4:] or made: made[n](out+'/%s.glb'%n)
