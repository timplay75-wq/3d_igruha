"""Собирает двух магов: берёт тела Quaternius (CC0), перекрашивает, шьёт мантии и пишет чистые GLB."""
import sys,math
import numpy as np
from rig import Src,write_glb
rng=np.random.default_rng(7)
def hexc(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16)/255 for i in (0,2,4)])
def ss(a,b,x): t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)

def part(src,key,color,emis=0.0,jitter=0.05,grad=(0.0,1.6,0.72,1.0)):
    p=src.parts[key]; V=p['V'];F=p['F']
    # плоская закраска: каждая грань получает свои вершины и свой оттенок
    idx=F.reshape(-1); V2=V[idx]; J=p['J'][idx]; W=p['W'][idx]
    return flat(V2,J,W,color,emis,jitter,grad)
def flat(V2,J,W,color,emis=0.0,jitter=0.05,grad=(0.0,1.6,0.72,1.0),smooth=None):
    n=len(V2)//3; T=V2.reshape(n,3,3); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); L=np.linalg.norm(N,axis=1,keepdims=True); ok=L[:,0]>1e-10
    T=T[ok];N=(N/np.maximum(L,1e-12))[ok];J=J.reshape(n,3,4)[ok];W=W.reshape(n,3,4)[ok]
    n=len(T); V=T.reshape(-1,3); col=np.zeros((n*3,4))
    base=np.broadcast_to(np.asarray(color,float),(n*3,3)) if np.ndim(color)==1 else np.asarray(color).reshape(-1,3,3)[ok].reshape(-1,3)
    f=(1+jitter*rng.normal(size=n)).repeat(3)
    y0,y1,g0,g1=grad; g=g0+(g1-g0)*ss(y0,y1,V[:,1])
    col[:,:3]=np.clip(base*(f*g)[:,None],0,1)
    e=np.asarray(emis,float); col[:,3]=1-(e if e.ndim==0 else e.reshape(-1,3)[ok].reshape(-1))
    if np.ndim(emis)==0 and emis>0: col[:,:3]=base
    return dict(V=V,N=N.repeat(3,0),F=np.arange(n*3).reshape(-1,3),J=J.reshape(-1,4),W=W.reshape(-1,4),C=col)
def merge(name,ps,double=False):
    out=dict(name=name,double=double); off=0; Fs=[]
    for p in ps: Fs.append(p['F']+off); off+=len(p['V'])
    for k in 'VNJWC': out[k]=np.concatenate([p[k] for p in ps])
    out['F']=np.concatenate(Fs); return out

class W4:
    """копит веса по именам костей и оставляет 4 самых больших"""
    def __init__(s,src,n): s.src=src; s.M=np.zeros((n,len(src.joints)))
    def add(s,b,w): s.M[:,s.src.joints.index(b)]+=w; return s
    def out(s):
        J=np.argsort(-s.M,axis=1)[:,:4]; W=np.take_along_axis(s.M,J,1); W/=W.sum(1,keepdims=True); return J,W

def grid(P,closed_u,flip=False):
    """P[v,u,3] -> треугольники (индексы в плоский массив), диагонали вперемешку, как у ручного low-poly"""
    nv,nu=P.shape[:2]; F=[]
    for v in range(nv-1):
        for u in range(nu if closed_u else nu-1):
            a=v*nu+u;b=v*nu+(u+1)%nu;c=(v+1)*nu+u;d=(v+1)*nu+(u+1)%nu
            q=[(a,c,b),(b,c,d)] if (u+v)%2 else [(a,c,d),(a,d,b)]
            F+= [t[::-1] for t in q] if flip else q
    return np.array(F)

