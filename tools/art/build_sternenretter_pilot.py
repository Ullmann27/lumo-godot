#!/usr/bin/env python3
"""Reconstructed reproducible Sternenretter pilot production, Blender 4.3+.
Three independent LOD GLBs, four wheel objects, driver/steering/camera anchors,
opaque PBR materials and UV layouts. This does not register a production kart.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys
import bpy
from mathutils import Vector

def material(name: str, rgb: tuple, rough: float, metal: float = 0, emission: float = 0):
    value = bpy.data.materials.new(name)
    value.use_nodes = True
    shader = value.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*rgb, 1)
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metal
    if emission:
        shader.inputs['Emission Color'].default_value = (*rgb, 1)
        shader.inputs['Emission Strength'].default_value = emission
    value.diffuse_color = (*rgb, 1)
    return value

def empty(name: str, point: tuple, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = point
    obj.parent = parent
    obj.empty_display_size = .15
    obj['role'] = name
    return obj

def finish(obj, name: str, mat, parent, bevel: float = 0, quality: int = 2, smooth: bool = False):
    obj.name = name
    obj.parent = parent
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new('Rounded authored edge', 'BEVEL')
        mod.width, mod.segments = bevel, quality
    if smooth:
        for face in obj.data.polygons:
            face.use_smooth = True
    mod = obj.modifiers.new('Weighted surface normals', 'WEIGHTED_NORMAL')
    mod.keep_sharp = True
    return obj

def box(name: str, point: tuple, size: tuple, mat, parent, bevel: float = .025, quality: int = 2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj, name, mat, parent, bevel, quality)

def cylinder(name: str, point: tuple, radius: float, length: float, mat, parent, segments: int, axis: str = 'Z'):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius, depth=length, location=point)
    obj = bpy.context.object
    obj.rotation_euler = (0, math.pi/2, 0) if axis == 'X' else ((math.pi/2, 0, 0) if axis == 'Y' else (0, 0, 0))
    return finish(obj, name, mat, parent, .009, 1, True)

def rod(name: str, start: tuple, end: tuple, radius: float, mat, parent, segments: int):
    delta = Vector(end) - Vector(start)
    obj = cylinder(name, (Vector(start)+Vector(end))/2, radius, delta.length, mat, parent, segments)
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = delta.to_track_quat('Z', 'Y')
    return obj

def join(objects: list, name: str, origin: tuple):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = name
    obj['role'] = name
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.025)
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0, 0, 0)
    return obj

def build_lod(level: int, palette: dict):
    quality, segments, bevel = [3,1,1][level], [32,20,12][level], [.045,.03,.015][level]
    root = empty(f'Sternenretter_LOD{level}', (0,0,0))
    body = []
    def cube(name, position, dimensions, mat, radius=bevel):
        obj = box(name, position, dimensions, palette[mat], root, radius, quality)
        body.append(obj)
        return obj
    def tube(name, position, radius, depth, mat, axis='Z'):
        obj = cylinder(name, position, radius, depth, palette[mat], root, segments, axis)
        body.append(obj)
        return obj
    def bar(name, start, end, radius, mat):
        obj = rod(name, start, end, radius, palette[mat], root, segments)
        body.append(obj)
        return obj
    cube('Chassis', (0,0,.43), (1.12,2.42,.20), 'graphite')
    cube('Front bumper', (0,-1.34,.49), (1.31,.15,.22), 'graphite')
    cube('Rear bumper', (0,1.27,.47), (1.22,.14,.20), 'graphite')
    hood = cube('Rescue bonnet', (0,-.79,.69), (1.10,.87,.35), 'red')
    hood.rotation_euler.x = math.radians(-5)
    cube('Rear equipment body', (0,.85,.77), (1.08,.67,.51), 'red')
    for side in (-1,1):
        cube(f'Sill {side}', (side*.53,0,.60), (.17,1.35,.30), 'red')
        cube(f'Stripe {side}', (side*.622,.20,.70), (.016,1.45,.075), 'yellow', .006)
        cube(f'Equipment door {side}', (side*.55,.86,.85), (.025,.48,.28), 'ivory', .015)
        cube(f'Headlight {side}', (side*.39,-1.234,.76), (.25,.035,.14), 'lens', .025)
        cube(f'Rear light {side}', (side*.43,1.196,.78), (.15,.025,.08), 'amber', .015)
        cube(f'Front fender {side}', (side*.63,-.79,.80), (.29,.78,.105), 'red')
        cube(f'Rear fender {side}', (side*.63,.78,.81), (.29,.76,.105), 'red')
        if level < 2:
            cube(f'Door handle {side}', (side*.58,.85,.88), (.025,.18,.035), 'metal', .006)
            for offset in (-.14,-.07,0,.07,.14):
                cube(f'Door slat {side} {offset}', (side*.57,.85+offset,.81), (.015,.012,.17), 'metal', .003)
    cube('Hood stripe', (0,-.82,.885), (.19,.58,.018), 'ivory', .005)
    cube('Grille surround', (0,-1.245,.60), (.57,.025,.15), 'metal', .018)
    cube('Grille recess', (0,-1.264,.60), (.49,.012,.095), 'graphite', .01)
    if level < 2:
        for x in (-.18,-.09,0,.09,.18):
            cube(f'Grille bar {x}', (x,-1.274,.60), (.013,.012,.087), 'metal', .003)
    cube('Seat cushion', (0,.19,.68), (.55,.53,.14), 'seat')
    back = cube('Seat backrest', (0,.44,.98), (.57,.13,.58), 'seat', .06)
    back.rotation_euler.x = math.radians(-10)
    cube('Seat accent', (0,.355,1.08), (.23,.02,.22), 'yellow', .03)
    cube('Dashboard', (0,-.37,.94), (.81,.16,.17), 'graphite')
    cube('Small windscreen', (0,-.46,1.10), (.80,.035,.21), 'screen', .025)
    bar('Steering column', (0,-.20,.72), (0,-.22,1.02), .027, 'metal')
    bpy.ops.mesh.primitive_torus_add(major_segments=segments, minor_segments=8, major_radius=.16, minor_radius=.022, location=(0,-.22,1.03))
    steering = finish(bpy.context.object, 'Steering rim', palette['graphite'], root, smooth=True)
    steering.rotation_euler.x = math.radians(26)
    body.append(steering)
    steering_center = Vector((0, -.22, 1.03))
    steering_rotation = steering.rotation_euler.to_quaternion()
    for angle in (0, 2*math.pi/3, 4*math.pi/3):
        radial = steering_rotation @ Vector((.145*math.cos(angle), .145*math.sin(angle), 0))
        bar('Steering spoke', tuple(steering_center), tuple(steering_center + radial), .012, 'metal')
    bar('Roll arch left', (-.43,.52,.75), (-.43,.56,1.43), .035, 'metal')
    bar('Roll arch right', (.43,.52,.75), (.43,.56,1.43), .035, 'metal')
    bar('Roll arch top', (-.43,.56,1.43), (.43,.56,1.43), .035, 'metal')
    cube('Light bridge', (0,.56,1.49), (.80,.20,.08), 'graphite', .025)
    for side in (-1,1):
        cube(f'Blue lamp {side}', (side*.25,.56,1.57), (.22,.18,.11), 'blue', .04)
    cube('Ladder bed', (0,.91,1.06), (.80,.55,.09), 'graphite', .015)
    for side in (-1,1):
        bar(f'Ladder rail {side}', (side*.25,.57,1.15), (side*.25,1.15,1.15), .025, 'metal')
    for y in (.60,.73,.86,.99,1.12):
        bar('Ladder rung', (-.25,y,1.15), (.25,y,1.15), .018, 'metal')
    if level < 2:
        tube('Hose reel', (.64,.78,.84), .16,.12,'graphite','X')
        for x in (.59,.62,.65,.68):
            bpy.ops.mesh.primitive_torus_add(major_segments=segments, minor_segments=6, major_radius=.14, minor_radius=.023, location=(x,.78,.84), rotation=(0,math.pi/2,0))
            body.append(finish(bpy.context.object,'Coiled hose',palette['yellow'],root,smooth=True))
        tube('Rescue canister',(-.43,1.04,.96),.08,.40,'amber')
        tube('Canister cap',(-.43,1.04,1.18),.044,.04,'graphite')
    vertices = [(0,-1.284,.65)]
    for i in range(10):
        angle = math.pi/2+i*math.pi/5
        radius = .10 if i%2==0 else .046
        vertices.append((radius*math.cos(angle),-1.285,.65+radius*math.sin(angle)))
    mesh=bpy.data.meshes.new('Rescue star geometry')
    mesh.from_pydata(vertices,[],[(0,i+1,(i+1)%10+1) for i in range(10)])
    star=bpy.data.objects.new('Original rescue star',mesh)
    bpy.context.collection.objects.link(star)
    body.append(finish(star,star.name,palette['yellow'],root))
    body_mesh=join(body,'Body',(0,0,0))
    wheels=[]
    for name,x,y in [('FL',-.71,-.83),('FR',.71,-.83),('RL',-.71,.83),('RR',.71,.83)]:
        center=(x,y,.34)
        side=-1 if x<0 else 1
        parts=[cylinder('Rubber',center,.32,.22,palette['rubber'],root,segments,'X'),
               cylinder('Alloy rim',(x+side*.117,y,.34),.205,.022,palette['metal'],root,segments,'X'),
               cylinder('Hub',(x+side*.132,y,.34),.092,.024,palette['yellow'],root,segments,'X')]
        if level<2:
            count=20 if level==0 else 12
            for i in range(count):
                angle=2*math.pi*i/count
                obj=box('Tread',(x,y+.315*math.sin(angle),.34+.315*math.cos(angle)),(.18,.047,.025),palette['rubber'],root,.005,1)
                obj.rotation_euler.x=-angle
                parts.append(obj)
            for i in range(5):
                angle=2*math.pi*i/5
                obj=box('Rim spoke',(x+side*.132,y+.12*math.sin(angle),.34+.12*math.cos(angle)),(.015,.045,.145),palette['graphite'],root,.006,1)
                obj.rotation_euler.x=-angle
                parts.append(obj)
        wheels.append(join(parts,'Wheel_'+name,center))
    for name,point in [('DriverAnchor',(0,.18,.79)),('SteeringAnchor',(0,-.22,1.03)),('CameraTarget',(0,.10,.79)),('CollisionCenter',(0,-.025,.60))]:
        empty(name,point,root)
    root['collision_dimensions_blender_xyz']=[1.72,2.84,1.48]
    root['game_forward_blender']='-Y'
    meshes=[body_mesh,*wheels]
    triangles=sum(sum(len(p.vertices)-2 for p in obj.data.polygons) for obj in meshes)
    return root,{'lod':level,'triangles':triangles,'mesh_objects':len(meshes),
        'material_slots':sum(len(o.data.materials) for o in meshes),'has_uv':all(bool(o.data.uv_layers) for o in meshes),
        'driver_anchor_blender_xyz':[0,.18,.79],'wheel_radius_m':.32}

def activate(root,roots: list):
    bpy.ops.object.select_all(action='DESELECT')
    # Blender names are globally unique, while each exported LOD needs the
    # same exact anchors. Park other LOD names before restoring canonical roles.
    for index, candidate in enumerate(roots):
        for obj in [candidate,*candidate.children_recursive]:
            obj.name = f"StoredLOD{index}__{obj.get('role', obj.name)}"
    for candidate in roots:
        active=candidate==root
        for obj in [candidate,*candidate.children_recursive]:
            if active:
                obj.name = str(obj.get('role', obj.name))
            obj.hide_render=not active
            obj.hide_set(not active)
            obj.select_set(active)
    bpy.context.view_layer.objects.active=root

def render(output: Path):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.samples=96
    scene.cycles.use_denoising=False
    scene.render.resolution_x=1440
    scene.render.resolution_y=1080
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.world.color=(.12,.15,.20)
    stage=empty('Preview stage - not exported',(0,0,0))
    box('Plinth',(0,0,-.065),(3.9,4.25,.10),material('Floor',(.055,.08,.12),.56),stage,.1,3)
    for name,point,power,color,size in [('Warm key',(-3,-4,6),850,(1,.88,.76),4),
        ('Cool fill',(4,-1,3),620,(.64,.82,1),3),('Rim',(0,4,4),1000,(1,.69,.38),3)]:
        light=bpy.data.lights.new(name,'AREA')
        light.energy,light.color,light.shape,light.size=power,color,'DISK',size
        obj=bpy.data.objects.new(name,light)
        bpy.context.collection.objects.link(obj)
        obj.parent=stage
        obj.location=point
        obj.rotation_euler=(Vector((0,0,.7))-obj.location).to_track_quat('-Z','Y').to_euler()
    camera=bpy.data.cameras.new('Pilot camera')
    obj=bpy.data.objects.new('Pilot camera',camera)
    bpy.context.collection.objects.link(obj)
    obj.location=(3.55,-5.3,3.25)
    obj.rotation_euler=(Vector((0,0,.72))-obj.location).to_track_quat('-Z','Y').to_euler()
    camera.lens=48
    scene.camera=obj
    scene.render.filepath=str(output/'sternenretter_preview.png')
    bpy.ops.render.render(write_still=True)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    out=args.output.resolve()
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.context.scene.unit_settings.system='METRIC'
    palette={
        'red':material('Rescue red paint',(.62,.018,.031),.27,.16),
        'ivory':material('Warm white panel',(.88,.91,.88),.34),
        'yellow':material('Rescue yellow',(1,.58,.015),.33,.05),
        'graphite':material('Dark polymer',(.018,.027,.042),.48),
        'rubber':material('Tire rubber',(.012,.016,.022),.84),
        'metal':material('Brushed alloy',(.47,.55,.62),.30,.82),
        'seat':material('Upholstery',(.035,.055,.077),.73),
        'lens':material('Headlight',(.83,.93,1),.18,0,.35),
        'blue':material('Blue lens',(.015,.28,1),.22,.05,.30),
        'amber':material('Amber detail',(1,.18,.015),.28,.04),
        'screen':material('Opaque cyan screen',(.035,.28,.35),.23,.25)}
    roots,records=[],[]
    for level in range(3):
        root,record=build_lod(level,palette)
        roots.append(root)
        records.append(record)
    for root,record in zip(roots,records):
        activate(root,roots)
        path=out/f"sternenretter_lod{record['lod']}.glb"
        bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
            export_yup=True,export_apply=True,export_extras=True,export_materials='EXPORT',export_texcoords=True)
        record.update(file=path.name,bytes=path.stat().st_size,sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    activate(roots[0],roots)
    # Save before rendering so a renderer failure cannot lose the authored source.
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'sternenretter_source.blend'))
    manifest={'name':'Sternenretter','stage':'authored pilot; not released in the fleet',
        'source_note':'Reconstructed source after workspace reset; outputs require fresh validation.',
        'blender':bpy.app.version_string,'units':'metres',
        'materials':'opaque constant PBR with UV layouts; no baked AO or normal textures claimed',
        'lods':records,'integration_required':['fit chassis/driver','choose wheel ownership',
            'validate collision','garage/race/LOD transition tests','Android performance']}
    (out/'sternenretter_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    render(out)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'sternenretter_source.blend'))
    print('[SternenretterPilot] '+json.dumps(records))

if __name__=='__main__':
    main()

