"""Строит low-poly аванпост: костёр у ворот, двор, узкий коридор, зал мага. Запуск: python tools/build_outpost.py assets/models/outpost.glb
Нужен модуль bpy (Blender как библиотека). Координаты ниже в осях Godot: x вправо, z к камере, y вверх.

Камера смотрит с юга сверху и стены прозрачными не делает, поэтому всё, что стоит южнее места, где можно ходить, не выше 1,4 м.
Имена узлов говорят игре, что с ними делать (scripts/arena/outpost.gd):
  Top_Gate, Top_Keep          верх стен и крыша: видны снаружи, пропадают, когда герой внутри
  Fire_*                      здесь горит огонь
  Crate_ Barrel_ Boom_ Table_ Chair_ Bench_ Rack_ Shelf_   вещи; Boom_ взрывается от огня
  Banner_*                    знамёна
  At_*                        места: герой, маг, посты двух расстановок, привал
  Wall* Pillar* -convcolonly  простые коллайдеры, колонны ещё и укрытия"""
from blocks import *
random.seed(23)
ROW=0.46; LOW=3*ROW                          # ряд кладки и высота стены, за которой видно героя
YX,YZ=10.0,13.0                              # двор: x от -10 до 10, z от 0 до 13
CX,CZ=1.9,-9.0                               # коридор: x от -1.9 до 1.9, z от -9 до 0
HX,HZ=8.5,-24.0                              # зал: x от -8.5 до 8.5, z от -24 до -9
T=0.7                                        # толщина стен
GATE,DOOR=2.0,1.7                            # половина ширины ворот и дверей
TILE=[hexc(c) for c in('#5e3c36','#6a443b','#53342f','#704a3c','#5a3a38')]; PLANK=[hexc(c) for c in('#6d5138','#7a5b3d','#5f4630','#846443')]; DARKWOOD=hexc('#43342a')
RED=hexc('#7d2326'); GOLD=hexc('#b08a3e'); CLOTH=hexc('#8f8468'); BONE=hexc('#c9c0a6'); STEEL=hexc('#8d97a5'); EMBER=hexc('#ff7a2a')
SLATE=[hexc(c) for c in('#4d4a50','#57525a','#48474e','#5c565a')]

# ================================================================ кладка
def way(x0,z0,x1,z1): return math.hypot(x1-x0,z1-z0),math.atan2(-(z1-z0),x1-x0)
def wall(bt,x0,z0,x1,z1,y0,y1,th=T,moss=0.05,length=1.15,ragged=0.0):
    """кладка от точки до точки, ряды вперевязку"""
    L,a=way(x0,z0,x1,z1); n=max(1,round(L/length)); l=L/n; ux,uz=(x1-x0)/L,(z1-z0)/L
    for r in range(int(round((y1-y0)/ROW))):
        y=y0+r*ROW; cuts=[0]+([(i+0.5)*l for i in range(n)] if r%2 else [i*l for i in range(1,n)])+[L]
        for c0,c1 in zip(cuts,cuts[1:]):
            if ragged and y+ROW>y1-0.6 and random.random()<ragged: continue
            m=(c0+c1)/2; x,z=x0+ux*m,z0+uz*m; o=U(-0.03,0.03)
            bt.add(box((c1-c0)*0.975,ROW*0.965,th+U(-0.05,0.05),0.045,0.018),stone(x,z,moss+(0.14 if y<0.1 else 0)),0.05,None,place(x-uz*o,y+ROW/2-0.01,z+ux*o,a+U(-0.012,0.012)))
def merlons(bt,x0,z0,x1,z1,y,th=T,step=1.45):
    L,a=way(x0,z0,x1,z1); n=max(1,round(L/step)); ux,uz=(x1-x0)/L,(z1-z0)/L
    for i in range(n):
        m=(i+0.5)*L/n; x,z=x0+ux*m,z0+uz*m; bt.add(box(step*0.55,0.62+U(-0.05,0.05),th*0.95,0.055,0.025),stone(x,z,0.02),0.05,None,place(x,y+0.30,z,a+U(-0.03,0.03)))
def pier(bt,x,z,y0,y1,w=1.0,moss=0.08,d=None):
    y=y0
    while y<y1-0.05:
        h=min(U(0.44,0.52),y1-y) if y1-y>0.62 else y1-y
        bt.add(box(w+U(-0.04,0.04),h*0.97,(d or w)+U(-0.04,0.04),0.055,0.02),stone(x,z,moss),0.05,None,place(x,y+h/2-0.01,z,U(-0.02,0.02))); y+=h
def arch(bt,cx,cz,half,y0,depth,m=9,k=0.95,ring=0.55):
    """свод над проёмом, стена идёт вдоль x"""
    for i in range(m):
        t=(i+0.5)/m*math.pi; r=half+ring*0.42; px=-math.cos(t)*r; py=y0+math.sin(t)*r*k
        bt.add(box(math.pi*r/m*1.03,ring,depth,0.05,0.018),stone(cx+px,cz,0.02),0.05,None,place(cx+px,py,cz)@Matrix.Rotation(t-math.pi/2,4,'Y'))
def coll(name,bm,M):
    bm.transform(M); me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name+'-convcolonly',me); bpy.context.collection.objects.link(o)
walls_n=0
def solid(x0,x1,z0,z1,h=4.0,ry=0.0):
    """коробка, сквозь которую не пройти и не выстрелить"""
    global walls_n
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(abs(x1-x0),abs(z1-z0),h),verts=bm.verts)
    coll('Wall%d'%walls_n,bm,place((x0+x1)/2,h/2,(z0+z1)/2,ry)); walls_n+=1
def mark(name,x,z,y=0.0,ry=0.0):
    e=bpy.data.objects.new(name,None); e.location=B(x,y,z); e.rotation_euler=(0,0,ry); bpy.context.collection.objects.link(e)

# ================================================================ земля
def gy(x,z):
    """высота земли: внутри стен ровно, снаружи холмится, к югу понижается, чтобы не закрывать костёр"""
    dx=max(0,abs(x)-12.2); dz=max(0,-z-25.5) if z<0 else max(0,z-24.0); o=math.hypot(dx,dz)
    if z<13 and z>-26 and abs(x)>10.8 or z<-0.8 and abs(x)>2.7 and (z>-8.2 or abs(x)>9.3): o=max(o,0.9)
    up=min(o*0.17,3.4)*(0.55+0.9*noise.noise(Vector((x*0.09,z*0.09,7))))
    return -0.085+0.028*noise.noise(Vector((x*0.6,z*0.6,0)))+up*(1 if z<14 else -0.30)
def lane(x,z):
    """насколько тут натоптано: тропа от юга к воротам и двор"""
    path=max(0,1-abs(x-0.6*math.sin(z*0.23))/2.6) if z>13 else 0
    yard=1.0 if abs(x)<10 and 0<z<13 else 0.0
    camp=max(0,1-math.hypot(x+2.6,z-18.4)/4.2)
    return max(path,yard,camp)
g=Batch('Ground')
xs=[-46,-36,-28,-22,-18,-15]+[-12.6+i*1.4 for i in range(19)]+[15,18,22,28,36,46]; zs=[-52,-42,-35,-31,-28]+[-25.8+i*1.4 for i in range(37)]+[27.5,31,36,44]
vs=[[g.bm.verts.new(B(x+(U(-0.3,0.3) if abs(x)<30 else 0),0,z+(U(-0.3,0.3) if -40<z<32 else 0))) for x in xs] for z in zs]
for row in vs:
    for v in row: v.co.z=gy(v.co.x,-v.co.y)