def skirt(src,y0,y1,r0,r1,gap0,gap1,nu,nv,color,color2=None,folds=9,amp=0.10,rag=0.0,trim=None,trim_h=0.05,power=1.25,zoff=0.05,edge_trim=False,ex=0.82,front=None):
    """юбка мантии: gap — половина угла разреза спереди (в радианах), 0 = закрытая"""
    closed=gap0==0 and gap1==0 and front is None
    ph=rng.uniform(0,6.28); P=np.zeros((nv,nu,3)); tt=np.zeros((nv,nu)); uu=np.zeros((nv,nu))
    for v in range(nv):
        t=v/(nv-1); g=gap0+(gap1-gap0)*t**1.1
        for u in range(nu):
            s=u/nu if closed else u/(nu-1); th=g+(2*math.pi-2*g)*s   # 0 = перед (+Z)
            if front: th=(front[0]+(front[1]-front[0])*t)*(2*s-1)
            r=r0+(r1-r0)*t**power
            r*=1+amp*t*math.sin(folds*th+ph)+0.03*t*rng.normal()
            y=y0+(y1-y0)*t
            if v==nv-1: y+=rag*rng.uniform(-1,1)
            P[v,u]=[r*math.sin(th), y, zoff*(1-0.3*t)+r*ex*math.cos(th)]; tt[v,u]=t; uu[v,u]=s
    V=P.reshape(-1,3); t=tt.reshape(-1); F=grid(P,closed)
    yk=src.pos('LowerLeg.L')[1]
    leg=ss(-0.05,0.42,t)*0.97; side=ss(-1,1,V[:,0]/(0.10+0.06*t)); low=ss(yk+0.12,yk-0.28,V[:,1])*0.62
    w=W4(src,len(V)); w.add('Hips',1-leg)
    for s_,sd in (('L',side),('R',1-side)):
        w.add('UpperLeg.'+s_,leg*sd*(1-low)); w.add('LowerLeg.'+s_,leg*sd*low)
    J,W=w.out(); idx=F.reshape(-1)
    c=np.broadcast_to(color,(len(V),3)).copy()
    if color2 is not None: c=c*(1-t[:,None])+color2*t[:,None]
    out=[flat(V[idx],J[idx],W[idx],c[idx],0.0,0.05,(0,1.2,0.8,1.0))]
    if trim is not None:
        # светящаяся кайма: узкая полоса чуть снаружи по подолу (и по краю разреза)
        def strip(A,B):
            Q=np.stack([A,B]); f=grid(Q,closed and len(A)==nu); return Q.reshape(-1,3),f
        n=np.stack([V[:,0],np.zeros(len(V)),V[:,2]-zoff],1); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-6)
        O=(V+n*0.008).reshape(nv,nu,3); Jg=J.reshape(nv,nu,4); Wg=W.reshape(nv,nu,4)
        k=trim_h/((y0-y1)/(nv-1)); up=O[-1]*(1-k)+O[-2]*k
        q,f=strip(up,O[-1]); jj=np.concatenate([Jg[-1],Jg[-1]]); ww=np.concatenate([Wg[-1],Wg[-1]]); i=f.reshape(-1)
        out.append(flat(q[i],jj[i],ww[i],trim,1.0,0))
        if edge_trim and not closed:
            for a,b in ((0,1),(nu-1,nu-2)):
                k2=0.035/np.linalg.norm(O[:,a]-O[:,b],axis=1,keepdims=True); inn=O[:,a]*(1-k2)+O[:,b]*k2
                Q=np.stack([O[:,a],inn]); f=grid(Q,False); jj=np.concatenate([Jg[:,a],Jg[:,a]]); ww=np.concatenate([Wg[:,a],Wg[:,a]]); i=f.reshape(-1)
                out.append(flat(Q.reshape(-1,3)[i],jj[i],ww[i],trim,1.0,0))
    return out

def ring_part(src,rings,bone_w,color,closed=True,emis=0.0,flip=False,jitter=0.05):
    P=np.array(rings); V=P.reshape(-1,3); F=grid(P,closed,flip); J,W=bone_w(V); i=F.reshape(-1)
    return flat(V[i],J[i],W[i],color,emis,jitter)

def sleeve(src,side,color,trim,r0=0.062,r1=0.135,x0=0.36,x1=0.575,n=10,droop=0.05,twob=True):
    """широкий рукав: раструб вдоль предплечья, снизу свисает"""
    s=1 if side=='L' else -1; c0=src.pos('LowerArm.'+side); c1=src.pos('Wrist.'+side); rings=[]
    xs=[0.0,0.35,0.7,1.0]
    def ring(t,extra=0.0):
        x=x0+(x1-x0)*t; f=(x-abs(c0[0]))/(abs(c1[0])-abs(c0[0])); cy=c0[1]+(c1[1]-c0[1])*f; cz=c0[2]+(c1[2]-c0[2])*f
        r=r0+(r1-r0)*t**1.6+extra; out=[]
        for k in range(n):
            a=2*math.pi*k/n; yy=math.cos(a); zz=math.sin(a)
            d=droop*t**1.5*max(0,-yy)
            out.append([s*(x+0.03*t*max(0,-yy)),cy+r*yy*0.9-d,cz+r*zz*0.85])
        return out
    def bw(V):
        w=W4(src,len(V)); f=ss(abs(c0[0])-0.02,abs(c0[0])+0.06,np.abs(V[:,0])); w.add('UpperArm.'+side,1-f); w.add('LowerArm.'+side,f); return w.out()
    ps=[ring_part(src,[ring(t) for t in xs],bw,color,True,0.0,s<0)]
    if trim is not None: ps.append(ring_part(src,[ring(0.90,0.006),ring(1.0,0.008)],bw,trim,True,1.0,s<0,0))
    return ps

