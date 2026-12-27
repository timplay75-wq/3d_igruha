"""Кирпичики, из которых сложены карты: плиты, блоки, камни, цвета. Нужен модуль bpy (Blender как библиотека).
Координаты в осях Godot: x вправо, z к камере, y вверх. Зерно случайности ставит сам строитель карты."""
import bpy,bmesh,sys,math,random
from mathutils import Vector,Matrix,noise
U=random.uniform
def B(x,y,z): return Vector((x,-z,y))   # Godot -> Blender
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
STONE=[hexc(c) for c in ('#5b5d61','#646460','#53575c','#6b6862','#5f6266')]; MOSS=hexc('#4c5640'); DIRT=hexc('#3b352d'); DARK=hexc('#3f4246'); GRASS=[hexc(c) for c in('#4b5238','#5a5a3c','#3f4933')]; WOOD=hexc('#4a3b2d'); IRON=hexc('#33343a')
bpy.ops.wm.read_factory_settings(use_empty=True)
mat=bpy.data.materials.new('stone'); mat.use_nodes=True
class Batch:
    """много кусочков в одном меше; цвет хранится по граням"""
    def __init__(s,name): s.name=name; s.bm=bmesh.new(); s.col=s.bm.loops.layers.color.new('Color')
    def add(s,bm2,color,jit=0.05,ao=None,M=None):
        if M is not None: bm2.transform(M)
        k=1+U(-jit,jit)*1.6; vm={}
        for v in bm2.verts: vm[v]=s.bm.verts.new(v.co)
        for f in bm2.faces:
            try: nf=s.bm.faces.new([vm[v] for v in f.verts])
            except ValueError: continue
            kk=k*(1+U(-jit,jit)*0.5); nf.smooth=False
            for l in nf.loops:
                a=1.0
                if ao: a=ao(l.vert.co)
                l[s.col]=(min(1,color[0]*kk*a),min(1,color[1]*kk*a),min(1,color[2]*kk*a),1)
        bm2.free()
    def done(s):
        me=bpy.data.meshes.new(s.name); s.bm.to_mesh(me); s.bm.free(); me.materials.append(mat); o=bpy.data.objects.new(s.name,me); bpy.context.collection.objects.link(o); me.color_attributes.active_color_index=0; me.color_attributes.render_color_index=0; return o
def mix(a,b,t): return tuple(a[i]*(1-t)+b[i]*t for i in range(3))
def stone(x=0,z=0,moss=0.12):
    c=random.choice(STONE); n=noise.noise(Vector((x*0.25,z*0.25,3)))
    c=mix(c,MOSS,max(0,min(0.65,moss+n*0.55-0.05))); return c
def prism(poly,y0,y1,bev=0.035):
    """многоугольник (x,z) -> плита с фаской по верху"""
    bm=bmesh.new(); vs=[bm.verts.new(B(x,y0,z)) for x,z in poly]; f=bm.faces.new(vs); bm.normal_update()
    if f.normal.z<0: f.normal_flip()
    r=bmesh.ops.extrude_face_region(bm,geom=[f]); top=[e for e in r['geom'] if isinstance(e,bmesh.types.BMVert)]
    for v in top: v.co.z=y1
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if bev>0:
        es=[e for e in bm.edges if all(abs(v.co.z-y1)<1e-5 for v in e.verts)]
        bmesh.ops.bevel(bm,geom=es,offset=bev,segments=1,affect='EDGES',profile=0.5)
    for f in [f for f in bm.faces if f.normal.z<-0.9]: bm.faces.remove(f)
    return bm
def box(sx,sy,sz,bev=0.04,jit=0.03):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts: v.co=Vector((v.co.x*sx+U(-jit,jit),v.co.y*sz+U(-jit,jit),v.co.z*sy+U(-jit,jit)))
    if bev: bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bev,segments=1,affect='EDGES')
    return bm
def rock(r,sub=1,sq=0.7):
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=sub,radius=r); o=Vector((U(0,99),U(0,99),U(0,99)))
    for v in bm.verts:
        v.co*=1+0.45*noise.noise(v.co/r*0.9+o); v.co.z*=sq
    return bm
def place(x,y,z,ry=0,rx=0,rz=0): return Matrix.Translation(B(x,y,z))@Matrix.Rotation(ry,4,'Z')@Matrix.Rotation(rx,4,'X')@Matrix.Rotation(rz,4,'Y')
