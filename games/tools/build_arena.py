"""Строит low-poly арену (руины круглого двора) и пишет arena.glb. Запуск: python tools/build_arena.py assets/models/arena.glb
Нужен модуль bpy (Blender как библиотека). Координаты ниже в осях Godot: x вправо, z к камере, y вверх."""
import bpy,bmesh,sys,math,random
from mathutils import Vector,Matrix,noise
R=13.2                      # радиус площадки, где можно ходить
random.seed(11); U=random.uniform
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

# ---------- пол ----------
fl=Batch('Floor')
def tile(poly,cx,cz,moss=0.1,dark=0.0):
    if len(poly)<3: return
    h=U(-0.018,0.012); bm=prism(poly,-0.25,h,0.03)
    ax=U(-0.008,0.008); az=U(-0.008,0.008)
    for v in bm.verts: v.co.z+= (v.co.x-cx)*ax+(-v.co.y-cz)*az
    c=mix(stone(cx,cz,moss),DARK,dark); fl.add(bm,c,0.04)
def sector(r0,r1,a0,a1,gap=0.035):
    n=max(2,int((a1-a0)*r1/0.9)+1); g0=gap/max(r0,0.3); g1=gap/r1; p=[]
    for i in range(n): a=a0+g1/2+(a1-a0-g1)*i/(n-1); p.append((math.sin(a)*(r1-gap/2),math.cos(a)*(r1-gap/2)))
    for i in reversed(range(n)): a=a0+g0/2+(a1-a0-g0)*i/(n-1); p.append((math.sin(a)*(r0+gap/2),math.cos(a)*(r0+gap/2)))
    return p
def split(poly):
    """треснувшая плита: режем случайной ломаной на две"""
    c=(sum(p[0] for p in poly)/len(poly),sum(p[1] for p in poly)/len(poly)); a=U(0,math.pi); nx,nz=math.cos(a),math.sin(a); d=nx*c[0]+nz*c[1]+U(-0.12,0.12)
    out=[]
    for s in(1,-1):
        q=[]; dd=d+s*0.012
        for i in range(len(poly)):
            p0,p1=poly[i],poly[(i+1)%len(poly)]; f0=s*(nx*p0[0]+nz*p0[1]-dd); f1=s*(nx*p1[0]+nz*p1[1]-dd)
            if f0>=0: q.append(p0)
            if f0*f1<0: t=f0/(f0-f1); q.append((p0[0]+(p1[0]-p0[0])*t,p0[1]+(p1[1]-p0[1])*t))
        if len(q)>=3: out.append(q)
    return out
rings=[1.55,2.05,3.6,5.2,6.9,8.6,10.3,12.0,13.6]
bm=prism([(math.sin(a*math.pi/12)*1.52,math.cos(a*math.pi/12)*1.52) for a in range(24)],-0.25,0.0,0.04); fl.add(bm,mix(STONE[0],DARK,0.35),0.02)
for k in range(len(rings)-1):
    r0,r1=rings[k],rings[k+1]; rm=(r0+r1)/2; n=int(2*math.pi*rm/(1.0 if k==0 else U(1.7,2.1))); off=U(0,1); cuts=[(i+off+U(-0.12,0.12))/n*2*math.pi for i in range(n)]; cuts.append(cuts[0]+2*math.pi)
    for i in range(n):
        p=sector(r0,r1,cuts[i],cuts[i+1]); a=(cuts[i]+cuts[i+1])/2; cx,cz=math.sin(a)*rm,math.cos(a)*rm; edge=max(0,(rm-9)/4)
        if k>3 and random.random()<0.05+0.10*edge: continue           # выпавшая плита
        dark=0.45 if k==0 else 0.0
        if k>0 and random.random()<0.22:
            for q in split(p): tile(q,cx,cz,0.1+0.25*edge,dark)
        else: tile(p,cx,cz,0.1+0.25*edge,dark)
fl.done()
# ---------- земля вокруг ----------
g=Batch('Ground'); bm=bmesh.new(); n=56; rr=[0,6,11,13.4,14.5,16,18,21,25,31,40,55]; prev=None
def gy(x,z):
    r=math.hypot(x,z); o=max(0,r-15.5)
    return -0.075+0.03*noise.noise(Vector((x*0.6,z*0.6,0)))+min(o*0.16,3.2)*(0.6+0.9*noise.noise(Vector((x*0.09,z*0.09,7))))*(1 if z<8 else -0.35)
