"""Blender 4.3.2 en segundo plano. Coordenadas de diseño en studs de Godot."""
from pathlib import Path
from math import sin, cos, tau
import bpy
import bmesh
from mathutils import Vector

base = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.scale_length = .31
materials = {}
for name, rgb, metal, rough in [
    ('Petroleo', '146475', .42, .24), ('Marfil', 'ffe6b6', .18, .32),
    ('Ambar', 'ff9a19', .29, .33), ('Cromo', 'c7d1d2', .79, .25),
    ('Pavonado', '393f42', .65, .36), ('Goma', '18191a', 0, .74),
    ('Cuero', '352e2b', 0, .56), ('Hierro', '777e82', .73, .46)]:
    m = materials[name] = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get('Principled BSDF')
    m.diffuse_color = bs.inputs['Base Color'].default_value = [pow(v/255,2.2) for v in bytes.fromhex(rgb)] + [1]
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    family = {
        'Cromo': 'acero', 'Pavonado': 'acero', 'Hierro': 'acero',
        'Goma': 'goma', 'Cuero': 'cuero',
    }.get(name, 'pintura')
    tree = m.node_tree
    for suffix, key, space in [
        ('base', name, 'sRGB'), ('rough', name, 'Non-Color'),
        ('normal', family, 'Non-Color'),
    ]:
        texture = tree.nodes.new('ShaderNodeTexImage')
        texture.image = bpy.data.images.load(
            str(base / 'texturas' / f'faro_{key}_{suffix}.png'), check_existing=True)
        texture.image.colorspace_settings.name = space
        if not texture.image.packed_file:
            texture.image.pack()
        if suffix == 'normal':
            normal = tree.nodes.new('ShaderNodeNormalMap')
            normal.inputs['Strength'].default_value = .65
            tree.links.new(texture.outputs['Color'], normal.inputs['Color'])
            tree.links.new(normal.outputs['Normal'], bs.inputs['Normal'])
        else:
            tree.links.new(texture.outputs['Color'], bs.inputs[
                'Base Color' if suffix == 'base' else 'Roughness'])
azul, ivory, ambar, silver, steel, rubber, leather, iron = materials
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
    bmesh.ops.triangulate(bm, faces=[face for face in bm.faces if len(face.verts) > 4])
    bm.to_mesh(data)
    bm.free()
    data.update()
    return piece(data,c)

def carena(name,sections,c):
    """Secciones transversales con hombro, quilla y superficies planas."""
    pts,faces=[],[]
    for i,(z,y,w,h) in enumerate(sections):
        for j,(u,v) in enumerate([(-.72,1),(.72,1),(1,.49),(1,-.48),(.64,-1),(-.64,-1),(-1,-.48),(-1,.49)]):
            pts.append((w*u,y+h*v,z))
            if i:
                k=(i-1)*8+j
                l=(i-1)*8+(j+1)%8
                faces.append((k,l,l+8,k+8))
    faces.extend([tuple(range(8)),tuple(range(len(pts)-8,len(pts)))])
    mesh(name,pts,faces,c)

