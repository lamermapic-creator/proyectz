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
        # El último texel duplica la primera muestra en ambos ejes, incluso en las normales.
        channels[-1] = channels[0]
        channels[:,-1] = channels[:,0]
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
        moss = sat(.52+patch*.21+grit*.16)
        blades = sat((field(54,8)-1.05)*1.6)*sat(field(157)+.63)
        h = .45+.07*moss+.085*blades+.075*grit
        base = [74,76,57]+moss[:,:,None]*[5,10,4]+blades[:,:,None]*[32,27,15]
        rough = .79-.09*moss
    elif i==1:
        # Vetas quebradas con distinta orientación, sin celdas de adoquines.
        ridge = field(13,3)+.38*field(41,2)+.16*field(136)
        fissure = np.exp(-abs(ridge)*13)*sat(.6+field(9))
        h = .52+.048*ridge-.19*fissure+.032*patch+.056*grit
        base = [93,96,94]+patch[:,:,None]*[4,5,4]-fissure[:,:,None]*[23,24,23]
        rough = .68-.09*fissure
    elif i==2:
        pebble = sat((field(196)+.32*grit-1.15)*2)
        h = .44+.027*patch+.16*pebble+.055*grit
        base = [87,81,69]+pebble[:,:,None]*[17,17,16]
        rough = .45+.13*pebble+.034*patch
    else:
        cracks = np.exp(-stone(19,14)/1.8)*sat(field(8)+.4)
        h = .52+.016*patch+.064*grit-.32*cracks
        base = [54,55,54]+patch[:,:,None]*[3,3,2]
        rough = .64+.047*patch
    pack(name,h,base+((h-.5)*42+grit*6+grain*3)[:,:,None],rough+grit*.047,1.32)
