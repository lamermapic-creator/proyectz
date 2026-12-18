"""Blender 4.3.2 en segundo plano. Coordenadas de diseño en studs de Godot."""
from pathlib import Path
from math import sin, cos, tau, copysign
import bpy
import bmesh
from mathutils import Vector, Matrix

base = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.scale_length = .31
materials = {}
for name, rgb, metal, rough in [
    ('Granate', 'a61d19', .42, .24), ('Marfil', 'ffe6b6', .18, .32),
    ('Laton', 'db923c', .68, .33), ('Cromo', 'c7d1d2', .79, .25),
    ('Pavonado', '393f42', .65, .36), ('Goma', '18191a', .03, .74),
    ('Cuero', '573329', 0, .56), ('Hierro', '777e82', .73, .46)]:
    m = materials[name] = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get('Principled BSDF')
    m.diffuse_color = bs.inputs['Base Color'].default_value = [pow(v/255,2.2) for v in bytes.fromhex(rgb)] + [1]
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
red, ivory, brass, silver, steel, rubber, leather, iron = materials
cache = {}

def vec(v):
    return Vector((v[0], -v[2], v[1]))

def group(name):
    global collection
    collection = bpy.data.collections.new(name)
    scene.collection.children.link(collection)

def piece(data, color, fillet=0):
    ob = bpy.data.objects.new(data.name, data)
    collection.objects.link(ob)
    if not data.materials:
        data.materials.append(materials[color])
    if fillet:
        mod = ob.modifiers.new('Bisel', 'BEVEL')
        mod.width, mod.segments, mod.limit_method = fillet, 3 if fillet > .03 else 2, 'ANGLE'
        mod = ob.modifiers.new('Normales', 'WEIGHTED_NORMAL')
        mod.keep_sharp = True
    return ob

def solid(name, p, size, color, bevel=0, sides=0):
    key = name, size, color, sides
    if key not in cache:
        bm = bmesh.new()
        if sides:
            bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=size[0],
                                 radius2=size[0], depth=size[1])
            for f in bm.faces:
                f.smooth = len(f.verts)==4 and sides > 8
        else:
            bmesh.ops.create_cube(bm,size=1)
            bmesh.ops.scale(bm,vec=(size[0],size[2],size[1]),verts=bm.verts[:])
        mesh = cache[key] = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
    ob = piece(cache[key], color, bevel)
    ob.location = vec(p)
    return ob

def rod(a,b,r,c=steel,n=14,name='Tubo',bevel=0):
    u,v = Vector(a),Vector(b)
    ob = solid(name,(u+v)/2,(r,round((u-v).length,6)),c,bevel,n)
    ob.rotation_euler = vec(v-u).to_track_quat('Z','Y').to_euler()
    return ob

def axle(x,y,z,r,w,c,n=32):
    rod((x-w/2,y,z),(x+w/2,y,z),r,c,n,'Torno',.009 if r>.12 else 0)

def bolt(x,y,z):
    axle(x,y,z,.032,.038,silver,6)

def mesh(name, points, faces, c):
    data = bpy.data.meshes.new(name)
    data.from_pydata([vec(p) for p in points],[],faces)
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(data)
    bm.free()
    data.update()
    for f in data.polygons:
        f.use_smooth = True
    return piece(data,c)

def profile(name,sections,c,exp=.72,stripe=False):
    verts,faces = [],[]
    n=32
    def power(x):
        return copysign(abs(x)**exp,x)
    for i,(z,y,w,h) in enumerate(sections):
        for k in range(n):
            a=k*tau/n
            verts.append((w*power(cos(a)),y+h*power(sin(a)),z))
            if i:
                j=(i-1)*n+k
                l=(i-1)*n+(k+1)%n
                faces.append((j,l,l+n,j+n))
    faces.extend([tuple(range(n)),tuple(range(len(verts)-n,len(verts)))])
    ob=mesh(name,verts,faces,c)
    if stripe:
        ob.data.materials.append(materials[ivory])
        ob.data.materials.append(materials[brass])
        for f in list(ob.data.polygons)[:-2]:
            k=f.index%n
            if k in [0,15,31,16]:
                f.material_index=1
            if k in [30,17]:
                f.material_index=2

