"""Offline, original 3D poison-fluid flipbook for Other Gods.

Uses a position-based particle fluid with collision, viscosity and a delayed
second liquid volume. Renders a temporally coherent glossy surface using
smoothed front depth, optical thickness, normals and directional lighting.
Requires Python with numpy, opencv-python and Pillow; run from any directory.
"""
from pathlib import Path
import math
import numpy as np
import cv2
from PIL import Image

FPS = 48
FRAMES = 44
CELL = 320
COLUMNS = 8
ROWS = math.ceil(FRAMES / COLUMNS)
SPACE = 0.047
H = SPACE * 2.10
PARTICLE_R = SPACE * 1.10
FLOOR = SPACE * 0.52
EXTENT = 2.65
TILT = math.radians(29)
COS, SIN = math.cos(TILT), math.sin(TILT)
RNG = np.random.default_rng(14067)


def ellipsoid(center, radii):
    radii = np.array(radii, dtype=np.float32)
    axes = [np.arange(-r, r + SPACE * 0.1, SPACE, dtype=np.float32) for r in radii]
    local = np.stack(np.meshgrid(*axes, indexing='ij'), -1).reshape(-1, 3)
    local = local[np.sum((local / radii) ** 2, axis=1) < 0.94]
    local += RNG.uniform(-SPACE * 0.11, SPACE * 0.11, local.shape).astype(np.float32)
    return local + np.array(center, np.float32)


def initial_state():
    first = ellipsoid((-0.12, 0.16, 0.57), (0.257, 0.239, 0.284))
    second = ellipsoid((0.16, 0.03, 1.02), (0.111, 0.108, 0.163))
    p = np.concatenate((first, second))
    v = np.empty_like(p)
    v[:len(first)] = (0.54, -0.48, -4.25)
    v[len(first):] = (-0.11, -0.12, -0.16)
    # Give the first glob a gentle non-axisymmetric swirl before impact.
    v[:len(first), 0] += 0.25 * (first[:, 1] - 0.16)
    v[:len(first), 1] -= 0.25 * (first[:, 0] + 0.12)
    return p, v


def accumulation(i, j, data, n):
    if data.ndim == 1:
        return np.bincount(i, data, minlength=n) + np.bincount(j, data, minlength=n)
    return np.stack([np.bincount(i, data[:, k], minlength=n) - np.bincount(j, data[:, k], minlength=n) for k in range(3)], axis=1).astype(np.float32)


def pairs(p):
    x, y, z = p.T
    dist2 = (x[:, None] - x[None, :]) ** 2 + (y[:, None] - y[None, :]) ** 2 + (z[:, None] - z[None, :]) ** 2
    return np.nonzero(np.triu(dist2 < (H * 1.45) ** 2, k=1))


def kernel_rest():
    q = np.arange(-3, 4, dtype=np.float32) * SPACE
    distances = np.stack(np.meshgrid(q, q, q, indexing='ij'), -1)
    r2 = np.sum(distances ** 2, axis=-1)
    return float(np.sum(np.maximum(0, 1-r2/H**2)**3))


REST = kernel_rest()


def constrain_floor(p):
    p[:, 2] = np.maximum(p[:, 2], FLOOR)


def step(p, v, dt):
    old = p.copy()
    v += np.array((0, -2.04, -9.60), dtype=np.float32) * dt
    p = p + v * dt
    constrain_floor(p)
    i, j = pairs(p)
    n = len(p)
    for _ in range(4):
        delta = p[i] - p[j]
        rr = np.sum(delta * delta, axis=1) / H**2
        q = np.maximum(0, 1 - rr)
        w = q**3
        density = 1 + accumulation(i, j, w, n)
        c = np.maximum(density / REST - 1, -0.045)
        grad = (-6.0 / (H**2 * REST)) * (q*q)[:,None] * delta
        grad_total = accumulation(i, j, grad, n)
        grad_sq = np.sum(grad * grad, axis=1)
        denom = accumulation(i, j, grad_sq, n) + np.sum(grad_total**2, axis=1) + 35.0
        lam = -c / denom
        # A mild tensile correction keeps the liquid from collapsing into clumps.
        pressure = -0.00055 * (w / 0.78)**4
        change = accumulation(i, j, (lam[i] + lam[j] + pressure)[:,None] * grad, n)
        length = np.linalg.norm(change, axis=1)
        change *= np.minimum(1, (SPACE*0.47) / np.maximum(length, 1e-6))[:,None]
        p += change
        constrain_floor(p)
    v = (p-old) / dt
    delta = p[i] - p[j]
    q = np.maximum(0, 1 - np.sum(delta*delta, axis=1)/H**2)
    weight = q*q*q
    # XSPH viscosity: neighbouring volumes exchange velocity, so tendrils pull
    # and break rather than exploding into independent, dry particles.
    visc = accumulation(i, j, weight[:,None]*(v[j]-v[i]), n)
    v += 0.16 * visc / np.maximum(1, accumulation(i,j,weight,n))[:,None]
    contact = p[:,2] <= FLOOR + 0.001
    v[contact, :2] *= 0.970
    v[contact, 2] = np.maximum(v[contact, 2], 0)
    # The simulation is bounded only well outside the cropped effect.
    v = np.clip(v, -9.0, 9.0)
    return p, v