for i in range(len(zs)-1):
    for k in range(len(xs)-1):
        q=[vs[i][k],vs[i+1][k],vs[i+1][k+1],vs[i][k+1]]
        for tri in ([(0,1,2),(0,2,3)] if random.random()<0.5 else [(0,1,3),(1,2,3)]):
            f=g.bm.faces.new([q[j] for j in tri]); f.smooth=False; f.normal_update()
            if f.normal.z<0: f.normal_flip()
            c=f.calc_center_median(); x,z=c.x,-c.y; t=max(0,min(1,noise.noise(Vector((c.x*0.2,c.y*0.2,5)))+0.5)); ln=lane(x,z)
            col=mix(mix(DIRT,GRASS[0],t*0.9),mix(DIRT,hexc('#4a4236'),0.6),min(1,ln*1.3)); kk=1+U(-0.06,0.06)
            for l in f.loops: l[g.col]=(col[0]*kk,col[1]*kk,col[2]*kk,1)
g.done()

# ================================================================ полы
fl=Batch('Floor')
def slab(poly,moss,shade=None,k=0.0,up=0.0,tilt=0.008):
    if len(poly)<3: return
    cx=sum(p[0] for p in poly)/len(poly); cz=sum(p[1] for p in poly)/len(poly); bm=prism(poly,-0.25,up+U(-0.018,0.010),0.03); ax,az=U(-tilt,tilt),U(-tilt,tilt)
    for v in bm.verts: v.co.z+=(v.co.x-cx)*ax+(-v.co.y-cz)*az
    c=stone(cx,cz,moss); fl.add(bm,mix(c,shade,k) if shade else c,0.045)
def split(poly):
    c=(sum(p[0] for p in poly)/len(poly),sum(p[1] for p in poly)/len(poly)); a=U(0,math.pi); nx,nz=math.cos(a),math.sin(a); d=nx*c[0]+nz*c[1]+U(-0.12,0.12); out=[]
    for s in(1,-1):
        q=[]; dd=d+s*0.012
        for i in range(len(poly)):
            p0,p1=poly[i],poly[(i+1)%len(poly)]; f0=s*(nx*p0[0]+nz*p0[1]-dd); f1=s*(nx*p1[0]+nz*p1[1]-dd)
            if f0>=0: q.append(p0)
            if f0*f1<0: t=f0/(f0-f1); q.append((p0[0]+(p1[0]-p0[0])*t,p0[1]+(p1[1]-p0[1])*t))
        if len(q)>=3: out.append(q)
    return out
def pave(x0,x1,z0,z1,size,moss=0.08,miss=0.0,crack=0.15,shade=None,k=0.0,keep=None,up=0.0):
    """ряды плит разной ширины"""
    z=z0; row=0
    while z<z1-0.05:
        d=size*U(0.85,1.15);
        if z1-z-d<size*0.45: d=z1-z
        n=max(1,round((x1-x0)/(size*U(1.15,1.45)))); off=U(0.25,0.75)
        cuts=[x0]+sorted(x0+(x1-x0)*(i+off+U(-0.12,0.12))/n for i in range(n) if 0.12<(i+off)/n<0.90)+[x1]
        for a,b in zip(cuts,cuts[1:]):
            cx,cz=(a+b)/2,z+d/2
            if keep and not keep(cx,cz) or random.random()<miss: continue
            g_=0.018; j=lambda:U(-0.012,0.012); p=[(a+g_+j(),z+g_+j()),(b-g_+j(),z+g_+j()),(b-g_+j(),z+d-g_+j()),(a+g_+j(),z+d-g_+j())]
            for q in (split(p) if random.random()<crack else [p]): slab(q,moss,shade,k,up)
        z+=d; row+=1
# дорожка через двор, вокруг неё островки мостовой в утоптанной земле
pave(-2.3,2.3,0.0,13.7,1.05,0.14,0.05,0.25)
def island(x,z): return abs(x)>2.35 and noise.noise(Vector((x*0.21+4,z*0.24,2)))>0.02-0.35*max(0,1-abs(x)/5)
pave(-9.9,-2.35,0.1,12.9,0.92,0.22,0.06,0.2,keep=island); pave(2.35,9.9,0.1,12.9,0.92,0.22,0.06,0.2,keep=island)
pave(-1.9,1.9,13.7,16.2,0.95,0.30,0.22,0.3)
pave(-CX,CX,CZ,0.0,1.15,0.04,0.0,0.12,SLATE[0],0.35)
pave(-HX,HX,HZ,CZ,1.45,0.0,0.0,0.07,SLATE[1],0.6)
fl.done()
# ковры: дорожка от двери к столу и большой под столом
rug=Batch('Rugs')
def carpet(x0,x1,z0,z1,c,trim,y=0.022):
    for a,b,cc,yy in ((0,0.0,trim,y),(0.16,0.16,c,y+0.008)):
        rug.add(prism([(x0+a,z0+b),(x1-a,z0+b),(x1-a,z1-b),(x0+a,z1-b)],-0.02,yy,0.0),cc,0.02)
RUG=mix(RED,hexc('#4a3230'),0.45); TRIM=mix(GOLD,DARK,0.35)
carpet(-1.15,1.15,-18.6,-9.2,RUG,TRIM); carpet(-3.6,3.6,-23.1,-18.75,mix(RUG,DARK,0.25),TRIM)
for i in range(7): rug.add(prism([(-0.42,-17.9+i*1.32),(0,-17.45+i*1.32),(0.42,-17.9+i*1.32),(0,-18.35+i*1.32)],-0.02,0.036,0),mix(TRIM,RUG,0.35),0.02)
rug.done()

# ================================================================ стены, которые видны всегда
w=Batch('Walls')
for s in(-1,1):
    # южная стена двора низкая, верх у неё снимается
    wall(w,s*(GATE+1.3),YZ+T/2,s*(YX+T),YZ+T/2,0,LOW,moss=0.14); pier(w,s*(GATE+0.75),YZ+T/2,0,LOW+0.06,1.45,0.12,1.35)
    # бока и север двора
    wall(w,s*(YX+T/2),0.0,s*(YX+T/2),YZ,0,6*ROW,moss=0.10); merlons(w,s*(YX+T/2),0.3,s*(YX+T/2),YZ-0.2,6*ROW)
    wall(w,s*(DOOR+0.95),-T/2,s*(YX+T),-T/2,0,7*ROW,moss=0.06); merlons(w,s*(DOOR+1.6),-T/2,s*(YX-0.2),-T/2,7*ROW)
    pier(w,s*(YX+T/2),-T/2,0,8*ROW,1.25); pier(w,s*(YX+T/2),YZ+T/2,0,LOW+0.1,1.3,0.14)
    pier(w,s*(DOOR+0.5),-T/2+0.06,0,LOW+0.04,1.0,0.04,1.0)
    # коридор
    wall(w,s*(CX+T/2),-T,s*(CX+T/2),CZ+T,0,5*ROW,moss=0.03)
    # зал: южная стена низкая, остальные целые
    pier(w,s*(DOOR+0.5),CZ+T/2,0,LOW+0.04,1.0,0.03,1.0); wall(w,s*(DOOR+0.95),CZ+T/2,s*(HX+T),CZ+T/2,0,LOW,moss=0.03)
    wall(w,s*(HX+T/2),CZ+T/2,s*(HX+T/2),HZ-T/2,0,7*ROW,moss=0.03); pier(w,s*(HX+T/2),CZ+T/2,0,LOW+0.06,1.15,0.05); pier(w,s*(HX+T/2),HZ-T/2,0,8*ROW,1.2,0.04)
