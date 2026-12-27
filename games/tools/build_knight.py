"""Собирает рыцаря: латы Quaternius (CC0), шлем и гребень строятся здесь, меч из того же набора.
python3 tools/build_knight.py tools/source/hooded.glb tools/source/monarch.glb assets/models"""
import sys,math
import numpy as np
from rig import Src,write_glb
from analyze import globals_
from build_mage import hexc,part,flat,merge,skirt,belt,collar,blob,ring_part,W4,grid

STEEL=hexc('#7f8894'); STEEL_D=hexc('#4c545f'); IRON=hexc('#363c46'); RED=hexc('#8c2a2c'); RED_D=hexc('#4f181c'); LEATHER=hexc('#4a382c'); BLADE=hexc('#dfe6ee'); EYES=hexc('#ff6a2a')

def one(src,bone):
    return lambda V:W4(src,len(V)).add(bone,np.ones(len(V))).out()

def helmet(src,crest=True):
    """Глухой шлем с клювом: щель темнеет, в ней два огонька, поэтому сверху видно, куда он смотрит."""
    n=16; rows=[(1.470,.108,.112,.048),(1.505,.126,.134,.052),(1.61,.131,.143,.055),(1.70,.134,.147,.056),(1.775,.130,.141,.052),(1.845,.106,.116,.046),(1.892,.060,.068,.040),(1.910,.006,.008,.038)]
    def ring(y,rx,rz,zc,out=0.0):
        row=[]
        for u in range(n):
            th=2*math.pi*u/n; a=min(th,2*math.pi-th)
            beak=max(0,1-a/0.95)*max(0,1-abs(y-1.63)/0.17)*0.055
            row.append([(rx+out)*math.sin(th),y,zc+(rz+out)*math.cos(th)+beak])
        return row
    ps=[ring_part(src,[ring(*r) for r in rows[::-1]],one(src,'Head'),STEEL)]
    # щель для глаз
    def slit(y0,y1,out,wide,color,emis):
        P=[]
        for y in (y1,y0):
            k=(y-1.70)/0.075; rx=.134-.004*max(0,k); rz=.147-.006*max(0,k)
            row=[]
            for u in range(9):
                th=wide*(u/4-1); a=abs(th); beak=max(0,1-a/0.95)*max(0,1-abs(y-1.63)/0.17)*0.055
                row.append([(rx+out)*math.sin(th),y,.056+(rz+out)*math.cos(th)+beak])
            P.append(row)
        return ring_part(src,P,one(src,'Head'),color,False,emis,False,0)
    ps.append(slit(1.688,1.722,0.004,0.80,hexc('#0b0d10'),0.0))
    for s in(-1,1): ps.append(blob(src,[s*0.045,1.705,0.056+0.151*math.cos(0.32)+0.036],0.0135,'Head',EYES,1.0,squash=(1.3,0.6,0.6)))
    ps.append(ring_part(src,[ring(1.500,.126,.134,.052,.010),ring(1.468,.112,.117,.048,.012)],one(src,'Head'),STEEL_D))   # обод по низу
    if not crest: return ps
    # гребень от лба к затылку
    top=[(0.165,1.800),(0.120,1.870),(0.040,1.915),(-0.050,1.895),(-0.100,1.810)]
    rings=[]
    for i,(z,y) in enumerate(top):
        t=i/4; h=0.045+0.075*math.sin(math.pi*min(1,0.25+t*0.8)); w=0.022
        dz,dy=(z-0.03),(y-1.72); L=math.hypot(dz,dy); dz/=L; dy/=L
        rings.append([[-w,y-0.02,z],[-w*0.7,y+dy*h*0.6,z+dz*h*0.6],[0,y+dy*h,z+dz*h],[w*0.7,y+dy*h*0.6,z+dz*h*0.6],[w,y-0.02,z]])
    ps.append(ring_part(src,rings,one(src,'Head'),RED,False,0,True,0.08))
    # хвост гребня падает на спину
    tail=[]
    for i,(z,y,w) in enumerate([(-0.10,1.86,.020),(-0.165,1.76,.034),(-0.180,1.62,.036),(-0.170,1.50,.012)]):
        tail.append([[-w,y,z+0.012],[0,y+0.01,z-0.028],[w,y,z+0.012],[0,y-0.005,z+0.022]])
    ps.append(ring_part(src,tail,one(src,'Head'),RED_D,True,0,True,0.08))
    return ps

