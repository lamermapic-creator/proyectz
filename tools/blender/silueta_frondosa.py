"""Impostor lejano de copa lobulada. No modifica las mallas ni los materiales de los árboles."""
from pathlib import Path
import random,math
from PIL import Image,ImageDraw
rng=random.Random(127)
im=Image.new('RGBA',(512,512))
p=ImageDraw.Draw(im)
p.polygon([(245,512),(250,160),(272,512)],fill='#443e35')
for i in range(24):
    a=i*math.tau/24
    x,y=256+132*math.cos(a),185+104*math.sin(a)
    p.line((254,359,x,y),fill='#443e35',width=6)
    for j in range(70):
        dx=x+rng.gauss(0,32)
        dy=y+rng.gauss(0,27)
        r=rng.uniform(6,24)
        p.ellipse((dx-r,dy-r,dx+r,dy+r),fill=rng.choice(['#434938','#555841','#373f31']))
im.save(Path(__file__).resolve().parents[2]/'texturas/mundo/vegetacion/silueta_frondosa.png')
