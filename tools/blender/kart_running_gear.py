"""Interchangeable running gear for the three original Aurora platforms.
blender -b --factory-startup --python kart_running_gear.py -- --out /path
Metres, +Y towards the nose here (Godot -Z), tyre rotation around X.
"""
import argparse, sys, bpy, bmesh, math
from math import sin, cos, pi
from pathlib import Path
from mathutils import Vector
p = argparse.ArgumentParser()
p.add_argument('--out', type=Path, required=True)
out = p.parse_args(sys.argv[sys.argv.index('--')+1:]).out.resolve()
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.seed=52
sc.cycles.use_denoising=False
sc.cycles.samples=16
def finish(name, rgb, rough, metallic):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF')
    n.inputs['Base Color'].default_value=m.diffuse_color=tuple((v/255.)**2.2 for v in bytes.fromhex(rgb))+(1.,)
    n.inputs['Roughness'].default_value=rough
    n.inputs['Metallic'].default_value=metallic
    return m
gum=finish('Endurance 350','222630',.56,.04)
carbon=finish('Graphite composite','1a2433',.31,.53)
copper=finish('Burnished copper','df692b',.26,.62)
alloy=finish('Brushed aluminium','91a4b8',.24,.78)
def link(name,vertices,faces,materials,indices=None):
    data=bpy.data.meshes.new(name)
    data.from_pydata(vertices,[],faces)
    for m in materials: data.materials.append(m)
    if indices:
        for i,t in enumerate(data.polygons): t.material_index=indices[i]
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    obj=bpy.data.objects.new(name,data)
    sc.collection.objects.link(obj)
    return obj

# A continuous revolved section: grooves are recesses, never floating decals.
half=[(.0,.35),(.05,.35),(.054,.342),(.064,.342),(.068,.35),
      (.114,.35),(.117,.344),(.124,.344),(.127,.35),(.146,.349),
      (.164,.343),(.178,.33),(.187,.313),(.191,.29),(.191,.263),
      (.188,.249),(.181,.23),(.166,.216)]
profile=[(-x,r) for x,r in reversed(half[1:])]+half
n=48
tyre=link('Endurance',[(x,r*cos(j*2*pi/n),r*sin(j*2*pi/n)) for x,r in profile for j in range(n)],
          [(i*n+j,i*n+(j+1)%n,((i+1)%len(profile))*n+(j+1)%n,((i+1)%len(profile))*n+j) for i in range(len(profile)) for j in range(n)],[gum])
for f in tyre.data.polygons: f.use_smooth=True
# Fore and aft modules, separate because they pivot with the body.
def section(name, parts):
    v=[]; f=[]; slots=[]
    for poly, x0, x1, slot in parts:
        k=len(v); r=len(poly)
        v.extend((x,y,z) for x in (x0,x1) for y,z in poly)
        f.extend([tuple(range(k,k+r)),tuple(reversed(range(k+r,k+r*2)))])
        f.extend((k+j,k+(j+1)%r,k+r+(j+1)%r,k+r+j) for j in range(r))
        slots.extend([slot]*(r+2))
    o=link(name,v,f,[carbon,alloy,copper],slots)
    bevel=o.modifiers.new('Machined edges','BEVEL')
    bevel.width=.004; bevel.segments=2
    o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return o
def bar(a,b,c,d):
    return [(a,c),(b,c),(b,d),(a,d)]
parts=[]
for s in (-1,1):
    parts.extend([
        ([(1.123,.082),(1.43,.068),(1.49,.12),(1.45,.18),(1.29,.19),(1.15,.282),(1.123,.269)],s*.752,s*.779,0),
        ([(1.18,.212),(1.305,.16),(1.441,.158),(1.451,.174),(1.296,.183),(1.18,.238)],s*.779,s*.784,2),
        ([(1.171,.207),(1.318,.165),(1.33,.183),(1.17,.239)],s*.35,s*.757,0),
        (bar(1.158,1.205,.122,.319),s*.301,s*.325,1),
        (bar(1.258,1.31,.09,.221),s*.55,s*.571,0)])
parts.extend([(bar(1.154,1.424,.076,.114),-.768,.768,0),(bar(1.414,1.432,.091,.106),-.73,.73,1)])
section('FrontBlade',parts)
parts=[([(-.9,.064),(-1.26,.176),(-1.26,.212),(-.9,.119)],-.439,.439,0),
       (bar(-1.258,-1.23,.215,.232),-.42,.42,2)]
for i in [-4,-2,-1,1,2,4]:
    parts.append(([(-1.07,.06),(-1.27,.079),(-1.27,.211),(-1.07,.132)],i*.106-.009,i*.106+.009,0))
section('Diffuser',parts)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(out/'running_gear.glb'),export_format='GLB',use_selection=True,export_apply=True,export_yup=True)
tyre.location=(.77,.66,.35)
for s in [-1,1]:
    for y in [-.66,.66]:
        if (s,y)==(1,.66):continue
        inst=tyre.copy()
        inst.location=(s*.77,y,.35)
        sc.collection.objects.link(inst)
sc.world=bpy.data.worlds.new('Studio');sc.world.color=(.5,.57,.67)
bpy.ops.object.light_add(type='AREA',location=(1,1,4))
bpy.context.object.data.energy=360
bpy.context.object.data.size=4
bpy.ops.object.camera_add(location=(3,5,3))
sc.camera=bpy.context.object
sc.camera.rotation_euler=(Vector((0,.14,.27))-sc.camera.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Running_Gear.blend'),compress=True)