rows=[[bm.verts.new(B(0,-0.09,0))]]
for r in rr[1:]: rows.append([bm.verts.new(B(math.sin(a*2*math.pi/n)*r,gy(math.sin(a*2*math.pi/n)*r,math.cos(a*2*math.pi/n)*r),math.cos(a*2*math.pi/n)*r)) for a in range(n)])
for a in range(n): bm.faces.new((rows[0][0],rows[1][a],rows[1][(a+1)%n]))
for k in range(1,len(rows)-1):
    for a in range(n):
        q=[rows[k][a],rows[k+1][a],rows[k+1][(a+1)%n],rows[k][(a+1)%n]]; bm.faces.new((q[0],q[1],q[2])); bm.faces.new((q[0],q[2],q[3]))
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
if sum(f.normal.z for f in bm.faces)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)
bm2=bm; vm={}
for f in list(bm2.faces):
    c=f.calc_center_median(); t=max(0,min(1,(noise.noise(Vector((c.x*0.2,c.y*0.2,5)))+0.35))); col=mix(DIRT,GRASS[0],t*0.8 if c.length>12.5 else 0.1); k=1+U(-0.05,0.05)
    vs=[]
    for v in f.verts:
        if v not in vm: vm[v]=g.bm.verts.new(v.co)
        vs.append(vm[v])
    nf=g.bm.faces.new(vs); nf.smooth=False
    for l in nf.loops: l[g.col]=(col[0]*k,col[1]*k,col[2]*k,1)
bm2.free(); g.done()
# ---------- стена по кругу ----------
wall=Batch('Walls'); col=[]
def wall_h(a):
    """a=0 к камере (юг), pi на север. На юге низко, чтобы стена не закрывала героя"""
    north=(1-math.cos(a))/2; return 0.55+2.7*north**1.6*(0.72+0.55*noise.noise(Vector((math.sin(a)*2.1,math.cos(a)*2.1,1.7))))
RW=14.35; rowh=0.46
for row in range(8):
    n=74; off=0.5*(row%2)
    for i in range(n):
        a=(i+off)/n*2*math.pi; h=wall_h(a); y=row*rowh
        if y+rowh*0.4>h+U(-0.22,0.22): continue
        if row>0 and random.random()<0.03: continue
        x,z=math.sin(a)*(RW+U(-0.04,0.04)),math.cos(a)*(RW+U(-0.04,0.04)); w=2*math.pi*RW/n
        wall.add(box(w*0.97,rowh*0.96,0.74+U(-0.05,0.05),0.045,0.02),stone(x,z,0.22 if row==0 else 0.06),0.05,None,place(x,y+rowh/2-0.03,z,a+U(-0.02,0.02)+0))
# контрфорсы и две арки на севере
def pier(a,h,w=1.15):
    y=0
    while y<h:
        hh=U(0.45,0.62); x,z=math.sin(a)*(RW-0.05),math.cos(a)*(RW-0.05); wall.add(box(w+U(-0.05,0.05),hh*0.97,w+U(-0.05,0.05),0.06,0.025),stone(x,z,0.1 if y<0.5 else 0.03),0.05,None,place(x,y+hh/2-0.03,z,a+U(-0.03,0.03))); y+=hh
    x,z=math.sin(a)*RW,math.cos(a)*RW; return x,z,y
for k in range(12):
    a=k/12*2*math.pi+0.13; north=(1-math.cos(a))/2; pier(a,1.0+3.4*north**1.5*U(0.75,1.05))
def arch(a,h=3.3,span=2.5):
    cx,cz=math.sin(a)*(RW+0.1),math.cos(a)*(RW+0.1); tx,tz=math.cos(a),-math.sin(a)
    for s in(-1,1):
        y=0
        while y<h:
            hh=0.55; wall.add(box(0.8,hh*0.97,0.95,0.05,0.02),stone(cx,cz,0.05),0.05,None,place(cx+tx*s*span/2,y+hh/2,cz+tz*s*span/2,a)); y+=hh
    m=9
    for i in range(m):
        if i==6: continue
        t=(i+0.5)/m*math.pi; px=-math.cos(t)*span/2; py=h+math.sin(t)*span/2*0.95; M=place(cx+tx*px,py,cz+tz*px,a)@Matrix.Rotation(-(math.pi/2-t)*-1,4,'Y'); wall.add(box(0.62,0.72,0.9,0.05,0.02),stone(cx,cz,0.03),0.05,None,M)