group('Bastidor')
profile('Deposito',[(-1.65,2.92,.16,.19),(-1.58,2.94,.38,.33),(-1.4,2.95,.54,.43),
    (-1.12,2.94,.59,.47),(-.78,2.9,.58,.46),(-.46,2.83,.51,.41),(-.2,2.71,.4,.32),
    (0,2.57,.31,.21),(.11,2.5,.24,.1)],red,.86,True)
rod((0,3.36,-1.08),(0,3.43,-1.08),.159,steel,32)
rod((0,3.43,-1.08),(0,3.46,-1.08),.135,silver,32)
solid('Cierre',(0,3.46,-1.08),(.04,.022,.14),steel,.009)
profile('Sillin',[(-.16,2.41,.27,.09),(.04,2.34,.36,.115),(.52,2.31,.415,.095),
    (.88,2.34,.42,.105),(1.24,2.44,.412,.12),(1.78,2.5,.357,.12),(2,2.49,.22,.08)],leather,.56)
for i in range(13):
    z=.06+.14*i
    y=2.386+min(.21,max(0,z-.73)*.29)
    solid('Acolchado',(0,y,z),(.74 if i<10 else .66,.108,.137),leather,.048)
profile('Colin',[(.58,2.145,.38,.095),(1.21,2.23,.415,.13),(1.74,2.33,.386,.115),
    (2.05,2.37,.32,.103),(2.52,2.416,.29,.083),(3.1,2.405,.235,.073)],red)
profile('CajaFiltro',[(-.31,2.23,.29,.33),(.09,2.111,.46,.27),(.55,2.1,.45,.245),(.98,2.19,.35,.097)],steel)
for s in [-1,1]:
    for a,b in [((.09,2.93,-1.75),(.32,1.08,-.88)),((.32,1.08,-.88),(.31,1.09,.69)),
                ((.31,1.09,.69),(.3,2.26,1.57)),((.31,1.09,.69),(.32,2.45,-.54)),
                ((.3,2.26,1.57),(.29,2.156,.15)),((.29,2.156,.15),(.09,2.93,-1.75)),((.3,2.26,1.57),(.17,2.35,2.26))]:
        rod((s*a[0],*a[1:]),(s*b[0],*b[1:]),.069)
    solid('Tapa',(s*.43,2.09,.32),(.106,.4,.73),red,.048)
    for j in range(3):
        solid('Branquia',(s*.487,2.18-j*.083,.34),(.02,.046,.38-.07*j),rubber,.009)
    for z in [.053,.596]:
        bolt(s*.486,2.08,z)
    axle(s*.572,2.943,-1.069,.141,.045,brass)
    axle(s*.596,2.943,-1.069,.114,.018,steel)
    for i in range(3):
        solid('Insignia',(s*.609,2.943,-1.126+.056*i),(.012,.116,.029),ivory).rotation_euler.x=-.41
solid('Carter',(0,1.46,-.237),(.81,.814,1.25),iron,.16)
for s in [-1,1]:
    z=-.31 if s>0 else -.181
    for x,r,w,c in [(.4,.374,.153,steel),(.48,.33,.072,iron),(.52,.254,.046,steel),(.546,.109,.031,brass)]:
        axle(s*x,1.46,z,r,w,c)
    for j in range(8):
        bolt(s*.521,1.46+.286*cos(j*tau/8),z+.286*sin(j*tau/8))
    axle(s*.41,1.51,.23,.196,.082,steel)
    axle(s*.46,1.51,.23,.131,.028,silver)
for z,angle in [(-.71,-.31),(-.275,.10)]:
    for i in range(8):
        step=.097 if angle<0 else .063
        pos=(0,1.77+step*i,z+angle*i*step)
        solid('Camisa',pos,(.728,.13,.36),steel,.032).rotation_euler.x=angle
        solid('Aleta',pos,(.858,.04,.448),iron,.017).rotation_euler.x=angle
    solid('Culata',(0,1.77+step*7.5,z+angle*step*7.5),(.844,.164,.424),silver,.053).rotation_euler.x=angle
for s in [-1,1]:
    path=[(.234*s,2.25,-1.03),(.285*s,2.19,-1.27),(.31*s,2.09,-1.32),
          (.345*s,1.21,-1.07),(.358*s,1.01,-.9),(.36*s,.94,-.72),
          (.34*s,.94,.65),(.534,.99,1.06),(.56,1.09,1.35)]
    for a,b in zip(path,path[1:]):
        rod(a,b,.078,brass)