wall(w,-HX-T,HZ-T/2,HX+T,HZ-T/2,0,8*ROW,moss=0.03)
# пилястры на северной стене зала держат знамя
for s in(-1,1): pier(w,s*1.75,HZ+0.10,0,7.6*ROW,0.62,0.02,0.42)
w.done()

# ================================================================ колонны
PILLARS=[(-4.3,-13.3,0.62),(4.3,-13.3,0.62),(-4.3,-18.5,0.62),(4.3,-18.5,0.62)]
pl=Batch('Pillars'); keep=Batch('Top_Keep'); gate=Batch('Top_Gate')
def drum(bt,x,z,r,y,dh,seg=12):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r*0.98,radius2=r*0.96,depth=dh*0.97)
    for v in bm.verts:
        i=round(math.atan2(v.co.y,v.co.x)/(2*math.pi)*seg)
        if i%2==0: v.co.x*=0.93; v.co.y*=0.93
    bmesh.ops.bevel(bm,geom=[e for e in bm.edges if abs(e.verts[0].co.z-e.verts[1].co.z)<1e-4],offset=0.03,segments=1,affect='EDGES')
    bt.add(bm,mix(stone(x,z,0.0),SLATE[1],0.45),0.04,None,place(x+U(-0.012,0.012),y+dh/2,z+U(-0.012,0.012),U(0,0.5)))
for x,z,r in PILLARS:
    pl.add(box(r*2.7,0.22,r*2.7,0.05,0.015),SLATE[0],0.04,None,place(x,0.10,z)); pl.add(box(r*2.35,0.14,r*2.35,0.04,0.01),SLATE[1],0.04,None,place(x,0.28,z))
    drum(pl,x,z,r,0.34,0.54); drum(pl,x,z,r,0.88,0.52)
    for k in range(4): drum(keep,x,z,r*0.98,1.40+k*0.55,0.55)
    keep.add(box(r*2.5,0.30,r*2.5,0.06,0.01),SLATE[1],0.04,None,place(x,3.74,z))
pl.done()

# ================================================================ верх ворот
for s in(-1,1):
    wall(gate,s*(GATE+1.3),YZ+T/2,s*(YX+T),YZ+T/2,LOW,LOW+3*ROW,moss=0.05); merlons(gate,s*(GATE+1.7),YZ+T/2,s*(YX-0.2),YZ+T/2,LOW+3*ROW)
    pier(gate,s*(YX+T/2),YZ+T/2,LOW+0.1,8*ROW,1.3,0.06); pier(gate,s*(GATE+0.75),YZ+T/2,LOW+0.06,4.35,1.45,0.05,1.35)
    for k in(-1,1):
        for q in(-1,1): gate.add(box(0.46,0.55,0.46,0.05,0.02),stone(s*3,13,0.02),0.05,None,place(s*(GATE+0.75)+k*0.46,4.60,YZ+T/2+q*0.42))
arch(gate,0,YZ+T/2,GATE,2.05,0.95,11,0.62,0.52)
wall(gate,-GATE-0.1,YZ+T/2,GATE+0.1,YZ+T/2,3.62,3.62+ROW,0.8); merlons(gate,-GATE,YZ+T/2,GATE,YZ+T/2,3.62+ROW,0.8,1.3)
for i in range(6): gate.add(box(0.13,0.95,0.10,0.015,0.01),IRON,0.05,None,place(-1.55+i*0.62,2.75+0.45*math.sin((i+0.5)/6*math.pi),YZ+T/2)) # поднятая решётка
gate.done()
# распахнутые створки
dr=Batch('Doors')
for s in(-1,1):
    for i in range(4): dr.add(box(0.12,2.0+U(-0.03,0.03),0.46,0.02,0.012),random.choice(PLANK),0.06,None,place(s*(GATE+0.02),1.02,YZ-0.30-i*0.48))
    for y in(0.45,1.6): dr.add(box(0.05,0.12,1.9,0.01,0.005),IRON,0.04,None,place(s*(GATE-0.06),y,YZ-1.02))
dr.done()

# ================================================================ крыша и верх стен над коридором и залом
for s in(-1,1):
    pier(keep,s*(DOOR+0.5),-T/2+0.06,LOW+0.04,2.75,1.0,0.03,1.0); pier(keep,s*(DOOR+0.5),CZ+T/2,LOW+0.04,2.75,1.0,0.03,1.0)
    wall(keep,s*(DOOR+0.95),CZ+T/2,s*(HX+T),CZ+T/2,LOW,7*ROW,moss=0.02); pier(keep,s*(HX+T/2),CZ+T/2,LOW+0.06,8*ROW,1.15,0.03)
arch(keep,0,-T/2+0.02,DOOR,2.35,0.95,9,0.62,0.46); arch(keep,0,CZ+T/2,DOOR,2.35,0.95,9,0.62,0.46)
wall(keep,-DOOR-1.0,-T/2,DOOR+1.0,-T/2,3.65,3.65+ROW)
def tiles_x(x0,x1,ze,ye,zr,yr,s):
    """скат, конёк вдоль x; s=1 южный, -1 северный"""
    L=math.hypot(zr-ze,yr-ye); a=math.atan2(yr-ye,abs(zr-ze)); n=round(L/0.66); m=round((x1-x0)/0.92)
    keep.add(box(x1-x0,0.10,L,0,0),DARKWOOD,0.02,None,place((x0+x1)/2,(ye+yr)/2-0.06,(ze+zr)/2,0,a*s))
    for r in range(n):
        t=(r+0.5)/n; z=ze+(zr-ze)*t; y=ye+(yr-ye)*t; off=0.5*(r%2)
        for i in range(m+(r%2)):
            c0=max(x0,x0+(i-off)*(x1-x0)/m); c1=min(x1,x0+(i+1-off)*(x1-x0)/m)
            if c1-c0<0.12: continue
            if random.random()<0.012: continue
            keep.add(box((c1-c0)*0.97,0.10,L/n*1.32,0.022,0.014),mix(random.choice(TILE),MOSS,max(0,0.45*noise.noise(Vector((c0*0.3,z*0.3,1))))),0.07,None,place((c0+c1)/2,y+0.05+U(-0.012,0.012),z,U(-0.02,0.02),(a-0.07)*s))
def tiles_z(z0,z1,xe,ye,xr,yr,s):
    """скат, конёк вдоль z; s=1 восточный, -1 западный"""
    L=math.hypot(xr-xe,yr-ye); a=math.atan2(yr-ye,abs(xr-xe)); n=round(L/0.60); m=round((z1-z0)/0.92)
    keep.add(box(L,0.10,z1-z0,0,0),DARKWOOD,0.02,None,place((xe+xr)/2,(ye+yr)/2-0.06,(z0+z1)/2,0,0,a*s))
    for r in range(n):
        t=(r+0.5)/n; x=xe+(xr-xe)*t; y=ye+(yr-ye)*t; off=0.5*(r%2)
        for i in range(m+(r%2)):
            c0=max(z0,z0+(i-off)*(z1-z0)/m); c1=min(z1,z0+(i+1-off)*(z1-z0)/m)
            if c1-c0<0.12: continue
            keep.add(box(L/n*1.32,0.10,(c1-c0)*0.97,0.022,0.014),mix(random.choice(TILE),MOSS,max(0,0.4*noise.noise(Vector((x*0.3,c0*0.3,1))))),0.07,None,place(x,y+0.05+U(-0.012,0.012),(c0+c1)/2,U(-0.02,0.02),0,(a-0.07)*s))
