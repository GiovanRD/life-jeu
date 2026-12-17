"""Construit l'emblème 3D papillon de la Grande Place de LIFE.
Exécution : blender --background --python creer_embleme_blender.py
Produit embleme_papillon_portail.blend et .glb dans modeles/ville.
"""
import bpy, math
from mathutils import Vector
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "modeles" / "ville"
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def material(name, color, metallic, roughness, emission=0.0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metallic; p.inputs['Roughness'].default_value=roughness
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    return m
GOLD=material('Or champagne',(.72,.42,.12),.9,.2)
LIGHT=material('Or poli',(.95,.72,.34),.85,.16)
PURPLE=material('Vitrail améthyste',(.22,.07,.42),.25,.18,.35)
PINK=material('Vitrail rose',(.65,.16,.38),.2,.2,.3)
BLUE=material('Vitrail saphir',(.08,.32,.52),.25,.18,.3)
def prism(name, pts, depth, mat):
    n=len(pts); v=[(x,y,-depth/2) for x,y in pts]+[(x,y,depth/2) for x,y in pts]
    f=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    for i in range(n): j=(i+1)%n; f.append((i,j,n+j,n+i))
    me=bpy.data.meshes.new(name); me.from_pydata(v,[],f); me.materials.append(mat)
    ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob)
    bevel=ob.modifiers.new('Bords polis','BEVEL'); bevel.width=.055; bevel.segments=3
    ob.modifiers.new('Normales douces','WEIGHTED_NORMAL'); return ob
def curve(name, pts, radius, mat):
    cu=bpy.data.curves.new(name,'CURVE'); cu.dimensions='3D'; cu.bevel_depth=radius; cu.bevel_resolution=3
    sp=cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for p,co in zip(sp.points,pts): p.co=(*co,1)
    ob=bpy.data.objects.new(name,cu); bpy.context.collection.objects.link(ob); ob.data.materials.append(mat); return ob
def ico(name, loc, scale, mat):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3,radius=1,location=loc); o=bpy.context.object; o.name=name; o.scale=scale; o.data.materials.append(mat)
left=[(-.25,.25),(-.8,1.15),(-1.75,2.05),(-3.25,2.45),(-4.05,2),(-3.8,1.05),(-2.85,.45),(-3.55,-.15),(-3.45,-1.05),(-2.65,-1.35),(-1.65,-.75),(-.5,-.35)]
prism('Aile gauche en vitrail',left,.28,PURPLE); prism('Aile droite en vitrail',[(-x,y) for x,y in left[::-1]],.28,PINK)
curve('Corps du papillon',[(0,-1.35,0),(0,1.6,0)],.24,GOLD); ico('Tête',(0,1.78,0),(.36,.36,.25),LIGHT)
for y in [-.95,-.55,-.15,.25,.65,1.05]: ico('Anneau abdomen',(0,y,.12),(.28,.11,.14),LIGHT)
for side in [-1,1]:
    pts=[(.25*side,.25,.02),(1*side,1.1,.02),(1.75*side,2,.02),(3.25*side,2.4,.02),(4.05*side,2,.02),(3.8*side,1.05,.02),(2.85*side,.45,.02),(3.55*side,-.15,.02),(3.45*side,-1.05,.02),(2.65*side,-1.35,.02),(1.65*side,-.75,.02),(.5*side,-.35,.02)]
    curve('Nervure contour',pts,.055,LIGHT)
    for tip in [(3.5*side,2.05,.08),(3.1*side,.4,.08),(3*side,-.95,.08),(1.8*side,-.65,.08)]: curve('Nervure intérieure',[(.25*side,.1,.08),tip],.045,GOLD)
    curve('Antenne',[(.12*side,1.85,0),(.55*side,2.75,0)],.045,LIGHT); ico('Pointe antenne',(.55*side,2.75,0),(.12,.12,.12),LIGHT)
for x,y,m in [(-2.5,1.35,BLUE),(2.5,1.35,PURPLE),(-2.65,-.55,PINK),(2.65,-.55,BLUE)]: ico('Cabochon',(x,y,.18),(.22,.32,.13),m)
for r in [4.55,4.72]:
    curve('Auréole dorée',[(r*math.cos(2*math.pi*i/128),r*math.sin(2*math.pi*i/128),-.32) for i in range(129)],.035,GOLD)
# Positionner l'objet comme une sculpture frontale ; appliquer les transforms avant export.
for o in bpy.context.scene.objects:
    o.select_set(True)
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'embleme_papillon_portail.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'embleme_papillon_portail.glb'), export_format='GLB', use_selection=False)
print('Emblème LIFE exporté dans', OUT)