def panel(name,x,depth,yz,c):
    """Troquel de una chapa lateral. Las dos caras tienen normales exteriores."""
    n=len(yz)
    pts=[(x+dx,y,z) for dx in (-depth/2,depth/2) for y,z in yz]
    faces=[tuple(range(n)),tuple(range(n,n*2))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    mesh(name,pts,faces,c)

group('Bastidor')
carena('Deposito', [(-1.68,2.81,.30,.28),(-1.42,2.89,.55,.45),(-.84,2.87,.59,.47),
                    (-.34,2.72,.43,.33),(.08,2.43,.31,.18)],azul)
solid('Consola',(0,3.34,-1.12),(.39,.05,.59),rubber,.018)
rod((0,3.36,-1.1),(0,3.41,-1.1),.145,iron,8)
solid('Pasador',(0,3.42,-1.1),(.15,.022,.053),silver)
carena('BaseAsiento',[(-.22,2.22,.31,.15),(.72,2.14,.395,.12),(1.5,2.31,.39,.14),
                      (2.55,2.40,.36,.13),(3.09,2.43,.30,.08)],azul)
carena('Sillin',[(-.23,2.46,.27,.12),(.12,2.32,.34,.095),(.77,2.305,.39,.095),
                  (1.28,2.46,.4,.12),(1.95,2.54,.34,.115),(2.12,2.54,.28,.07)],leather)
for i in range(6):
    solid('Costura',(0,2.401,i*.105+.18),(.56,.009,.014),rubber)
solid('CajaFiltro',(0,2.0,.38),(.67,.48,.96),rubber,.03)
solid('Monocilindro',(0,1.97,-.59),(.65,.93,.66),steel,.035)
for i in range(8):
    solid('Disipador',(0,1.82+.083*i,-.62),(.811,.034,.72),iron,.009)
solid('Culata',(0,2.47,-.62),(.835,.16,.71),silver,.021)
solid('Radiador',(0,2.04,-1.19),(.96,.89,.19),rubber,.023)
for i in range(9):
    solid('Lamas',(0,1.7+.082*i,-1.29),(.88,.028,.055),iron)
solid('Carter',(0,1.48,-.2),(.74,.68,1.19),steel,.052)
carena('Cubrecárter',[(-1.18,1.32,.39,.048),(-.87,.92,.49,.09),(.48,.94,.39,.085)],iron)
for s in (-1,1):
    # Doble cuna, subchasis triangulado y defensa lateral en torno al radiador.
    for a,b in [((.12,2.91,-1.72),(.31,2.21,.32)),((.12,2.91,-1.72),(.36,1.02,-.82)),
                ((.36,1.02,-.82),(.36,1.09,.69)),((.36,1.09,.69),(.33,2.2,.23)),
                ((.36,1.09,.69),(.35,2.34,1.68)),((.33,2.2,.23),(.35,2.34,1.68)),
                ((.35,2.34,1.68),(.25,2.4,2.95))]:
        rod((s*a[0],*a[1:]),(s*b[0],*b[1:]),.067,steel,8,'Cuna')
    for a,b in [((.38,1.1,-.79),(.61,1.54,-1.12)),((.61,1.54,-1.12),(.61,2.24,-1.36)),
                ((.61,2.24,-1.36),(.50,2.28,-.71))]:
        rod((s*a[0],*a[1:]),(s*b[0],*b[1:]),.041,iron,8,'Defensa')
    panel('Quilla',s*.493,.085,[(3.01,-1.61),(3.04,-.7),(2.69,-.24),(2.41,-.48),(2.15,-1.27)],azul)
    panel('Dorsal',s*.554,.115,[(3.15,-1.51),(3.12,-.86),(2.81,-.48),(2.59,-.86),(2.53,-1.5)],azul)
    panel('Horizonte',s*.618,.018,[(3.07,-1.5),(3.05,-.86),(2.86,-.61),(2.82,-1.5)],ivory)
    panel('Flecha',s*.62,.016,[(2.775,-1.50),(2.813,-.66),(2.675,-.87),(2.60,-1.50)],ambar)
    for i in range(3):
        z=-1.38+i*.12
        panel('Marca',s*.631,.012,[(3.035,z),(3.035,z+.07),(2.86,z+.14),(2.86,z+.07)],azul)
    panel('BajoAsiento',s*.4,.082,[(2.25,.03),(2.24,.77),(2.4,1.51),(1.84,.76),(1.77,.12)],ivory)
    for i in range(4):
        z=.18+.116*i
        panel('Respiradero',s*.45,.023,[(2.14,z),(2.14,z+.063),(1.94,z+.15),(1.94,z+.085)],steel)
    for x,r,w,c in [(.39,.353,.13,iron),(.471,.29,.04,steel),(.499,.19,.025,iron),(.52,.087,.018,ambar)]:
        axle(s*x,1.48,-.32,r,w,c,12)
    for i in range(6):
        bolt(s*.469,1.48+.319*cos(i*tau/6),-.32+.319*sin(i*tau/6))
    axle(s*.395,1.44,.19,.18,.145,iron,10)
    # Parrilla con sujeciones y dos cofres rígidos bajos.
    solid('Parrilla',(s*.335,2.594,2.52),(.058,.076,.97),steel,.012)
    solid('Maleta',(s*.557,2.198,2.396),(.43,.70,1.034),azul,.045)
    solid('Tapa',(s*.557,2.536,2.396),(.446,.106,1.05),steel,.017)
    for z in (2.05,2.74):
        solid('Cincha',(s*.558,2.203,z),(.459,.79,.077),rubber,.018)
        solid('Cierre',(s*.797,2.39,z),(.043,.136,.103),silver,.009)
    solid('Reflectante',(s*.559,2.353,2.917),(.33,.097,.022),ambar)
    solid('Franja',(s*.775,2.15,2.39),(.016,.166,.59),ivory)
for i in range(5):
    solid('Travesaño',(0,2.587,2.135+.19*i),(.671,.061,.068),iron,.009)
linea=[(.31,2.3,-1.02),(.439,2.12,-1.182),(.45,1.17,-.88),(.37,1.044,.42),(.57,1.134,1.31)]
for a,b in zip(linea,linea[1:]):
    rod(a,b,.09,iron,10,'Colector')
rod(linea[-1],(.57,1.576,2.79),.165,steel,8,'Silenciador')
rod((.57,1.568,2.76),(.57,1.614,2.94),.109,silver,8)
rod((.57,1.60,2.92),(.57,1.616,2.951),.082,rubber,8)
panel('Protector',.73,.043,[(1.12,1.46),(1.46,2.63),(1.64,2.68),(1.32,1.51)],silver)

group('Transmision')
for s in (-1,1):
    panel('Basculante',.321*s,.15,[(1.32,.66),(1.24,1.73),(1.08,2.43),(.906,2.43),(1.016,.66)],steel)
    panel('Tensor',.406*s,.025,[(1.12,2.01),(1.08,2.41),(.95,2.41),(.98,2.01)],iron)
    axle(.32*s,1,2.3,.099,.225,silver,8)
    bolt(.44*s,1,2.3)
    rod((s*.318,1.13,1.94),(s*.36,1.15,1.95),.084,iron,8)
for sign in (-1,1):
    rod((-.241,1.2+sign*.139,.7),(-.241,1+sign*.282,2.3),.035,iron,6,'Cadena')
axle(-.241,1.2,.7,.14,.048,silver,12)

group('AletaFrontal')
carena('Guardabarros',[(-3.31,1.94,.18,.032),(-2.68,2.14,.29,.046),(-2.1,2.162,.3,.049),
                       (-1.76,2.07,.29,.05),(-1.426,1.712,.26,.044)],azul)
for s in (-1,1):
    panel('ProtectorBotella',.33*s,.122,[(1.96,-2.29),(1.98,-2.024),(1.043,-2.181),(1,-2.4)],ivory)
    rod((s*.29,1.58,-2.16),(s*.235,2.11,-2.751),.033,steel,8)
    axle(.32*s,1,-2.3,.134,.205,steel,10)
    bolt(.43*s,1,-2.3)

for z0,name in [(-2.3,'RadiosDel'),(2.3,'RadiosTras')]:
    group(name)
    axle(0,1,z0,.15,.457,steel,16)
    for s in (-1,1):
        axle(s*.117,1,z0,.192,.063,ambar,12)
        for j in range(7):
            a=tau*j/7
            for abertura in (-.19,.19):
                b=a+abertura
                rod((s*.12,1+.149*cos(a),z0+.149*sin(a)),(s*.08,1+.661*cos(b),z0+.661*sin(b)),
                    .034,steel,5,'RadioEnY')
        r=.286 if s<0 and z0>0 else (.343 if z0>0 else .434)
        axle(s*.202,1,z0,r,.024,silver,36)
        axle(s*.213,1,z0,r*.63,.036,iron,12)
        for j in range(18):
            a=tau*j/18
            axle(s*.202,1+r*.842*cos(a),z0+r*.842*sin(a),.024,.028,steel,6)
            if j%3==0:
                bolt(s*.232,1+r*.44*cos(a),z0+r*.44*sin(a))
def project_uv(data):
    """Proyecta por cara con densidad constante en las piezas de la Faro."""
    uv = data.uv_layers.active or data.uv_layers.new(name='PBR')
    for face in data.polygons:
        normal = face.normal
        axis = max(range(3), key=lambda i: abs(normal[i]))
        u, v = ((1, 2), (2, 0), (0, 1))[axis]
        sign = 1 if normal[axis] >= 0 else -1
        for index in face.loop_indices:
            p = data.vertices[data.loops[index].vertex_index].co
            uv.data[index].uv = (sign * p[u] * 2.0, p[v] * 2.0)


for data in bpy.data.meshes:
    project_uv(data)
bpy.ops.wm.save_as_mainfile(filepath=str(base/'Faro.blend'),compress=True)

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
            # La malla exportada sobrevive a la copia temporal del grafo de Blender.
            m = m.original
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
    bmesh.ops.triangulate(bm, faces=[face for face in bm.faces if len(face.verts) > 4])
    bm.to_mesh(data)
    bm.free()
    data.update()
    project_uv(data)
    result=bpy.data.objects.new(col.name,data)
    scene.collection.objects.link(result)
    result.select_set(True)
    print(col.name,len(data.loop_triangles),[m.name for m in colors])
bpy.ops.export_scene.gltf(filepath=str(base.parents[2]/'assets/moto/faro.glb'),
    use_selection=True,export_format='GLB',export_tangents=True,export_cameras=False,export_animations=False)
