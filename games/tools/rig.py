"""Чтение исходного рига Quaternius (после распаковки) и запись чистого GLB в метрах, Y вверх, поза покоя = T-поза."""
import json,struct
import numpy as np
from glbinfo import G
from analyze import globals_, quat, local

def norm_rot(M):
    R=M[:3,:3].copy()
    for c in range(3): R[:,c]/=np.linalg.norm(R[:,c])
    return R
def q_from(R):
    m=R; t=np.trace(m)
    if t>0:
        s=np.sqrt(t+1)*2; q=[(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s,0.25*s]
    else:
        i=int(np.argmax(np.diag(m)))
        if i==0: s=np.sqrt(1+m[0,0]-m[1,1]-m[2,2])*2; q=[0.25*s,(m[0,1]+m[1,0])/s,(m[0,2]+m[2,0])/s,(m[2,1]-m[1,2])/s]
        elif i==1: s=np.sqrt(1+m[1,1]-m[0,0]-m[2,2])*2; q=[(m[0,1]+m[1,0])/s,0.25*s,(m[1,2]+m[2,1])/s,(m[0,2]-m[2,0])/s]
        else: s=np.sqrt(1+m[2,2]-m[0,0]-m[1,1])*2; q=[(m[0,2]+m[2,0])/s,(m[1,2]+m[2,1])/s,0.25*s,(m[1,0]-m[0,1])/s]
    q=np.array(q); return q/np.linalg.norm(q)
def qmul(a,b):
    ax,ay,az,aw=np.moveaxis(np.asarray(a),-1,0); bx,by,bz,bw=np.moveaxis(np.asarray(b),-1,0)
    return np.stack([aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz],-1)

class Src:
    def __init__(s,p):
        s.g=G(p); j=s.j=s.g.j; s.GL,s.par=globals_(j)
        s.parts={}   # (mesh, material) -> dict(V,N,F,J,W)
        s.bind=None
        root=[i for i,n in enumerate(j['nodes']) if n.get('name')=='Root'][0]
        for n in j['nodes']:
            if 'skin' not in n or 'mesh' not in n: continue
            sk=j['skins'][n['skin']]; ibm=s.g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
            C=s.GL[root]@ibm[sk['joints'].index(root)]
            bind={j['nodes'][ji]['name']:C@np.linalg.inv(ibm[k]) for k,ji in enumerate(sk['joints'])}
            if s.bind is None: s.bind=bind; s.joints=[j['nodes'][ji]['name'] for ji in sk['joints']]; s.jidx={j['nodes'][ji]['name']:ji for ji in sk['joints']}
            else: s.err=max(np.abs(bind[k][:3,3]-s.bind[k][:3,3]).max() for k in bind)
            names=[j['nodes'][ji]['name'] for ji in sk['joints']]
            remap=np.array([s.joints.index(x) for x in names])
            for pr in j['meshes'][n['mesh']]['primitives']:
                a=pr['attributes']; V=s.g.acc(a['POSITION']).astype(float); N=s.g.acc(a['NORMAL']).astype(float)
                R=norm_rot(C)
                V=(C[:3,:3]@V.T).T+C[:3,3]; N=(R@N.T).T; N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
                F=s.g.acc(pr['indices']).reshape(-1,3).astype(np.int64)
                W=s.g.acc(a['WEIGHTS_0']).astype(float); W/=np.maximum(W.sum(1,keepdims=True),1e-9)
                J=remap[s.g.acc(a['JOINTS_0']).astype(int)]
                s.parts[(n['name'],j['materials'][pr['material']]['name'])]=dict(V=V,N=N,F=F,J=J,W=W)
        s.bindR={k:np.block([[norm_rot(M),M[:3,3:4]],[np.zeros((1,3)),np.ones((1,1))]]) for k,M in s.bind.items()}
        s.parent={nm:(j['nodes'][s.par[s.jidx[nm]]].get('name') if s.par.get(s.jidx[nm]) is not None else None) for nm in s.joints}
    def pos(s,nm): return s.bindR[nm][:3,3].copy()

def write_glb(out_path,src,prims,anims_keep=None,apart=()):
    """prims: список dict(name,V,N,F,J,W,C). Всё сливается в один меш, по поверхности на prim. apart: то же, но каждый своим узлом, чтобы в игре его можно было спрятать."""
    j=src.j; buf=bytearray(); views=[]; accs=[]
    def add(arr,ctype,typ,target=None,minmax=False,normalized=False):
        nonlocal buf
        arr=np.ascontiguousarray(arr)
        while len(buf)%4: buf+=b'\0'
        v={'buffer':0,'byteOffset':len(buf),'byteLength':arr.nbytes}
        if target: v['target']=target
        buf+=arr.tobytes(); views.append(v)
        a={'bufferView':len(views)-1,'componentType':ctype,'count':len(arr),'type':typ}
        if normalized: a['normalized']=True
        if minmax: a['min']=np.atleast_1d(arr.min(0)).astype(float).tolist(); a['max']=np.atleast_1d(arr.max(0)).astype(float).tolist()
        accs.append(a); return len(accs)-1
    names=src.joints; nodes=[]
    rest={}
    for nm in names:
        p=src.parent[nm]; M=src.bindR[nm] if p not in src.bindR else np.linalg.inv(src.bindR[p])@src.bindR[nm]
        rest[nm]=M; nodes.append({'name':nm,'translation':M[:3,3].tolist(),'rotation':q_from(M[:3,:3]).tolist()})
    for i,nm in enumerate(names):
        ch=[k for k,x in enumerate(names) if src.parent[x]==nm]
        if ch: nodes[i]['children']=ch
    rootj=names.index('Root')
    ibm=np.array([np.linalg.inv(src.bindR[nm]).T for nm in names],np.float32).reshape(-1,16)
    skin={'joints':list(range(len(names))),'inverseBindMatrices':add(ibm,5126,'MAT4'),'skeleton':rootj}
    mats=[];meshprims=[]
    for p in list(prims)+list(apart):
        mats.append({'name':p['name'],'pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':0.9},'doubleSided':bool(p.get('double',False))})
        at={'POSITION':add(p['V'].astype(np.float32),5126,'VEC3',34962,True),'NORMAL':add(p['N'].astype(np.float32),5126,'VEC3',34962),
            'COLOR_0':add(np.clip(p['C']*255+0.5,0,255).astype(np.uint8),5121,'VEC4',34962,normalized=True),
            'JOINTS_0':add(p['J'].astype(np.uint8),5121,'VEC4',34962),'WEIGHTS_0':add(p['W'].astype(np.float32),5126,'VEC4',34962)}
        meshprims.append({'attributes':at,'indices':add(p['F'].reshape(-1).astype(np.uint32),5125,'SCALAR',34963),'material':len(mats)-1})
    arm=len(nodes); body=arm+1
    nodes.append({'name':'Rig','children':[rootj,body]}); nodes.append({'name':'Body','mesh':0,'skin':0})
    # имя меша не должно совпадать с костью Body
    nodes[body]['name']='MageMesh'
    meshes=[{'name':'MageMesh','primitives':meshprims[:len(prims)]}]
    for k,p in enumerate(apart):
        nodes[arm]['children'].append(len(nodes)); nodes.append({'name':p['name'],'mesh':len(meshes),'skin':0}); meshes.append({'name':p['name'],'primitives':[meshprims[len(prims)+k]]})
    # анимации
    armn=[n for n in j['nodes'] if n.get('name')=='CharacterArmature'][0]
    Ra=quat(armn.get('rotation',[0,0,0,1])); qa=np.array(armn.get('rotation',[0,0,0,1])); S=armn.get('scale',[1,1,1])[0]
    out=[]
    for a in j['animations']:
        nm=a['name'].split('|')[-1]
        if anims_keep and nm not in anims_keep: continue
        chans=[];samps=[];have=set(); tmax=0
        for c in a['channels']:
            node=j['nodes'][c['target']['node']].get('name'); path=c['target']['path']
            if node not in names or path=='scale': continue
            s=a['samplers'][c['sampler']]; t=src.g.acc(s['input']).astype(np.float32).reshape(-1); v=src.g.acc(s['output']).astype(float)
            tmax=max(tmax,float(t.max()))
            if path=='translation':
                v=v*S
                if node=='Root': v=(Ra@v.T).T
            else:
                v=v/np.linalg.norm(v,axis=1,keepdims=True)
                if node=='Root': v=qmul(np.broadcast_to(qa,v.shape),v)
            samps.append({'input':add(t,5126,'SCALAR',minmax=True),'output':add(v.astype(np.float32),5126,'VEC3' if path=='translation' else 'VEC4'),'interpolation':'LINEAR'})
            chans.append({'sampler':len(samps)-1,'target':{'node':names.index(node),'path':path}}); have.add((node,path))
        t2=np.array([0,tmax],np.float32)
        for b in names:
            d=j['nodes'][src.jidx[b]]; tr=np.array(d.get('translation',[0,0,0]))*S; q=np.array(d.get('rotation',[0,0,0,1])); q/=np.linalg.norm(q)
            if b=='Root': tr=Ra@tr; q=qmul(qa,q)
            if (b,'translation') not in have and np.abs(tr-rest[b][:3,3]).max()>1e-4:
                samps.append({'input':add(t2,5126,'SCALAR',minmax=True),'output':add(np.array([tr,tr],np.float32),5126,'VEC3'),'interpolation':'LINEAR'}); chans.append({'sampler':len(samps)-1,'target':{'node':names.index(b),'path':'translation'}})
            if (b,'rotation') not in have and 1-abs(float(q@q_from(rest[b][:3,:3])))>1e-6:
                samps.append({'input':add(t2,5126,'SCALAR',minmax=True),'output':add(np.array([q,q],np.float32),5126,'VEC4'),'interpolation':'LINEAR'}); chans.append({'sampler':len(samps)-1,'target':{'node':names.index(b),'path':'rotation'}})
        out.append({'name':nm,'channels':chans,'samplers':samps})
    while len(buf)%4: buf+=b'\0'
    doc={'asset':{'version':'2.0','generator':'3d_igruha tools/build_mage.py'},'scene':0,'scenes':[{'nodes':[arm]}],'nodes':nodes,'meshes':meshes,'skins':[skin],'materials':mats,'animations':out,'accessors':accs,'bufferViews':views,'buffers':[{'byteLength':len(buf)}]}
    js=json.dumps(doc,separators=(',',':')).encode(); js+=b' '*((4-len(js)%4)%4)
    with open(out_path,'wb') as f:
        f.write(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))); f.write(struct.pack('<I4s',len(js),b'JSON')+js); f.write(struct.pack('<I4s',len(buf),b'BIN\0')+bytes(buf))
if __name__=='__main__':
    import sys
    for p in sys.argv[1:]:
        s=Src(p); print(p,'расхождение поз',s.err)
        for k,v in s.parts.items(): print(k,len(v['F']),'tris y',v['V'][:,1].min().round(3),v['V'][:,1].max().round(3),'x',np.abs(v['V'][:,0]).max().round(3),'z',v['V'][:,2].min().round(3),v['V'][:,2].max().round(3))
        for b in ['Root','Body','Hips','Abdomen','Torso','Chest','Neck','Head','UpperArm.L','LowerArm.L','Wrist.L','UpperLeg.L','LowerLeg.L','Foot.L','PT.L','Middle1.L']: print(b,s.parent[b],s.pos(b).round(3))
