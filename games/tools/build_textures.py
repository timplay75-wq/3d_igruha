"""Текстуры для эффектов: бесшовный шум, пятно копоти, мягкая точка. Запуск: python tools/build_textures.py assets/textures"""
import sys
import numpy as np
from PIL import Image
out=sys.argv[1]; N=256; rng=np.random.default_rng(3)
def perlin(n,per):
    g=rng.uniform(0,2*np.pi,(per,per)); gx,gy=np.cos(g),np.sin(g); x=np.arange(n)*per/n; X,Y=np.meshgrid(x,x); xi=X.astype(int);yi=Y.astype(int);xf=X-xi;yf=Y-yi
    f=lambda t:t*t*t*(t*(t*6-15)+10)
    def d(ix,iy,dx,dy): ix%=per;iy%=per; return gx[iy,ix]*dx+gy[iy,ix]*dy
    a=d(xi,yi,xf,yf);b=d(xi+1,yi,xf-1,yf);c=d(xi,yi+1,xf,yf-1);e=d(xi+1,yi+1,xf-1,yf-1); u=f(xf);v=f(yf)
    return (a*(1-u)+b*u)*(1-v)+(c*(1-u)+e*u)*v
def fbm(per,o=5): return sum(perlin(N,per*2**k)*0.5**k for k in range(o))
def cell(n):
    p=rng.uniform(0,N,(n,2)); Y,X=np.mgrid[0:N,0:N]; best=np.full((N,N),1e9)
    for q in p:
        dx=np.abs(X-q[0]);dx=np.minimum(dx,N-dx);dy=np.abs(Y-q[1]);dy=np.minimum(dy,N-dy); best=np.minimum(best,dx*dx+dy*dy)
    return np.sqrt(best)
nz=lambda a:(a-a.min())/(a.max()-a.min())
eq=lambda a:(np.argsort(np.argsort(a.ravel()))/a.size).reshape(a.shape)*0.5+nz(a)*0.5   # ровнее гистограмма
r=eq(fbm(4)); g=1-nz(cell(28)); b=1-np.abs(nz(fbm(6))*2-1); a=eq(fbm(16,3))
Image.fromarray((np.stack([r,g,b,a],-1)*255).astype(np.uint8)).save(out+'/noise.png')
Y,X=np.mgrid[0:N,0:N]; R=np.hypot(X-N/2+.5,Y-N/2+.5)/(N/2)
s=np.clip((1-R)+(r-0.5)*0.55,0,1); al=np.clip(s*2.2-0.35,0,1)**1.2*np.clip((1-R)*5,0,1); k=np.clip(0.03+0.05*g,0,1)
Image.fromarray((np.stack([k*1.1,k,k*0.95,al*0.9],-1)*255).astype(np.uint8)).save(out+'/scorch.png')
print('ok')