tiles_z(CZ-1.4,0.35,3.05,2.95,0.0,4.75,1); tiles_z(CZ-1.4,0.35,-3.05,2.95,0.0,4.75,-1)
ZM=(CZ+HZ)/2; tiles_x(-HX-1.1,HX+1.1,CZ+1.35,3.15,ZM,7.1,1); tiles_x(-HX-1.1,HX+1.1,HZ-1.35,3.75,ZM,7.1,-1)
for i in range(20): keep.add(box(0.98,0.20,0.42,0.05,0.02),mix(TILE[2],DARK,0.3),0.06,None,place(-HX-1.05+(i+0.5)*(2*HX+2.1)/20,7.20,ZM))
for i in range(10): keep.add(box(0.36,0.18,0.98,0.05,0.02),mix(TILE[2],DARK,0.3),0.06,None,place(0,4.84,0.30-(i+0.5)*1.06))
def gable(poly,z=None,x=None,c=PLANK):
    """щипец из досок: многоугольник (вдоль стены, вверх)"""
    lo,hi=min(p[0] for p in poly),max(p[0] for p in poly); n=round((hi-lo)/0.42)
    for i in range(n):
        a=lo+(hi-lo)*(i+0.5)/n; ys=[]
        for k in range(len(poly)):
            p,q=poly[k],poly[(k+1)%len(poly)]
            if (p[0]-a)*(q[0]-a)<0: ys.append(p[1]+(q[1]-p[1])*(a-p[0])/(q[0]-p[0]))
        if len(ys)<2 or max(ys)-min(ys)<0.08: continue
        h=max(ys)-min(ys); y=(max(ys)+min(ys))/2; b=(hi-lo)/n
        keep.add(box(b*0.96,h,0.14,0.015,0.012) if x is None else box(0.14,h,b*0.96,0.015,0.012),mix(random.choice(c),DARKWOOD,0.45),0.07,None,place(a,y,z) if x is None else place(x,y,a))
gable([(-2.75,3.0),(2.75,3.0),(0,4.62)],z=-0.16)
for s in(-1,1): gable([(HZ-1.0,3.55),(CZ+1.0,3.2),(ZM,6.9)],x=s*(HX+0.45))
# окна в южной стене зала светятся, пока крыша на месте
for s in(-1,1):
    for x in(4.4,7.0):
        keep.add(box(0.62,0.95,0.10,0.02,0.0),hexc('#120d0b'),0.0,None,place(s*x,2.25,CZ+T+0.02)); keep.add(box(0.80,0.12,0.18,0.02,0.01),SLATE[2],0.05,None,place(s*x,1.72,CZ+T+0.05))
keep.done()
gl=Batch('Top_Glow')
for s in(-1,1):
    for x in(4.4,7.0):
        for dx in(-0.14,0.14): gl.add(box(0.22,0.80,0.05,0,0),hexc('#ffb25a'),0.05,None,place(s*x+dx,2.26,CZ+T+0.08))
gl.done()

# ================================================================ вещи: одна сетка на вид, на карте стоят копиями
KIND={}
def prop(kind,name,x,z,ry=0.0,y=0.0):
    make,v=kind
    key=make.__name__+str(v)
    if key not in KIND:
        b=Batch(key); make(b,v); o=b.done(); KIND[key]=o.data; bpy.data.objects.remove(o)
    o=bpy.data.objects.new(name,KIND[key]); o.location=B(x,y,z); o.rotation_euler=(0,0,ry); bpy.context.collection.objects.link(o)
def P(x,y,z,ry=0,rx=0,rz=0): return place(x,y,z,ry,rx,rz)
def crate(b,v):
    s=(0.92,0.80,1.02)[v]; h=s*(0.95,1.0,0.86)[v]; b.add(box(s*0.90,h*0.94,s*0.90,0,0),mix(PLANK[0],DARKWOOD,0.55),0.02,None,P(0,h/2,0))
    for k in range(4):
        a=k*math.pi/2; M=Matrix.Rotation(a,4,'Z')
        for i in range(4): b.add(box(s*0.215,h*0.90,0.045,0.01,0.008),random.choice(PLANK),0.07,None,M@P((i-1.5)*s*0.225,h/2,s*0.455))
        for y in(0.07,h-0.07): b.add(box(s*0.99,0.13,0.07,0.015,0.006),mix(PLANK[3],BONE,0.10),0.05,None,M@P(0,y,s*0.475))
        b.add(box(0.12,h,0.12,0.015,0.006),mix(PLANK[3],BONE,0.06),0.05,None,M@P(s*0.455,h/2,s*0.455))
        b.add(box(0.10,s*1.12,0.045,0.01,0.004),PLANK[1],0.05,None,M@P(0,h/2,s*0.485)@Matrix.Rotation(0.80*(1 if v%2 else -1),4,'Y'))
    for i in range(4): b.add(box(s*0.92,0.05,s*0.215,0.01,0.008),random.choice(PLANK),0.07,None,P(0,h-0.015,(i-1.5)*s*0.225))