def mantle(src,color,trim,y_top=1.56,drop=0.17,r_top=0.075,r_bot=0.265,n=16,front_open=0.35,zc=0.045):
    """короткая накидка на плечи"""
    rings=[]; nv=4
    for v in range(nv):
        t=v/(nv-1); row=[]
        for u in range(n):
            th=front_open*(0.35+0.65*t)+(2*math.pi-2*front_open*(0.35+0.65*t))*u/(n-1)
            rx=r_top+(r_bot-r_top)*t**0.75; rz=r_top+(0.185-r_top)*t**0.8
            y=y_top-drop*t**1.5-0.02*math.sin(5*th)*t
            row.append([rx*math.sin(th),y,zc+rz*math.cos(th)])
        rings.append(row)
    def bw(V):
        w=W4(src,len(V)); ax=np.abs(V[:,0]); o=ss(0.10,0.27,ax)*0.55; L=V[:,0]>0
        w.add('Chest',1-o); w.add('UpperArm.L',np.where(L,o*0.6,0)); w.add('UpperArm.R',np.where(~L,o*0.6,0)); w.add('Shoulder.L',np.where(L,o*0.4,0)); w.add('Shoulder.R',np.where(~L,o*0.4,0)); return w.out()
    ps=[ring_part(src,rings,bw,color,False)]
    if trim is not None:
        a=np.array(rings[-1]); b=np.array(rings[-2]); c=a*[1,1,1]; n_=np.stack([a[:,0],np.zeros(len(a)),a[:,2]-zc],1); n_/=np.linalg.norm(n_,axis=1,keepdims=True)
        k=0.16; ps.append(ring_part(src,[(a*(1-k)+b*k)+n_*0.008+[0,0.006,0],a+n_*0.008],bw,trim,False,1.0,False,0))
    return ps
def collar(src,color,y=1.50,r=0.105,h=0.085,n=12,zc=0.03,bone='Chest',lean=0.05):
    """сброшенный капюшон / высокий ворот сзади"""
    rings=[]
    for v,(dr,dy) in enumerate([(0,0),(0.03,0.05),(0.045,h),(0.02,h+0.012),(-0.005,0.03)]):
        row=[]
        for u in range(n):
            th=2*math.pi*u/n; back=(1-math.cos(th))/2; rr=r+dr*(0.4+1.1*back)
            row.append([rr*math.sin(th),y+dy*(0.25+0.9*back)-0.03*(1-back),zc+rr*0.95*math.cos(th)-lean*back*(dy/h)])
        rings.append(row)
    return [ring_part(src,rings,lambda V:W4(src,len(V)).add(bone,np.ones(len(V))).out(),color)]
def blob(src,c,r,bone,color,emis,n=6,squash=(1,1,1)):
    rings=[]
    for v in range(4):
        a=math.pi*(v+0.02)/(3.04); rings.append([[c[0]+r*squash[0]*math.sin(a)*math.sin(2*math.pi*u/n),c[1]+r*squash[1]*math.cos(a),c[2]+r*squash[2]*math.sin(a)*math.cos(2*math.pi*u/n)] for u in range(n)])
    return ring_part(src,rings,lambda V:W4(src,len(V)).add(bone,np.ones(len(V))).out(),color,True,emis,False,0)
def belt(src,y,h,rx,rz,zc,color,emis=0,n=16,bone='Hips',ex=0.0):
    R=lambda yy,e:[[ (rx+e)*math.sin(2*math.pi*u/n),yy,zc+(rz+e)*math.cos(2*math.pi*u/n)] for u in range(n)]
    return [ring_part(src,[R(y+h/2,-0.004),R(y+h/2,0.01),R(y-h/2,0.012),R(y-h/2,-0.004)],lambda V:W4(src,len(V)).add(bone,np.ones(len(V))).out(),color,True,emis)]

