"""Empaquetar las descargas JPG 1K de Poly Haven. Véase docs/creditos_assets.md."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

src = Path(sys.argv[1])
dst = Path(__file__).resolve().parents[2]/"texturas/mundo/pbr"
pares = [
    ("roof_tiles_14","teja_pizarra",[60,61,62],15),
    ("rusty_corrugated_iron","chapa_oxidada",[90,72,60],24),
    ("withered_grass","pasto_musgo",[79,83,62],11),
    ("brown_mud_02","lodo_pantano",[69,60,50],12),
    ("gravelly_sand","barro_costa",[89,83,73],14),
    ("dark_rock_02","roca_acantilado",[90,93,92],17),
    ("aerial_asphalt_01","tierra_asfalto_roto",[54,56,55],9),
    ("wet_mossy_concrete_wall","hormigon_humedo",[116,114,108],20),
    ("brick_wall_003","ladrillo_viejo",[108,82,68],22),
]
for nombre, destino, tono, contraste in pares:
    if len(sys.argv)>2 and nombre not in sys.argv[2:]:
        continue
    def leer(canal, modo='L'):
        im = Image.open(src/(nombre+'_'+canal+'.jpg'))
        assert im.size == (1024,1024)
        return np.asarray(im.convert(modo),dtype=np.float32)/255
    def guardar(canales, sufijo):
        a = np.rint(np.clip(canales,0,1)*255).astype('uint8')
        a[0] = a[-1] = (a[0].astype(int)+a[-1])//2
        a[:,0] = a[:,-1] = (a[:,0].astype(int)+a[:,-1])//2
        Image.fromarray(a).save(dst/(destino+'_'+sufijo+'.png'))
    color = leer("Diffuse","RGB")
    gris = color.mean(axis=2)
    detalle = gris-.82*gaussian_filter(gris,34,mode='wrap')-.18*gris.mean()
    valor = np.clip(detalle/max(.025,detalle.std()),-3,3)
    rgb = (tono+contraste*valor[:,:,None])/255+.17*(color-gris[:,:,None])
    altura = leer("Displacement")
    altura = .5+.09*np.clip((altura-altura.mean())/max(.01,altura.std()),-3,3)
    normal = leer("nor_gl","RGB")*2-1
    normal[:,:,:2] *= .69
    normal /= np.maximum(.001,np.linalg.norm(normal,axis=2,keepdims=True))
    rugoso = leer("Rough")
    rugoso = np.clip((.69 if destino!='lodo_pantano' else .56)+.53*(rugoso-rugoso.mean()),.42,.94)
    guardar(np.dstack((rgb,altura)),'albedo_height')
    guardar(np.dstack((normal*.5+.5,rugoso)),'normal_roughness')