def lathe(prof,n=10,jit=0.0):
    bm=bmesh.new(); R=[[bm.verts.new(B(math.sin(2*math.pi*k/n)*r,y,math.cos(2*math.pi*k/n)*r)) for k in range(n)] for r,y in prof]
    for a,c in zip(R,R[1:]):
        for k in range(n): bm.faces.new((a[k],a[(k+1)%n],c[(k+1)%n],c[k]))
    bm.faces.new(R[-1]); bm.faces.new(R[0][::-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); return bm
def barrel(b,v):
    """v=1 взрывается: красная, с потёками смолы и углями на крышке"""
    n=10; prof=[(0.30,0.0),(0.375,0.28),(0.395,0.52),(0.375,0.76),(0.305,1.02)]
    for k in range(n):
        bm=bmesh.new(); a0,a1=2*math.pi*(k+0.03)/n,2*math.pi*(k+0.97)/n; R=[[bm.verts.new(B(math.sin(a)*r,y,math.cos(a)*r)) for a in(a0,a1)] for r,y in prof]
        for p,q in zip(R,R[1:]): bm.faces.new((p[0],p[1],q[1],q[0]))
        c=mix(random.choice(PLANK),DARKWOOD,0.15) if v==0 else mix(hexc('#8e2f22'),hexc('#6b221c'),U(0,1)); b.add(bm,c,0.06)
    b.add(lathe([(0.29,0.02),(0.29,0.965)]),mix(PLANK[2],DARKWOOD,0.4) if v==0 else hexc('#3a1714'),0.03)
    for y,r in((0.16,0.362),(0.52,0.408),(0.88,0.362)): b.add(lathe([(r-0.03,y-0.045),(r+0.006,y-0.04),(r+0.006,y+0.04),(r-0.03,y+0.045)]),IRON if v==0 else hexc('#24201f'),0.04)
    if v:
        b.add(lathe([(0.17,0.955),(0.12,1.0)],7),hexc('#17100f'),0.05)
        for k in range(5): a=U(0,6.28); b.add(rock(U(0.035,0.055)),EMBER,0.1,None,P(math.sin(a)*0.09,1.0,math.cos(a)*0.09))
        for k in range(3): b.add(box(0.07,U(0.3,0.5),0.02,0.01,0.004),hexc('#17100f'),0.05,None,Matrix.Rotation(k*2.1+0.4,4,'Z')@P(0,0.80,0.378))
def table(b,v):
    if v==0:                                 # стол мага: карта, свечи, книги
        L,D,H=3.4,1.35,0.80
        for i in range(5): b.add(box(L+U(-0.05,0.05),0.09,D/5*0.97,0.018,0.008),random.choice(PLANK),0.06,None,P(0,H-0.045,(i-2)*D/5))
        for s in(-1,1):
            b.add(box(0.14,H-0.09,D*0.62,0.02,0.01),DARKWOOD,0.05,None,P(s*L*0.36,(H-0.09)/2,0)); b.add(box(0.22,0.10,D*0.92,0.02,0.01),DARKWOOD,0.05,None,P(s*L*0.36,0.05,0))
        b.add(box(L*0.70,0.10,0.10,0.015,0.01),DARKWOOD,0.05,None,P(0,0.34,0))
        b.add(prism([(-0.72,-0.38),(0.70,-0.42),(0.74,0.36),(-0.68,0.40)],H,H+0.012,0),BONE,0.02)
        for k in range(9): b.add(prism([(a,z) for a,z in((0,0),(0.10,0.012),(0.10,0.03),(0,0.02))],H+0.012,H+0.018,0),RED,0.05,None,Matrix.Translation(B(U(-0.55,0.45),0,U(-0.28,0.24)))@Matrix.Rotation(U(0,3),4,'Z'))
        for x,z,h in((-1.35,0.30,0.20),(-1.22,-0.22,0.13),(1.42,-0.34,0.17),(1.30,0.36,0.24)):
            b.add(lathe([(0.075,H),(0.055,H+0.02)],6),IRON,0.04,None,P(x,0,z)); b.add(lathe([(0.030,H+0.02),(0.028,H+0.02+h)],6),BONE,0.03,None,P(x,0,z)); b.add(rock(0.024),hexc('#ffd27a'),0.0,None,P(x,H+0.05+h,z))
        for x,z,c,a in((1.02,-0.12,'#3d4f6b',0.3),(1.04,-0.10,'#5b3a2a',-0.2),(-0.98,0.10,'#4c5a3a',0.9)): b.add(box(0.30,0.075,0.22,0.01,0.004),hexc(c),0.05,None,P(x,H+0.04+(0.075 if a<0 else 0),z,a))
        b.add(lathe([(0.05,H),(0.02,H+0.03),(0.02,H+0.10),(0.055,H+0.13),(0.05,H+0.20)],7),GOLD,0.04,None,P(-0.90,0,-0.36))
    else:                                    # простой стол стражи
        L,D,H=1.9,0.95,0.78
        for i in range(4): b.add(box(L+U(-0.04,0.04),0.08,D/4*0.97,0.018,0.01),random.choice(PLANK),0.07,None,P(0,H-0.04,(i-1.5)*D/4))
        for s in(-1,1):
            for q in(-1,1): b.add(box(0.11,H-0.08,0.11,0.015,0.01),DARKWOOD,0.05,None,P(s*L*0.42,(H-0.08)/2,q*D*0.36))
        for x,z in((-0.55,0.1),(0.35,-0.2),(0.62,0.15)): b.add(lathe([(0.055,H),(0.05,H+0.13)],7),IRON if x>0 else PLANK[2],0.05,None,P(x,0,z))
        b.add(lathe([(0.17,H),(0.20,H+0.03)],8),PLANK[3],0.05,None,P(-0.1,0,-0.05)); b.add(rock(0.09),hexc('#8a6a3c'),0.05,None,P(-0.1,H+0.08,-0.05))
def throne(b,v):
    b.add(box(0.86,0.12,0.80,0.03,0.01),DARKWOOD,0.05,None,P(0,0.44,0)); b.add(box(0.66,0.09,0.62,0.04,0.01),RED,0.04,None,P(0,0.53,0.03))
    for s in(-1,1):
        for q in(-1,1): b.add(box(0.12,0.40,0.12,0.02,0.01),DARKWOOD,0.05,None,P(s*0.36,0.20,q*0.33))
        b.add(box(0.12,1.36,0.14,0.03,0.01),DARKWOOD,0.05,None,P(s*0.38,0.70,-0.36)); b.add(rock(0.075),GOLD,0.05,None,P(s*0.38,1.42,-0.36))
        b.add(box(0.11,0.08,0.70,0.02,0.01),DARKWOOD,0.05,None,P(s*0.38,0.76,-0.02)); b.add(box(0.09,0.30,0.09,0.015,0.01),DARKWOOD,0.05,None,P(s*0.38,0.60,0.28))
    b.add(box(0.66,0.80,0.07,0.02,0.008),mix(RED,DARK,0.2),0.04,None,P(0,0.94,-0.36)); b.add(box(0.72,0.12,0.12,0.03,0.01),GOLD,0.05,None,P(0,1.36,-0.36))
def stool(b,v):
    b.add(lathe([(0.21,0.40),(0.22,0.47)],8),PLANK[1],0.05)
    for k in range(3): a=k*2.094; b.add(box(0.06,0.42,0.06,0.01,0.006),DARKWOOD,0.05,None,P(math.sin(a)*0.14,0.20,math.cos(a)*0.14))
def bench(b,v):
    for i in range(2): b.add(box(2.1,0.07,0.19,0.015,0.01),random.choice(PLANK),0.06,None,P(0,0.45,(i-0.5)*0.2))
    for s in(-1,1): b.add(box(0.09,0.42,0.34,0.015,0.01),DARKWOOD,0.05,None,P(s*0.82,0.21,0))
def shelf(b,v):
    W,H,D=2.0,1.95,0.46; b.add(box(W,H,0.07,0.01,0.005),DARKWOOD,0.04,None,P(0,H/2,-D/2+0.04))
    for s in(-1,1): b.add(box(0.09,H,D,0.015,0.006),PLANK[2],0.05,None,P(s*(W/2-0.04),H/2,0))
    for y in(0.06,0.52,0.98,1.44,H-0.04): b.add(box(W-0.1,0.06,D*0.95,0.01,0.005),PLANK[0],0.05,None,P(0,y,0))
    for y in(0.09,0.55,1.01,1.47):
        x=-W/2+0.14
        while x<W/2-0.18:
            t=U(0.05,0.10); h=U(0.24,0.36)
            if random.random()<0.86: b.add(box(t*0.92,h,0.26,0.006,0.002),hexc(random.choice(['#6b2f2b','#2f4a63','#4d5a38','#7a6338','#4a3a5c','#5a4433','#8a7f66'])),0.08,None,P(x+t/2,y+h/2,0.03,0,0,U(-0.03,0.03)))
            x+=t
def rack(b,v):
    for s in(-1,1): b.add(box(0.09,1.15,0.09,0.015,0.008),DARKWOOD,0.05,None,P(s*0.78,0.57,0)); b.add(box(0.10,0.08,0.62,0.015,0.008),DARKWOOD,0.05,None,P(s*0.78,0.04,0))
    for y in(0.38,0.98): b.add(box(1.70,0.08,0.10,0.015,0.008),PLANK[1],0.05,None,P(0,y,0.02))
    for i,x in enumerate((-0.55,-0.22,0.12)):
        M=P(x,0.0,0.13,0,-0.13); b.add(box(0.075,0.98,0.022,0.012,0.0),STEEL,0.05,None,M@P(0,0.52,0)); b.add(box(0.27,0.05,0.05,0.01,0),IRON,0.05,None,M@P(0,1.02,0)); b.add(box(0.045,0.20,0.045,0.01,0),hexc('#4a382c'),0.05,None,M@P(0,1.14,0))
    for x in(0.40,0.62):
        M=P(x,0.0,0.12,0,-0.10); b.add(box(0.045,1.65,0.045,0.008,0),PLANK[2],0.05,None,M@P(0,0.83,0)); b.add(box(0.085,0.26,0.03,0.012,0),STEEL,0.05,None,M@P(0,1.74,0))
def dummy(b,v):
    b.add(box(0.12,1.45,0.12,0.02,0.01),DARKWOOD,0.05,None,P(0,0.72,0)); b.add(box(1.15,0.10,0.10,0.02,0.01),PLANK[2],0.05,None,P(0,1.12,0,0,0,0.06))
    b.add(lathe([(0.17,0.62),(0.25,0.80),(0.26,1.05),(0.17,1.26)],8),CLOTH,0.06); b.add(lathe([(0.10,1.30),(0.16,1.40),(0.15,1.55),(0.07,1.64)],8),mix(CLOTH,DIRT,0.25),0.06)
    b.add(box(0.80,0.09,0.09,0.015,0.01),DARKWOOD,0.05,None,P(0,0.05,0)); b.add(box(0.09,0.09,0.80,0.015,0.01),DARKWOOD,0.05,None,P(0,0.05,0))
def sack(b,v):
    b.add(lathe([(0.20,0.0),(0.27,0.14),(0.24,0.34),(0.09,0.48),(0.11,0.55)],8),mix(CLOTH,DIRT,0.15*v),0.08)
W2=math.pi/2
prop((table,0),'Table_mage',0,-20.55); prop((throne,0),'Chair_mage',0,-21.95)
prop((shelf,0),'Shelf_1',-5.7,-23.66); prop((shelf,1),'Shelf_2',5.7,-23.66); prop((shelf,2),'Shelf_3',-8.16,-20.4,W2)
prop((rack,0),'Rack_1',8.10,-14.2,-W2); prop((bench,0),'Bench_1',7.75,-19.2,W2); prop((bench,0),'Bench_2',-6.9,-10.1,0.05)
prop((crate,0),'Crate_1',7.6,-10.0,0.2); prop((crate,1),'Crate_2',6.55,-9.75,-0.3); prop((barrel,0),'Barrel_1',7.85,-11.15); prop((barrel,1),'Boom_1',-7.8,-11.6); prop((barrel,1),'Boom_2',6.9,-22.6)
prop((barrel,1),'Boom_3',1.42,-5.1); prop((crate,1),'Crate_3',-1.38,-1.55,0.12)
# двор
prop((crate,2),'Crate_4',7.4,0.75,0.05); prop((crate,0),'Crate_5',8.65,0.85,-0.2); prop((crate,1),'Crate_6',8.1,1.95,0.5); prop((barrel,0),'Barrel_2',-8.9,0.75); prop((barrel,0),'Barrel_3',-7.95,0.65); prop((barrel,0),'Barrel_4',-9.2,1.65)
prop((barrel,1),'Boom_4',4.9,6.1); prop((barrel,1),'Boom_5',-3.9,2.0)
prop((table,1),'Table_yard',6.6,8.6,0.25); prop((stool,0),'Chair_1',5.5,8.2); prop((stool,0),'Chair_2',7.4,9.7); prop((stool,0),'Chair_3',7.8,7.9)
prop((rack,0),'Rack_2',-9.55,6.3,W2); prop((dummy,0),'Dummy_1',-7.6,9.6,0.5); prop((sack,0),'Sack_1',9.1,2.9,0.4); prop((sack,1),'Sack_2',9.35,3.45,1.4)
# у костра
prop((sack,1),'Sack_3',-5.0,16.6,0.8); prop((crate,1),'Crate_7',5.6,15.0,0.35); prop((barrel,0),'Barrel_5',6.6,15.0)

# ================================================================ то, что не ломается: колодец, телега, палатка, жаровни, костёр
st=Batch('Stuff'); STONES=[]
def ring_wall(bt,x,z,r,rows,h,n,th):
    for k in range(rows):
        for i in range(n):
            a=(i+0.5*(k%2))/n*2*math.pi; bt.add(box(2*math.pi*r/n*1.0,h*0.96,th,0.045,0.015),stone(x,z,0.22),0.05,None,place(x+math.sin(a)*r,h*(k+0.5),z+math.cos(a)*r,a))
WELL=(-5.4,7.6); ring_wall(st,*WELL,0.86,2,0.40,11,0.34); st.add(lathe([(0.75,0.40),(0.75,0.42)],11),hexc('#1b2a35'),0.02,None,place(WELL[0],0,WELL[1]))
for s in(-1,1): st.add(box(0.12,1.35,0.12,0.02,0.01),DARKWOOD,0.05,None,place(WELL[0]+s*0.92,0.68,WELL[1]))
st.add(box(2.05,0.11,0.11,0.02,0.01),PLANK[1],0.05,None,place(WELL[0],1.32,WELL[1])); st.add(lathe([(0.10,0.96),(0.13,1.16)],8),PLANK[0],0.05,None,place(WELL[0]+0.15,0,WELL[1]+0.05)); st.add(box(0.02,0.2,0.02,0,0),BONE,0.02,None,place(WELL[0]+0.15,1.24,WELL[1]+0.05))
def brazier(bt,name,x,z):
    for k in range(3):
        a=k*2*math.pi/3+0.4; bt.add(box(0.05,1.0,0.05,0,0),IRON,0.03,None,place(x+math.sin(a)*0.2,0.48,z+math.cos(a)*0.2,0)@Matrix.Rotation(0.18,4,Vector((math.cos(a),math.sin(a),0))))
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=10,radius1=0.17,radius2=0.36,depth=0.24); bt.add(bm,IRON,0.05,None,place(x,1.02,z)); bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=10,radius1=0.33,radius2=0.15,depth=0.18); bt.add(bm,mix(IRON,(0,0,0),0.4),0.05,None,place(x,1.03,z))
    for k in range(9): bt.add(rock(U(0.05,0.09)),hexc('#1d1512'),0.1,None,place(x+U(-0.2,0.2),1.08+U(0,0.05),z+U(-0.2,0.2)))
    mark(name,x,z,1.12)