KEEP=None
def hero(src,out):
    navy=hexc('#3d5273'); navy_d=hexc('#26334b'); steel=hexc('#6d7580'); steel_d=hexc('#474e59'); leather=hexc('#5a4636'); skin=hexc('#c0937a'); hair=hexc('#b4b9c2'); cream=hexc('#b9b2a0'); glow=hexc('#2fb4ff')
    P=src.parts; ps=[]
    ps+=[part(src,('King_Body','Blue'),navy),part(src,('King_Body','Metal'),steel),part(src,('King_Body','Metal_Dark'),steel_d),part(src,('King_Body','Beige'),cream),part(src,('King_Body','Skin'),skin,grad=(0,1,1,1))]
    ps+=[part(src,('King_Legs','DarkBrown'),hexc('#3a3f4d')),part(src,('King_Legs','Metal'),leather),part(src,('King_Legs','Metal_Dark'),steel_d),part(src,('King_Feet','Metal'),leather*0.8)]
    ps+=[part(src,('King_Head','Skin'),skin,grad=(0,1,1,1)),part(src,('King_Head','Hair_White'),hair,jitter=0.07,grad=(0,1,1,1)),part(src,('King_Head','Eye'),hexc('#1c2530'),grad=(0,1,1,1))]
    ps+=skirt(src,1.02,0.20,0.200,0.44,0.42,0.80,22,7,navy,navy_d,folds=8,amp=0.09,trim=glow,trim_h=0.035,edge_trim=True)
    ps+=belt(src,1.025,0.06,0.178,0.150,0.052,leather)
    ps+=[blob(src,[0,1.025,0.215],0.036,'Hips',glow,1.0)]
    ps+=collar(src,navy_d,y=1.485,r=0.115)
    ps+=[blob(src,[0,1.33,0.205],0.030,'Chest',glow,1.0,squash=(1,1.3,0.6))]
    write_glb(out,src,[merge('mage',ps,True)],KEEP)
def enemy(src,out):
    crimson=hexc('#6b2a2a'); crimson_d=hexc('#3f1a1c'); coal=hexc('#352c2e'); coal_d=hexc('#262022'); iron=hexc('#5f5550'); skin=hexc('#5b4742'); glow=hexc('#ff5a10')
    ps=[]
    ps+=[part(src,('Medieval_Body','Black'),coal),part(src,('Medieval_Body','LightBrown'),crimson),part(src,('Medieval_Body','DarkBrown'),crimson_d),part(src,('Medieval_Body','Skin'),skin,grad=(0,1,1,1)),part(src,('Medieval_Body','Gold'),glow,1.0),part(src,('Medieval_Body','Metal'),iron)]
    ps+=[part(src,('Medieval_Feet','LightBrown'),coal),part(src,('Medieval_Feet','DarkBrown'),coal_d)]
    ps+=[part(src,('Medieval_Head','DarkBrown'),crimson,jitter=0.07,grad=(0,1,1,1)),part(src,('Medieval_Head','Skin'),hexc('#1a1214'),grad=(0,1,1,1)),part(src,('Medieval_Head','Black'),coal_d)]
    for s in(-1,1): ps.append(blob(src,[s*0.036,1.700,0.155],0.0165,'Head',hexc('#ffb347'),1.0,squash=(1.25,0.7,0.8)))
    ps+=skirt(src,1.09,0.06,0.158,0.44,0,0,9,8,coal,coal_d,folds=7,amp=0.05,rag=0.03,front=(0.55,0.95))
    ps+=skirt(src,1.11,0.13,0.165,0.47,0.30,0.62,22,8,crimson,crimson_d,folds=9,amp=0.11,rag=0.05,trim=glow,trim_h=0.03,edge_trim=True)
    ps+=belt(src,1.10,0.07,0.160,0.135,0.062,coal_d)
    ps+=[blob(src,[0,1.10,0.215],0.034,'Hips',glow,1.0)]
    for s in 'LR': ps+=sleeve(src,s,crimson_d,glow)
    ps+=mantle(src,crimson,None,y_top=1.55,drop=0.15,r_bot=0.24)
    write_glb(out,src,[merge('mage',ps,True)],KEEP)
if __name__=='__main__':
    hero(Src(sys.argv[2]),sys.argv[3]+'/mage_hero.glb'); enemy(Src(sys.argv[1]),sys.argv[3]+'/mage_enemy.glb')
