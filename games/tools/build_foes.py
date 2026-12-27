"""Собирает остальных врагов без магии: рыцаря со щитом, сильного рыцаря и лучника. Тела Quaternius (CC0), щит, рога, лук и колчан строятся здесь.
python3 tools/build_foes.py tools/source/hooded.glb tools/source/monarch.glb assets/models"""
import sys,math
import numpy as np
from rig import Src,write_glb
import build_knight as bk
from build_knight import one,sword,helmet,pauldron
from build_mage import hexc,part,flat,merge,skirt,belt,collar,blob,ring_part,grid,mantle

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

def archer(src,out):
    """лучник: без лат, капюшон, кожа, колчан за спиной, лук в левой руке"""
    moss,moss_d=hexc('#5f6b3c'),hexc('#353c24'); leather,leather_d=hexc('#6b4c33'),hexc('#41301f'); coal=hexc('#33322f'); wood=hexc('#a5713c'); skin=hexc('#a77d62'); red=hexc('#8c2a2c'); feather=hexc('#e6ded0')
    ps=[part(src,('Medieval_Body','Black'),coal),part(src,('Medieval_Body','LightBrown'),moss),part(src,('Medieval_Body','DarkBrown'),leather),part(src,('Medieval_Body','Skin'),skin,grad=(0,1,1,1)),part(src,('Medieval_Body','Gold'),leather_d),part(src,('Medieval_Body','Metal'),leather_d)]
    ps+=[part(src,('Medieval_Feet','LightBrown'),leather_d),part(src,('Medieval_Feet','DarkBrown'),leather),part(src,('Medieval_Legs','Black'),coal)]
    ps+=[part(src,('Medieval_Head','DarkBrown'),moss,jitter=0.07,grad=(0,1,1,1)),part(src,('Medieval_Head','Skin'),hexc('#1c1712'),grad=(0,1,1,1)),part(src,('Medieval_Head','Black'),coal)]
    for s in(-1,1): ps.append(blob(src,[s*0.036,1.700,0.155],0.0145,'Head',bk.EYES,1.0,squash=(1.25,0.7,0.8)))
    ps+=skirt(src,1.10,0.66,0.160,0.265,0.22,0.36,18,5,moss,moss_d,folds=6,amp=0.08,rag=0.03)
    ps+=belt(src,1.09,0.065,0.163,0.138,0.062,red)+mantle(src,moss_d,None,y_top=1.55,drop=0.16,r_bot=0.235)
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
        q=abs(t); path.append(g+[0.03-0.20*q**1.7+(0.07*max(0,q-0.82)/0.18),0,0.72*t]); rad.append(0.021-0.010*q)
    ps.append(tube(src,path,rad,'Wrist.L',wood,6)); ps.append(tube(src,[g+[0.03,0,-0.075],g+[0.03,0,0.075]],[.027,.027],'Wrist.L',leather_d,6))
    print('лук: концы',np.round(path[0]-src.pos('Wrist.L'),3),np.round(path[-1]-src.pos('Wrist.L'),3))
    write_glb(out,src,[merge('archer',ps,True)],ANIMS)

if __name__=='__main__':
    king=lambda:Src(sys.argv[2]); hood=lambda:Src(sys.argv[1]); out=sys.argv[3]
    shieldman(king(),hood(),out+'/knight_shield.glb'); heavy(king(),hood(),out+'/knight_heavy.glb'); archer(hood(),out+'/archer.glb')