def project(p, res):
    scale = res / EXTENT
    sx = (p[:,0] * scale + res * 0.5)
    sy = (-(p[:,1]*COS+p[:,2]*SIN) * scale + res * 0.44)
    depth = p[:,2]*COS-p[:,1]*SIN
    return sx, sy, depth


def surface_fields(p, res):
    sx, sy, depth = project(p, res)
    pixels = res / EXTENT
    rp = PARTICLE_R * pixels
    density = np.zeros((res,res), np.float32)
    depth_top = np.full((res,res), -5.0, np.float32)
    thickness = np.zeros((res,res), np.float32)
    shadow = np.zeros((res,res), np.float32)
    pad = int(math.ceil(rp)) + 1
    for k in range(len(p)):
        x,y = sx[k], sy[k]
        x0,x1 = max(0,int(x)-pad), min(res,int(x)+pad+1)
        y0,y1 = max(0,int(y)-pad), min(res,int(y)+pad+1)
        if x1<=x0 or y1<=y0: continue
        yy,xx=np.ogrid[y0:y1,x0:x1]
        rr = ((xx-x)**2+(yy-y)**2)/(rp*rp)
        q=np.maximum(0,1-rr).astype(np.float32)
        cap=np.sqrt(q, dtype=np.float32)
        density[y0:y1,x0:x1]+=q*q
        thickness[y0:y1,x0:x1]+=2*PARTICLE_R*cap
        d = np.where(rr < 1, depth[k]+PARTICLE_R*cap, -5.0)
        np.maximum(depth_top[y0:y1,x0:x1],d,out=depth_top[y0:y1,x0:x1])
    # Screen-space fluid reconstruction: remove particle scalloping without
    # smoothing away the large moving sheets or the detached drops.
    sigma = max(1.0, res/320 * 1.85)
    weight = (depth_top>-4).astype(np.float32)
    masked = np.where(weight>0,depth_top,0).astype(np.float32)
    smooth = cv2.GaussianBlur(masked,(0,0),sigma) / np.maximum(cv2.GaussianBlur(weight,(0,0),sigma),1e-5)
    field = cv2.GaussianBlur(density,(0,0),sigma*0.75)
    thick = cv2.GaussianBlur(thickness,(0,0),sigma)
    # Soft contact shadow at the actual projected board plane, attenuated for
    # airborne drops. Kept separate from the glossy fluid itself.
    g=p.copy(); g[:,2]=0
    gx,gy,_=project(g,res)
    for k in range(len(p)):
        x,y= gx[k]+res*.010, gy[k]+res*.010
        r=rp*1.4; s=int(math.ceil(r))+1
        x0,x1=max(0,int(x)-s),min(res,int(x)+s+1)
        y0,y1=max(0,int(y)-s),min(res,int(y)+s+1)
        if x1<=x0 or y1<=y0:continue
        yy,xx=np.ogrid[y0:y1,x0:x1]
        q=np.maximum(0,1-((xx-x)**2+(yy-y)**2)/r**2)
        shadow[y0:y1,x0:x1]+= (q*q*math.exp(-3.2*p[k,2])).astype(np.float32)
    shadow=cv2.GaussianBlur(shadow,(0,0),sigma*3.0)
    return smooth, field, thick, shadow


def smoothstep(a,b,x):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-6)


def srgb(x):
    x=np.clip(x,0,1)
    return np.where(x<=0.0031308,12.92*x,1.055*x**(1/2.4)-0.055)


