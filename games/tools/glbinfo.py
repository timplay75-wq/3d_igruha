import json,struct,sys
import numpy as np
np.set_printoptions(suppress=True,precision=3)
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class G:
    def __init__(s,p):
        b=open(p,'rb').read(); l=struct.unpack('<I',b[12:16])[0]
        s.j=json.loads(b[20:20+l]); s.b=b[20+l+8:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; t=CT[a['componentType']]; n=NC[a['type']]
        off=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or np.dtype(t).itemsize*n
        out=np.zeros((a['count'],n),t)
        raw=np.frombuffer(s.b,np.uint8)
        for c in range(1):
            idx=np.arange(a['count'])[:,None]*st+off+np.arange(np.dtype(t).itemsize*n)[None]
            out=raw[idx].copy().view(t).reshape(a['count'],n)
        if a.get('normalized'): out=out.astype(np.float32)/np.iinfo(t).max
        return out
if __name__=='__main__':
    for p in sys.argv[1:]:
        g=G(p); j=g.j; print('==',p)
        for m in j['meshes']:
            for pr in m['primitives']:
                P=g.acc(pr['attributes']['POSITION']); mt=j['materials'][pr['material']]
                print(m['name'],mt['name'],[round(x,3) for x in mt.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1])],len(P),'min',P.min(0),'max',P.max(0),[k for k in pr['attributes']])
        sk=j['skins'][0]; ibm=g.acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
        for k,ji in enumerate(sk['joints']):
            nm=j['nodes'][ji]['name']
            if any(c.isdigit() for c in nm): continue
            B=np.linalg.inv(ibm[k]); print(nm, B[:3,3], 'Y axis',B[:3,1]/np.linalg.norm(B[:3,1]))
        print([ (n.get('name'),n.get('scale'),n.get('rotation'),n.get('translation')) for n in j['nodes'][:0]], 'skins',len(j['skins']))