arch(math.pi-0.42); arch(math.pi+0.55)
wall.done()
# ---------- колонны-укрытия ----------
PILLARS=[(-5.7,-3.9,2.25,0.62),(5.5,-4.5,1.75,0.62),(-6.3,4.1,1.6,0.62),(6.0,4.4,2.05,0.62),(-0.6,-8.9,2.5,0.66),(0.9,9.1,1.35,0.6)]
pl=Batch('Pillars')
for x,z,h,r in PILLARS:
    pl.add(box(r*2.7,0.24,r*2.7,0.05,0.02),stone(x,z,0.2),0.04,None,place(x,0.11,z,U(-0.1,0.1))); pl.add(box(r*2.35,0.16,r*2.35,0.04,0.015),stone(x,z,0.1),0.04,None,place(x,0.30,z,U(-0.1,0.1)))
    y=0.36; k=0
    while y<h-0.05:
        dh=min(U(0.5,0.62),h-y+0.12); last=y+dh>=h-0.05; bm=bmesh.new(); seg=12
        bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r*0.98,radius2=r*0.96,depth=dh*0.97)
        for v in bm.verts:
            i=round(math.atan2(v.co.y,v.co.x)/(2*math.pi)*seg)
            if i%2==0: v.co.x*=0.93; v.co.y*=0.93       # каннелюры
        if last:
            nrm=Vector((U(-0.6,0.6),U(-0.6,0.6),1)).normalized(); bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),plane_co=(0,0,dh*0.12),plane_no=nrm,clear_outer=True)
            be=[e for e in bm.edges if e.is_boundary]; bmesh.ops.holes_fill(bm,edges=be)
        else: bmesh.ops.bevel(bm,geom=[e for e in bm.edges if abs(e.verts[0].co.z-e.verts[1].co.z)<1e-4],offset=0.03,segments=1,affect='EDGES')
        pl.add(bm,mix(stone(x,z,0.02),hexc('#77756f'),0.45),0.04,None,place(x+U(-0.02,0.02),y+dh/2,z+U(-0.02,0.02),U(0,0.5))); y+=dh; k+=1
    for j in range(7):
        a=U(0,6.28); d=r*U(1.35,2.1); s=U(0.07,0.2); pl.add(rock(s),stone(x,z,0.1),0.05,None,place(x+math.sin(a)*d,s*0.3,z+math.cos(a)*d,U(0,6)))
pl.done()
# ---------- обломки у стены, упавшие барабаны, трава ----------
rb=Batch('Rubble')
for i in range(150):
    a=U(0,6.28); d=RW-0.55-abs(random.gauss(0,0.45)); s=U(0.08,0.34) if d>12.9 else U(0.05,0.12); rb.add(rock(s),stone(math.sin(a)*d,math.cos(a)*d,0.2),0.05,None,place(math.sin(a)*d,s*0.25,math.cos(a)*d,U(0,6)))
for i in range(60):
    a=U(0,6.28); d=U(15.4,24); s=U(0.2,0.9); x,z=math.sin(a)*d,math.cos(a)*d; rb.add(rock(s),stone(x,z,0.35),0.05,None,place(x,gy(x,z)+s*0.15,z,U(0,6)))
def tuft(x,z,y,s):
    bm=bmesh.new()
    for i in range(random.randint(4,7)):
        a=U(0,6.28); w=0.03*s; h=U(0.16,0.34)*s; dx,dz=math.sin(a),math.cos(a); l=U(0.05,0.16)*s; o=0.05*s
        v=[bm.verts.new(B(dx*o-dz*w,0,dz*o+dx*w)),bm.verts.new(B(dx*o+dz*w,0,dz*o-dx*w)),bm.verts.new(B(dx*(o+l),h,dz*(o+l)))]; bm.faces.new(v)
    rb.add(bm,random.choice(GRASS),0.1,None,place(x,y,z))
