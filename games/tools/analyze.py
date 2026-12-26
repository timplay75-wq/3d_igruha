import sys,json
import numpy as np
from glbinfo import G
np.set_printoptions(suppress=True,precision=4,linewidth=160)
def quat(q):
    x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def local(n):
    if 'matrix' in n: return np.array(n['matrix']).reshape(4,4).T
    M=np.eye(4); M[:3,:3]=quat(n.get('rotation',[0,0,0,1]))@np.diag(n.get('scale',[1,1,1])); M[:3,3]=n.get('translation',[0,0,0]); return M
def globals_(j):
    par={}
    for i,n in enumerate(j['nodes']):
        for c in n.get('children',[]): par[c]=i
    out={}
    def g(i):
        if i in out: return out[i]
        out[i]=(g(par[i]) if i in par else np.eye(4))@local(j['nodes'][i]); return out[i]
    for i in range(len(j['nodes'])): g(i)
    return out,par
if __name__=='__main__':
    for p in sys.argv[1:]:
        g=G(p); j=g.j; GL,par=globals_(j)
        for i,n in enumerate(j['nodes']):
            if n.get('name') in('CharacterArmature','Root','Body','Hips','RootNode') : print(i,n.get('name'),{k:v for k,v in n.items() if k in('translation','rotation','scale','matrix')})
        for ni,n in enumerate(j['nodes']):
            if 'skin' in n and 'mesh' in n:
                sk=j['skins'][n['skin']]; ibm=g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
                Cs=np.array([GL[ji]@ibm[k] for k,ji in enumerate(sk['joints'])])
                print(n['name'],'spread',np.abs(Cs-Cs[0]).max(), 'C0\n',Cs[0])
        for a in j['animations']:
            ch={}
            for c in a['channels']: ch.setdefault(c['target']['path'],0); ch[c['target']['path']]+=1
            t=max(g.acc(s['input']).max() for s in a['samplers']); print(a['name'].split('|')[-1],round(float(t),3),ch,set(s.get('interpolation','LINEAR') for s in a['samplers']))
            break