def shade(p):
    res=CELL*2
    d, density, thick, shadow=surface_fields(p,res)
    coverage=smoothstep(0.13,0.33,density)
    # Add a smooth rounded rim to the front surface before deriving normals.
    d = d + 0.018*smoothstep(0.13,0.9,density)
    gy,gx=np.gradient(d,EXTENT/res,EXTENT/res)
    normal=unit(np.stack((-gx,gy,np.ones_like(d)),axis=-1))
    depth=1-np.exp(-2.5*thick)
    # Very thick green liquid: deep emerald interior, more yellow-green light
    # passing through the thin curling edges. Highlights remain white-green.
    dark=np.array((0.008,0.075,0.010),np.float32)
    thin=np.array((0.024,0.25,0.025),np.float32)
    base=thin[None,None,:]*(1-depth[...,None])+dark[None,None,:]*depth[...,None]
    key=unit(np.array((-0.47,0.52,0.84),np.float32))
    fill=unit(np.array((0.64,-0.06,0.77),np.float32))
    back=unit(np.array((0.37,0.84,0.27),np.float32))
    eye=np.array((0,0,1),np.float32)
    def dot(v):return np.clip(np.sum(normal*v,axis=-1),0,1)
    direct=.65+1.25*dot(key)+.27*dot(fill)
    color=base*direct[...,None]
    # Wet dielectric reflections: a broad softbox, sharp bright reflection
    # and a narrow backlight travelling over the simulated surface normals.
    spec=0.32*dot(unit(key+eye))**22 + 0.56*dot(unit(key+eye))**85
    spec_fill=0.16*dot(unit(fill+eye))**48
    spec_rim=0.32*dot(unit(back+eye))**62
    color+=spec[...,None]*np.array((0.82,0.94,0.63),np.float32)
    color+=spec_fill[...,None]*np.array((0.62,0.79,1.0),np.float32)
    color+=spec_rim[...,None]*np.array((0.55,0.91,0.34),np.float32)
    fresnel=(1-np.clip(normal[...,2],0,1))**3
    color+=fresnel[...,None]*np.array((0.028,0.088,0.018),np.float32)
    # Silhouette shading and very mild self-absorption, not a drawn outline.
    color*= (0.83+0.17*smoothstep(0.15,0.65,density))[...,None]
    body_alpha=coverage*(0.78+0.20*smoothstep(0.02,0.16,thick))
    shadow_alpha=(1-np.exp(-0.45*shadow))*0.31*(1-body_alpha)
    alpha=body_alpha+shadow_alpha
    rgb=(srgb(color)*body_alpha[...,None]+np.array((0.032,0.058,0.023))*shadow_alpha[...,None])/np.maximum(alpha[...,None],1e-6)
    # Downsample premultiplied components to avoid dark transparent fringes.
    premul=cv2.resize((rgb*alpha[...,None]).astype(np.float32),(CELL,CELL),interpolation=cv2.INTER_AREA)
    alpha=cv2.resize(alpha.astype(np.float32),(CELL,CELL),interpolation=cv2.INTER_AREA)
    rgb=premul/np.maximum(alpha[...,None],1e-6)
    return np.clip(np.dstack((rgb,alpha))*255+0.5,0,255).astype(np.uint8)


def main():
    p,v=initial_state()
    print(f'Fluid particles: {len(p)}, density reference {REST:.3f}',flush=True)
    atlas=Image.new('RGBA',(CELL*COLUMNS,CELL*ROWS),(0,0,0,0))
    for frame in range(FRAMES):
        if frame:
            for _ in range(4):p,v=step(p,v,1/(FPS*4))
        if not np.all(np.isfinite(p)):raise RuntimeError('Non-finite liquid simulation')
        pixels=shade(p)
        atlas.paste(Image.fromarray(pixels),((frame%COLUMNS)*CELL,(frame//COLUMNS)*CELL))
        occupied=(pixels[...,3]>30)
        if frame%4==0 or frame==FRAMES-1:
            ys,xs=np.where(occupied)
            print(f'Frame {frame+1}/{FRAMES}: surface {occupied.sum()} px, bbox {xs.min()},{ys.min()},{xs.max()},{ys.max()}',flush=True)
    path=Path(__file__).with_name('verdant_venom_flipbook.png')
    atlas.save(path,optimize=False,compress_level=6)
    print(path,flush=True)

if __name__=='__main__':main()