for i in range(330):
    a=U(0,6.28); d=13.7-abs(random.gauss(0,1.1)) if random.random()<0.55 else U(15,26); x,z=math.sin(a)*d,math.cos(a)*d; tuft(x,z,-0.02 if d<14 else gy(x,z),U(0.8,1.5))
# мёртвые деревья за стеной, силуэты в тумане
def branch(bm,p,d,l,r,depth):
    q=p+d*l; n=5 if depth>1 else 3; up=d.orthogonal().normalized(); sd=d.cross(up); r2=r*0.62
    a=[bm.verts.new(p+(up*math.cos(k*2*math.pi/n)+sd*math.sin(k*2*math.pi/n))*r) for k in range(n)]; b=[bm.verts.new(q+(up*math.cos(k*2*math.pi/n)+sd*math.sin(k*2*math.pi/n))*r2) for k in range(n)]
    for k in range(n): bm.faces.new((a[k],a[(k+1)%n],b[(k+1)%n],b[k]))
    if depth>0:
        for i in range(2 if depth<3 else 3): branch(bm,q,(d+Vector((U(-1,1),U(-1,1),U(-0.1,0.7)))*0.75).normalized(),l*U(0.6,0.85),r2,depth-1)
for i in range(16):
    a=math.pi+U(-1.9,1.9); d=U(18,27); x,z=math.sin(a)*d,math.cos(a)*d; bm=bmesh.new(); branch(bm,Vector((0,0,-0.2)),Vector((U(-.15,.15),U(-.15,.15),1)).normalized(),U(1.3,2.0),U(0.16,0.26),3); rb.add(bm,WOOD,0.06,None,place(x,gy(x,z),z))
rb.done()
# ---------- жаровни ----------
br=Batch('Braziers')
for i,ang in enumerate((math.pi*0.78,math.pi*1.22,math.pi*0.36,math.pi*1.64)):
    x,z=math.sin(ang)*12.75,math.cos(ang)*12.75
    for k in range(3):
        a=k*2*math.pi/3+0.4; bm=box(0.05,1.0,0.05,0,0); br.add(bm,IRON,0.03,None,place(x+math.sin(a)*0.2,0.48,z+math.cos(a)*0.2,0)@Matrix.Rotation(0.18,4,Vector((math.cos(a),math.sin(a),0))))
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=10,radius1=0.17,radius2=0.36,depth=0.24); br.add(bm,IRON,0.05,None,place(x,1.02,z)); bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=10,radius1=0.33,radius2=0.15,depth=0.18); br.add(bm,mix(IRON,(0,0,0),0.4),0.05,None,place(x,1.03,z))
    for k in range(9): br.add(rock(U(0.05,0.09)),hexc('#1d1512'),0.1,None,place(x+U(-0.2,0.2),1.08+U(0,0.05),z+U(-0.2,0.2)))
    e=bpy.data.objects.new('Fire_%d'%i,None); e.location=B(x,1.12,z); bpy.context.collection.objects.link(e)
br.done()
# ---------- простые коллайдеры ----------
def coll(name,bm,M):
    bm.transform(M); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name+'-convcolonly',me); bpy.context.collection.objects.link(o)
for i,(x,z,h,r) in enumerate(PILLARS):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=12,radius1=r+0.04,radius2=r+0.04,depth=max(h,1.9)); coll('Pillar%d'%i,bm,place(x,max(h,1.9)/2,z))
n=32
for i in range(n):
    a=(i+0.5)/n*2*math.pi; bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(2*math.pi*RW/n*1.12,1.0,4.0),verts=bm.verts); coll('Wall%d'%i,bm,place(math.sin(a)*(RW+0.10),2.0,math.cos(a)*(RW+0.10),a))
bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=24,radius1=16,radius2=16,depth=1.0); coll('FloorCol',bm,place(0,-0.5,0))
tris=sum(len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH'); print('polys',tris)
bpy.ops.export_scene.gltf(filepath=sys.argv[1],export_format='GLB',export_yup=True,export_apply=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_materials='EXPORT',export_normals=True,export_texcoords=False)