def pauldron(src,side):
    """наплечник: две пластины внахлёст"""
    s=1 if side=='L' else -1; ps=[]
    for k,(cx,cy,r,h) in enumerate([(0.225,1.452,.112,.10),(0.300,1.432,.092,.075)]):
        rings=[]
        for v in range(4):
            a=math.pi*0.5*(v/3.0); rr=r*math.sin(a) if v else 0.004
            rings.append([[s*cx+rr*1.0*math.sin(2*math.pi*u/9),cy+h*math.cos(a)-0.02*v/3,0.058+rr*1.12*math.cos(2*math.pi*u/9)] for u in range(9)])
        def bw(V,k=k):
            w=W4(src,len(V)); w.add('Shoulder.'+side,np.full(len(V),0.45 if k==0 else 0.1)); w.add('UpperArm.'+side,np.full(len(V),0.55 if k==0 else 0.9)); return w.out()
        ps.append(ring_part(src,rings,bw,STEEL if k==0 else STEEL_D))
    return ps

def sword(src,hooded,grow=1.32,wide=1.15):
    """меч из набора лежит в правом кулаке остриём вперёд; здесь он длиннее и шире, иначе с высоты камеры его не видно"""
    j=hooded.j; GL,_=globals_(j)
    at=lambda nm:[k for k,n in enumerate(j['nodes']) if n.get('name')==nm][0]
    M=hooded.bind['Middle1.R']@np.linalg.inv(GL[at('Middle1.R')])@GL[at('Sword')]
    shift=src.pos('Wrist.R')-hooded.pos('Wrist.R'); ps=[]
    hold=(M@np.array([0,0.68,0,1]))[:3]                                    # середина рукояти
    for p in j['meshes'][j['nodes'][at('Sword')]['mesh']]['primitives']:
        V=hooded.g.acc(p['attributes']['POSITION']).astype(float); F=hooded.g.acc(p['indices']).reshape(-1).astype(int)
        V=(M[:3,:3]@V.T).T+M[:3,3]; V=(V-hold)*[grow*wide,grow*wide,grow]+hold+shift
        nm=j['materials'][p['material']]['name']; i=F
        J=np.zeros((len(i),4),int); J[:,0]=src.joints.index('Wrist.R'); W=np.zeros((len(i),4)); W[:,0]=1
        ps.append(flat(V[i],J,W,{'Metal':BLADE,'Brown2':LEATHER,'Metal_Dark':STEEL_D}[nm],0.0,0.03,(0,1,1,1)))
        if nm=='Metal': print('меч: от',V[:,2].min().round(3),'до',V[:,2].max().round(3),'кулак',(hold+shift).round(3))
    return ps

def knight(src,hooded,out):
    ps=[part(src,('King_Body','Blue'),RED),part(src,('King_Body','Metal'),STEEL),part(src,('King_Body','Metal_Dark'),STEEL_D),part(src,('King_Body','Beige'),IRON),part(src,('King_Body','Skin'),IRON)]
    ps+=[part(src,('King_Legs','DarkBrown'),IRON),part(src,('King_Legs','Metal'),STEEL),part(src,('King_Legs','Metal_Dark'),STEEL_D),part(src,('King_Feet','Metal'),STEEL_D)]
    ps+=skirt(src,1.03,0.50,0.190,0.330,0.30,0.42,20,5,RED,RED_D,folds=7,amp=0.08,rag=0.02)
    ps+=skirt(src,1.03,0.56,0.186,0.300,0,0,6,5,RED_D,RED_D,folds=5,amp=0.05,rag=0.015,front=(0.42,0.44))
    ps+=belt(src,1.035,0.07,0.180,0.152,0.052,LEATHER)
    ps+=[blob(src,[0,1.035,0.218],0.034,'Hips',STEEL,0.0)]
    ps+=collar(src,STEEL_D,y=1.47,r=0.118,h=0.05,lean=0.02)
    for s in 'LR': ps+=pauldron(src,s)
    ps+=helmet(src)
    ps+=sword(src,hooded)
    write_glb(out,src,[merge('knight',ps,True)],{'Idle_Neutral','Idle_Sword','Run','Run_Back','Run_Left','Run_Right','Walk','Sword_Slash','HitRecieve','HitRecieve_2','Death'})

if __name__=='__main__': knight(Src(sys.argv[2]),Src(sys.argv[1]),sys.argv[3]+'/knight.glb')