for a,b,r,c in [(1.21,2.789,.174,steel),(1.29,1.35,.186,silver),(2.58,2.68,.186,silver),
                (2.79,2.85,.116,iron),(2.85,2.86,.09,rubber)]:
    rod((.56,1.06+.33*(a-1.21),a),(.56,1.06+.33*(b-1.21),b),r,c,24)
solid('Escudo',(.728,1.328,2.03),(.046,.229,1.14),iron,.021).rotation_euler.x=-.318
for i in range(8):
    z=1.65+.108*i
    solid('Rejilla',(.753,1.328+.33*(z-2.03),z),(.012,.139,.043),rubber).rotation_euler.x=.17

group('Transmision')
for s in [-1,1]:
    solid('Brazo',(s*.305,1.1,1.51),(.137,.184,1.732),steel,.039).rotation_euler.x=.124
    axle(.32*s,1,2.3,.129,.16,iron)
    bolt(.412*s,1,2.3)
for y in [-1,1]:
    rod((-.256,1.2+y*.119,.7),(-.256,1+y*.296,2.3),.036,iron,8)
axle(-.256,1.2,.7,.14,.062,steel)

group('AletaFrontal')
verts,faces=[],[]
for i in range(25):
    for j in range(9):
        a=(i/24-.46)*1.66
        r=1.14-.05*((j-4)/4)**2
        verts.append(((j-4)*.066,1+r*cos(a),-2.3+r*sin(a)))
        k=len(verts)-1
        if i*j:
            faces.append((k-10,k-9,k,k-1))
fender=mesh('ChapaCurvada',verts,faces,red)
fender.modifiers.new('Chapa','SOLIDIFY').thickness=.042
for s in [-1,1]:
    for z in [-2.86,-1.74]:
        rod((s*.256,1.37,-2.2),(s*.224,1.94,z),.036,iron)
    axle(s*.32,1,-2.3,.139,.212,iron)
    bolt(s*.43,1,-2.3)
for z0,name in [(-2.3,'RadiosDel'),(2.3,'RadiosTras')]:
    group(name)
    axle(0,1,z0,.162,.44,steel)
    for s in [-1,1]:
        axle(s*.116,1,z0,.212,.064,iron)
        for j in range(18):
            a=tau*j/18+s*.09
            b=a+.39*(-1)**j
            rod((s*.133,1+.18*cos(a),z0+.18*sin(a)),(s*.055,1+.653*cos(b),z0+.653*sin(b)),.014,silver,6,'Radio')
        r=.291 if z0>0 and s<0 else (.372 if z0>0 else .466)
        axle(s*.208,1,z0,r,.034,iron if z0>0 and s<0 else silver,48)
        axle(s*.223,1,z0,r*.638,.042,steel)
        for j in range(24):
            a=tau*j/24
            axle(s*.208,1+r*.84*cos(a),z0+r*.84*sin(a),.022,.038,steel,8)
            if j%4==0:
                bolt(s*.247,1+r*.51*cos(a),z0+r*.51*sin(a))
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Senda.blend'),compress=True)

# Evaluar los modificadores sin alterar el fuente. Una malla por mecanismo.
bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
bpy.ops.object.select_all(action='DESELECT')
for col in scene.collection.children:
    bm=bmesh.new()
    colors=[]
    for ob in col.objects:
        evaluated=ob.evaluated_get(deps)
        data=evaluated.to_mesh()
        data.transform(ob.matrix_world)
        mapping=[]
        for m in data.materials:
            if m not in colors:
                colors.append(m)
            mapping.append(colors.index(m))
        for face in data.polygons:
            face.material_index=mapping[face.material_index]
        bm.from_mesh(data)
        evaluated.to_mesh_clear()
    data=bpy.data.meshes.new(col.name)
    for m in colors:
        data.materials.append(m)
    bm.to_mesh(data)
    bm.free()
    data.update()
    result=bpy.data.objects.new(col.name,data)
    scene.collection.objects.link(result)
    result.select_set(True)
    print(col.name,len(data.loop_triangles),[m.name for m in colors])
bpy.ops.export_scene.gltf(filepath=str(base.parents[2]/'assets/moto/senda.glb'),
    use_selection=True,export_format='GLB',export_cameras=False,export_animations=False)