brazier(st,'Fire_yard_1',-3.4,11.9); brazier(st,'Fire_yard_2',3.4,11.9)
brazier(st,'Fire_door_1',-3.35,0.62); brazier(st,'Fire_door_2',3.35,0.62)
brazier(st,'Fire_hall_1',-3.0,-23.2); brazier(st,'Fire_hall_2',3.0,-23.2); brazier(st,'Fire_hall_4',7.75,-16.6)
# факелы в коридоре
for s,z in((-1,-3.0),(1,-6.9)):
    x=s*(CX-0.02); st.add(box(0.10,0.10,0.10,0.01,0),IRON,0.04,None,place(x,1.55,z)); st.add(box(0.07,0.46,0.07,0.01,0),DARKWOOD,0.05,None,place(x-s*0.10,1.66,z,0,0,-s*0.35)); st.add(lathe([(0.05,0),(0.085,0.10)],7),IRON,0.05,None,place(x-s*0.19,1.84,z)); mark('Fire_torch_%d'%(1 if s<0 else 2),x-s*0.19,z,1.92)
# очаг в западной стене зала
hx,hz=-HX+0.28,-16.0
for q in(-1,1): pier(st,hx,hz+q*1.0,0,1.35,0.60,0.0,0.42)
st.add(box(0.80,0.26,2.65,0.05,0.015),SLATE[1],0.04,None,place(hx+0.05,1.46,hz)); st.add(box(0.10,1.30,1.7,0,0),hexc('#15110f'),0.0,None,place(-HX+0.03,0.65,hz)); st.add(box(0.95,0.10,2.1,0.03,0.01),SLATE[0],0.04,None,place(hx+0.15,0.04,hz))
for k in range(4): st.add(lathe([(0.075,-0.42),(0.07,0.42)],6),mix(DARKWOOD,(0,0,0),0.4),0.06,None,place(hx+0.02+U(-0.08,0.08),0.17+0.09*(k//2),hz+U(-0.12,0.12))@Matrix.Rotation(W2,4,'X')@Matrix.Rotation(U(-0.5,0.5),4,'Y'))
mark('Fire_hearth',hx+0.10,hz,0.26)
# костёр у ворот: камни, поленья, брёвна вместо скамеек, палатка
FX,FZ=-2.7,18.3
for k in range(11): a=k/11*2*math.pi+U(-0.1,0.1); st.add(rock(U(0.13,0.19)),stone(FX,FZ,0.0),0.08,None,place(FX+math.sin(a)*0.62,0.05,FZ+math.cos(a)*0.62,U(0,6)))
for k in range(6): a=k/6*2*math.pi+0.3; st.add(lathe([(0.065,0.0),(0.05,0.62)],6),mix(DARKWOOD,(0,0,0),0.35),0.08,None,place(FX+math.sin(a)*0.34,0.02,FZ+math.cos(a)*0.34,a)@Matrix.Rotation(0.75,4,'X'))
mark('Fire_camp',FX,FZ,0.16)
def log(x,z,l,r,ry): st.add(lathe([(r,-l/2),(r*0.93,l/2)],8),mix(WOOD,PLANK[2],0.4),0.07,None,place(x,r*0.8,z,ry)@Matrix.Rotation(W2,4,'Y'))
log(-4.6,18.9,1.7,0.22,1.25); log(-2.3,20.2,1.8,0.21,0.10)
def tent(x,z,ry,L=2.5,W=2.0,H=1.45):
    M=place(x,0,z,ry); bm=bmesh.new(); n=5; m=4
    for s in(-1,1):
        G=[[bm.verts.new(B(s*W/2*(1-t/m)+s*0.05*math.sin(t/m*math.pi)*-1.6+U(-0.015,0.015),H*t/m,-L/2+L*i/n)) for t in range(m+1)] for i in range(n+1)]
        for i in range(n):
            for t in range(m): bm.faces.new((G[i][t],G[i+1][t],G[i+1][t+1],G[i][t+1]) if s<0 else (G[i][t],G[i][t+1],G[i+1][t+1],G[i+1][t]))
    bmesh.ops.solidify(bm,geom=list(bm.faces),thickness=0.03); st.add(bm,CLOTH,0.05,None,M)
    st.add(prism([(-W/2+0.08,-L/2+0.05),(W/2-0.08,-L/2+0.05),(W/2-0.08,L/2-0.05),(-W/2+0.08,L/2-0.05)],-0.05,0.02,0),mix(CLOTH,DIRT,0.55),0.04,None,M)
    st.add(box(0.62,0.12,1.7,0.05,0.02),hexc('#5a4a5c'),0.05,None,M@P(-0.25,0.09,0)); bm=bmesh.new(); v=[bm.verts.new(B(*p)) for p in((-W/2,0,-L/2+0.04),(W/2,0,-L/2+0.04),(0,H,-L/2+0.04))]; bm.faces.new(v); st.add(bm,mix(CLOTH,DIRT,0.3),0.03,None,M)
    for q in(-1,1): st.add(box(0.06,H+0.12,0.06,0.01,0.005),DARKWOOD,0.05,None,M@P(0,(H+0.12)/2,q*L/2))
    st.add(box(0.06,0.06,L+0.3,0.01,0.005),DARKWOOD,0.05,None,M@P(0,H+0.03,0))
tent(-7.4,19.0,1.05)
def cart(x,z,ry):
    M=place(x,0,z,ry)
    for i in range(5): st.add(box(0.26,0.06,2.0,0.012,0.008),random.choice(PLANK),0.07,None,M@P((i-2)*0.27,0.58,0))
    for s in(-1,1):
        for y in(0.72,0.92): st.add(box(0.06,0.17,2.0,0.012,0.008),random.choice(PLANK),0.07,None,M@P(s*0.68,y,0))
        bm=lathe([(0.52,-0.05),(0.52,0.05)],10); st.add(bm,DARKWOOD,0.05,None,M@P(s*0.86,0.52,0.1)@Matrix.Rotation(W2,4,'Y')); st.add(lathe([(0.12,-0.09),(0.12,0.09)],8),IRON,0.05,None,M@P(s*0.86,0.52,0.1)@Matrix.Rotation(W2,4,'Y')); st.add(box(0.07,0.07,1.7,0.01,0.005),DARKWOOD,0.05,None,M@P(s*0.45,0.36,1.75,0,0.20))
    for k in range(16): st.add(rock(U(0.20,0.34),1,0.7),mix(hexc('#a08a4a'),hexc('#7d6c3a'),U(0,1)),0.08,None,M@P(U(-0.42,0.42),U(0.72,0.95),U(-0.75,0.75)))
cart(-7.4,12.0,1.45)
st.done()

# ================================================================ знамёна: у каждого своя ткань, она меняет цвет
def cloth(name,x,z,y,wide,long_,ry=0.0,n=6,m=9,tail=0.28):
    """полотнище висит от y вниз; цвет вершин: r 0 поле, 0.5 знак, 1 кайма; g оттенок пополам; b сколько от верха"""
    b=Batch(name); G=[]
    for i in range(m+1):
        t=i/m; row=[]
        for k in range(n+1):
            u=k/n*2-1; dy=-long_*t-(0 if i<m else -tail*(1-abs(u)))
            row.append(b.bm.verts.new(B(u*wide/2,dy,0.035*math.sin(u*4.2+t*2.0)*t+0.02)))
        G.append(row)
    for i in range(m):
        for k in range(n):
            f=b.bm.faces.new((G[i][k],G[i+1][k],G[i+1][k+1],G[i][k+1])); f.smooth=False; f.normal_update()
            u=(k+0.5)/n*2-1; t=(i+0.5)/m; edge=k in(0,n-1) or i==0; d=abs(u)*1.0+abs(t-0.42)*long_/wide*1.55; kind=1.0 if edge else (0.5 if d<0.62 and not d<0.24 else 0.0); s=1+U(-0.05,0.05)
            for l,q in zip(f.loops,(i,i+1,i+1,i)): l[b.col]=(kind,s*0.5,q/m,1)
    o=b.done(); o.location=B(x,y,z); o.rotation_euler=(0,0,ry)
pb=Batch('Poles')
def hang(name,x,z,y,wide,long_,ry=0.0):
    cloth(name,x,z,y,wide,long_,ry); M=place(x,y+0.03,z,ry); pb.add(box(wide+0.30,0.075,0.075,0.015,0.004),PLANK[2],0.05,None,M@P(0,0,0))
    for s in(-1,1): pb.add(rock(0.075),GOLD,0.05,None,M@P(s*(wide/2+0.17),0,0))
hang('Banner_main',0,-23.80,3.45,1.75,2.35); hang('Banner_door_1',-4.35,0.12,3.0,1.0,1.75); hang('Banner_door_2',4.35,0.12,3.0,1.0,1.75); hang('Banner_hall_1',-HX+0.10,-12.4,2.95,1.1,1.8,W2); hang('Banner_hall_2',HX-0.10,-20.6,2.95,1.1,1.8,-W2)
pb.done()
# у ворот снаружи висят на башнях, снимаются вместе с ними
hang_=[('Top_Banner_1',-GATE-0.75),('Top_Banner_2',GATE+0.75)]
for nm,x in hang_: cloth(nm,x,YZ+T/2+0.76,3.7,0.85,1.7)

# ================================================================ камни, трава, деревья вокруг
rb=Batch('Rubble')
def free(x,z):
    """здесь никто не ходит"""
    if z>13.7: return abs(x)>10.6 or z>23.2
    if z>-0.8: return abs(x)>10.8
    if z>-8.2: return abs(x)>2.7
    return abs(x)>9.4 or z<-24.8
def tuft(x,z,y,s):
    bm=bmesh.new()
    for i in range(random.randint(4,7)):
        a=U(0,6.28); w_=0.03*s; h=U(0.16,0.34)*s; dx,dz=math.sin(a),math.cos(a); l=U(0.05,0.16)*s; o=0.05*s
        v=[bm.verts.new(B(dx*o-dz*w_,0,dz*o+dx*w_)),bm.verts.new(B(dx*o+dz*w_,0,dz*o-dx*w_)),bm.verts.new(B(dx*(o+l),h,dz*(o+l)))]; bm.faces.new(v)
    rb.add(bm,random.choice(GRASS),0.1,None,place(x,y,z))
def branch(bm,p,d,l,r,depth):
    q=p+d*l; n=5 if depth>1 else 3; up=d.orthogonal().normalized(); sd=d.cross(up); r2=r*0.62
    a=[bm.verts.new(p+(up*math.cos(k*2*math.pi/n)+sd*math.sin(k*2*math.pi/n))*r) for k in range(n)]; b=[bm.verts.new(q+(up*math.cos(k*2*math.pi/n)+sd*math.sin(k*2*math.pi/n))*r2) for k in range(n)]
    for k in range(n): bm.faces.new((a[k],a[(k+1)%n],b[(k+1)%n],b[k]))
    if depth>0:
        for i in range(2 if depth<3 else 3): branch(bm,q,(d+Vector((U(-1,1),U(-1,1),U(-0.1,0.7)))*0.75).normalized(),l*U(0.6,0.85),r2,depth-1)
# валуны по краю поляны у костра: за них не пройти, и с юга они низкие
for i in range(26):
    t=i/25;
    if t<0.32: x,z=-11.2+U(-0.5,0.5),14.4+t/0.32*8.6
    elif t<0.68: x,z=-10.6+(t-0.32)/0.36*21.2,23.9+U(-0.4,0.5)
    else: x,z=11.2+U(-0.5,0.5),23.0-(t-0.68)/0.32*8.6
    s=U(0.55,0.95) if abs(x)>9.8 else U(0.38,0.62); rb.add(rock(s,2,0.75),stone(x,z,0.32),0.05,None,place(x,gy(x,z)+s*0.22,z,U(0,6)))
    for k in range(3): s2=U(0.14,0.32); rb.add(rock(s2),stone(x,z,0.35),0.05,None,place(x+U(-1,1),gy(x,z)+s2*0.2,z+U(-0.6,0.6),U(0,6)))
for i in range(170):
    x,z=U(-24,24),U(-38,30)
    if not free(x,z): continue
    s=U(0.15,0.75); rb.add(rock(s),stone(x,z,0.35),0.05,None,place(x,gy(x,z)+s*0.15,z,U(0,6)))
for i in range(620):
    x,z=U(-22,22),U(-34,29); in_=not free(x,z)
    if in_ and (z<0.2 or lane(x,z)>0.55 and random.random()<0.86): continue
    if -9.9<x<9.9 and 0<z<13 and abs(x)<2.6: continue
    tuft(x,z,gy(x,z)-0.01 if not in_ else -0.05,U(0.8,1.5))
# трава и обломки вдоль стен двора
for i in range(110):
    s=random.choice((-1,1)); side=random.random()
    x,z=(s*(9.85-abs(random.gauss(0,0.35))),U(0.4,12.8)) if side<0.6 else (U(2.6,9.8)*s,(0.25+abs(random.gauss(0,0.25))) if side<0.8 else 12.8-abs(random.gauss(0,0.25)))
    if random.random()<0.55: tuft(x,z,-0.04,U(0.8,1.4))
    else: s2=U(0.05,0.17); rb.add(rock(s2),stone(x,z,0.2),0.05,None,place(x,s2*0.2-0.02,z,U(0,6)))
for i in range(26):
    s=random.choice((-1,1)); x,z=(s*U(13.5,24),U(-34,20)) if i<16 else (U(-13,13),U(-40,-28))
    if z>8 and abs(x)<17: continue
    bm=bmesh.new(); branch(bm,Vector((0,0,-0.2)),Vector((U(-.15,.15),U(-.15,.15),1)).normalized(),U(1.3,2.0),U(0.16,0.26),3); rb.add(bm,WOOD,0.06,None,place(x,gy(x,z),z))
rb.done()

# ================================================================ места
mark('At_Hero',0.2,17.3,0,math.pi); mark('At_Mage',0,-21.75); mark('At_Banner',0,-22.9); mark('At_Rest',0,-15.9)
for i,(x,z,ry) in enumerate(((-4.4,4.6,0.35),(4.6,3.6,-0.35),(-2.7,-17.4,0.1),(2.7,-17.4,-0.1))): mark('At_A%d'%(i+1),x,z,0,ry)
for i,(x,z,ry) in enumerate(((-2.5,-11.7,0.25),(2.5,-11.7,-0.25),(-2.7,-17.4,0.1),(2.7,-17.4,-0.1))): mark('At_B%d'%(i+1),x,z,0,ry)

# ================================================================ коллайдеры
for s in(-1,1):
    solid(s*GATE,s*(YX+T),YZ,YZ+T); solid(s*(GATE+0.02),s*(GATE+1.48),YZ-0.32,YZ+T+0.32); solid(s*YX,s*(YX+T),-T,YZ+T); solid(s*DOOR,s*(YX+T),-T,0)
    solid(s*CX,s*(CX+T),CZ+T,-T); solid(s*DOOR,s*(HX+T),CZ,CZ+T); solid(s*HX,s*(HX+T),HZ-T,CZ+T)
    solid(s*10.7,s*12.2,YZ+T,24.6); solid(s*(GATE-0.06),s*(GATE+0.10),YZ-2.0,YZ)
solid(-HX-T,HX+T,HZ-T,HZ); solid(-12.0,12.0,23.3,24.8); solid(-HX,-HX+0.62,hz-1.32,hz+1.32,1.9)
solid(-7.4-0.95,-7.4+0.95,19.0-1.35,19.0+1.35,1.6,1.05); solid(-7.4-0.95,-7.4+0.95,12.0-1.05,12.0+1.05,1.6,1.45); solid(-4.6-0.85,-4.6+0.85,18.9-0.2,18.9+0.2,0.7,1.25); solid(-2.3-0.9,-2.3+0.9,20.2-0.2,20.2+0.2,0.7,0.10)
def round_(name,x,z,r,h,seg=12):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=seg,radius1=r,radius2=r,depth=h); coll(name,bm,place(x,h/2,z))
for i,(x,z,r) in enumerate(PILLARS): round_('Pillar%d'%i,x,z,r+0.04,3.4)
round_('Well',WELL[0],WELL[1],1.05,1.6); round_('Camp',FX,FZ,0.62,0.6,9)
for i,(x,z) in enumerate(((-3.4,11.9),(3.4,11.9),(-3.35,0.62),(3.35,0.62),(-3.0,-23.2),(3.0,-23.2),(7.75,-16.6))): round_('Bowl%d'%i,x,z,0.30,1.1,8)
bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=(60,90,1.0),verts=bm.verts); coll('FloorCol',bm,place(0,-0.5,0))
tris=sum(len(p.vertices)-2 for o in bpy.data.objects if o.type=='MESH' for p in o.data.polygons); print('треугольников',tris)
bpy.ops.export_scene.gltf(filepath=sys.argv[1],export_format='GLB',export_yup=True,export_apply=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_materials='EXPORT',export_normals=True,export_texcoords=False)
