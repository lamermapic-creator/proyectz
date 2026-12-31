"""Python 3 con NumPy, SciPy y Pillow. Síntesis toroidal a escala de suelo."""
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from scipy.spatial import cKDTree
from PIL import Image

out = Path(__file__).resolve().parents[2]/'texturas/mundo/pbr'
out.mkdir(exist_ok=True)
rng = np.random.default_rng(701)
n = 1024
y,x = np.mgrid[:n,:n].astype('f')

def field(k, ratio=1):
    a = rng.standard_normal((k,k*ratio)).astype('f')
    return map_coordinates(a,(y*k/n,x*k*ratio/n),order=3,mode='grid-wrap')

def stone(count, warp):
    p = np.stack((x+warp*field(8)+2*field(66),y+warp*field(9)+2*field(77)),axis=2)%n
    d = cKDTree(rng.random((count,2))*n,boxsize=n).query(p,2)[0]
    return d[:,:,1]-d[:,:,0]

def sat(v):
    return np.clip(v,0,1)

def pack(name,relief,rgb,rough,depth):
    def save(channels,suffix):
        Image.fromarray(np.rint(sat(channels)*255).astype('u1')).save(out/(name+'_'+suffix+'.png'))
    h = sat(relief)
    def grad(axis):
        return (np.roll(h,1,axis)-np.roll(h,-1,axis))*depth
    dx,dy = grad(1),-grad(0)
    length = np.sqrt(1+dx*dx+dy*dy)
    ao = .5+.5*sat(1+2*(h-gaussian_filter(h,4,mode='wrap')))
    normal = np.stack([dx,dy,np.ones_like(h)],2)*(ao/length)[:,:,None]
    save(np.dstack([rgb/255,h]),'albedo_height')
    save(np.dstack([normal*.5+.5,sat(rough)]),'normal_roughness')

for i,name in enumerate(['pasto_musgo','roca_acantilado','barro_costa','tierra_asfalto_roto']):
    grain = rng.standard_normal((n,n)).astype('f')
    patch = field(5)*.55+field(17)*.28+field(54)*.17
    grit = field(126)*.5+field(300)*.35+grain*.23
    if i==0:
        moss = sat(.52+patch*.8+grit*.22)
        blades = sat((field(47,8)-1.18)*1.8)*sat(field(92)+.7)
        h = .34+.24*moss+.16*blades+.12*grit
        base = [83,65,49]+moss[:,:,None]*[7,36,13]+blades[:,:,None]*[51,44,24]
        rough = .73-.18*moss
    elif i==1:
        split = stone(53,22)
        fissure = np.exp(-split/4)
        h = .35+.33*sat(split/54)-.22*fissure+.095*patch+.06*grit
        base = [101,103,102]+sat(patch-.1)[:,:,None]*[-12,-4,-31]
        rough = .51-.15*fissure
    elif i==2:
        pebble = sat((field(106)+.32*grit-1)*2)*sat(patch+.7)
        h = .35+.11*patch+.35*pebble+.06*grit
        base = [96,84,70]+pebble[:,:,None]*[32,34,33]
        rough = .32+.26*pebble+.09*patch
    else:
        cracks = np.exp(-stone(32,18)/2)*sat(field(5)+.56)
        h = .52+.07*patch+.13*grit-.37*cracks
        base = [66,65,61]+sat(patch-.23)[:,:,None]*[40,30,18]
        rough = .61+.13*patch
    pack(name,h,base+((h-.5)*91+grit*9+grain*4)[:,:,None],rough+grit*.095,2.1)
