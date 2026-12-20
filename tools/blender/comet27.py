"""LUMO Kart • Comet R. Build from metres in Blender 4.3+, nose along -Y.
blender -b --factory-startup --python comet27.py -- --out ./renders --export --render 1 43
"""
import argparse, sys, math, bpy, bmesh
from mathutils import Vector
from math import sin, cos, pi, radians
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--out',type=Path,required=True)
p.add_argument('--width',type=int,default=2560)
p.add_argument('--samples',type=int,default=32)
p.add_argument('--render',nargs='*',type=int,default=[])
p.add_argument('--export',action='store_true')
p.add_argument('--movie',action='store_true')
a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
a.out=a.out.resolve()
a.out.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.device='CPU'
sc.cycles.samples=a.samples
sc.cycles.seed=52
sc.cycles.max_bounces=4
sc.cycles.use_denoising=False
sc.render.resolution_x=a.width
sc.render.resolution_y=round(a.width*9/16)
sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG'
sc.render.fps=24
sc.frame_end=96
sc.view_settings.look='AgX - Medium High Contrast'
sc.world=bpy.data.worlds.new('Midnight')
sc.world.color=(.11,.16,.25)
def color(h):
    return tuple((int(h[i:i+2],16)/255)**2.2 for i in [0,2,4])+(1,)
def finish(name,hex,metal=.38,rough=.28,light=0,texture=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    nd=m.node_tree.nodes
    bs=nd['Principled BSDF']
    bs.inputs['Base Color'].default_value=m.diffuse_color=color(hex)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    if metal>.3: bs.inputs['Coat Weight'].default_value=.28
    if light:
        bs.inputs['Emission Color'].default_value=color(hex)
        bs.inputs['Emission Strength'].default_value=light
    if texture:
        tex=nd.new('ShaderNodeTexNoise')
        tex.inputs['Scale'].default_value=texture
        tex.location=(-600,-170)
        bump=nd.new('ShaderNodeBump')
        bump.location=(-300,-170)
        bump.inputs['Strength'].default_value=.22
        bump.inputs['Distance'].default_value=.002
        m.node_tree.links.new(tex.outputs['Fac'],bump.inputs['Height'])
        m.node_tree.links.new(bump.outputs['Normal'],bs.inputs['Normal'])
    return m
navy=finish('Atlantic blue • clearcoat','182E56',.63,.24)
petrol=finish('Petrol • ceramic','04BCC1',.5,.23)
aqua=finish('Teal • satin','04737F',.38,.29)
cream=finish('Ivory • livery','FFF1D1',.22,.28)
orange=finish('Safety orange','FF6213',.34,.24)
rim=finish('Burnished copper','E0833B',.79,.235)
alloy=finish('Machined alloy','A5B6C7',.84,.25)
black=finish('Diffuser • composite','131C27',.27,.39,texture=170)
rubber=finish('Silica tyre','191B23',.04,.63,texture=75)
tread=finish('Tread','272832',.07,.6,texture=90)
glass=finish('Cobalt iridium','102744',.64,.12)
light=finish('Ice LED','85FAFF',.15,.22,6)
stop=finish('Tail LED','FF2910',.18,.24,5)
ember=finish('Amber LED','FF9228',.22,.24,4)
def obj(name,data,pos,mat=None,parent=None,rot=(0,0,0),b=0):
    o=bpy.data.objects.new(name,data)
    sc.collection.objects.link(o)
    o.parent=parent
    o.location=pos
    o.rotation_euler=rot
    if mat: o.data.materials.append(mat)
    if b:
        m=o.modifiers.new('Rolled edge','BEVEL')
        m.width=b
        m.segments=3
        m.harden_normals=True
        o.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    return o
def joint(name,at=(0,0,0),par=None):
    o=obj(name,None,at,parent=par)
    o.empty_display_size=.065
    return o
root=joint('CometR27')
body=joint('Monocoque',par=root)
def mesh(name,v,f,mat,par=body,b=.009,pos=(0,0,0),rot=(0,0,0)):
    me=bpy.data.meshes.new(name)
    me.from_pydata(v,[],f)
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    return obj(name,me,pos,mat,par,rot,b)
def loft(name,rings,mat,par=body,b=.01,pos=(0,0,0),rot=(0,0,0)):
    n=len(rings[0])
    faces=[list(range(n)),list(range((len(rings)-1)*n,len(rings)*n))]
    for j in range(len(rings)-1):
        for i in range(n):
            u,v=j*n+i,j*n+(i+1)%n
            faces.append([u,v,v+n,u+n])
    return mesh(name,sum(rings,[]),faces,mat,par,b,pos,rot)
def box(at,size,mat,par=body,b=.009,rot=(0,0,0),name='Panel'):
    return loft(name,[[(x*size[0]/2,y*size[1]/2,z*size[2]/2) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]] for z in (-1,1)],mat,par,b,at,rot)
def panel(name,points,d,mat,par=body,b=.007):
    return loft(name,[points,[tuple(Vector(q)+Vector(d)) for q in points]],mat,par,b)
def tube(p,q,r,m,par=body,n=16,b=.002,name='Link',tip=None):
    d=Vector(q)-Vector(p)
    return loft(name,[[(rr*cos(2*pi*i/n),rr*sin(2*pi*i/n),z) for i in range(n)] for z,rr in [(-d.length/2,r),(d.length/2,r if tip is None else tip)]],m,par,b,(Vector(p)+Vector(q))/2,d.to_track_quat('Z','Y').to_euler())
def ring(at,r,t,m,par=body,rot=(0,0,0),seg=36,k=8):
    v=[((r+t*cos(j*2*pi/k))*cos(i*2*pi/seg),(r+t*cos(j*2*pi/k))*sin(i*2*pi/seg),t*sin(j*2*pi/k)) for i in range(seg) for j in range(k)]
    f=[(i*k+j,i*k+(j+1)%k,((i+1)%seg)*k+(j+1)%k,((i+1)%seg)*k+j) for i in range(seg) for j in range(k)]
    o=mesh('Seal',v,f,m,par,0,at,rot)
    for face in o.data.polygons: face.use_smooth=True
    return o
def oval(at,size,m,par=body,rot=(0,0,0),name='Fairing'):
    me=bpy.data.meshes.new(name)
    bm=bmesh.new()
    bmesh.ops.create_uvsphere(bm,u_segments=24,v_segments=16,radius=1)
    for v in bm.verts: v.co=Vector([v.co[j]*size[j] for j in range(3)])
    bm.to_mesh(me)
    bm.free()
    for face in me.polygons: face.use_smooth=True
    return obj(name,me,at,m,par,rot)
fontpath=Path('/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf')
font=bpy.data.fonts.load(str(fontpath)) if fontpath.exists() else None
def mark(text,at,size,m,rot=(0,0,0),par=body):
    c=bpy.data.curves.new('Decal','FONT')
    if font: c.font=font
    c.body=text
    c.align_x=c.align_y='CENTER'
    c.size=size
    c.extrude=.001
    c.resolution_u=4
    return obj('Decal '+text,c,at,m,par,rot)
def star(pt,r,mat,par=body):
    x,y,z=pt
    panel('North star',[(x+sin(i*pi/5)*r*(.46 if i%2 else 1),y,z+cos(i*pi/5)*r*(.46 if i%2 else 1)) for i in range(10)],(0,.006,0),mat,par,.001)
def shell(name,frames,m,par=body,b=.022):
    return loft(name,[[ (x*w,y,l+(h-l)*z) for x,z in [(-.8,0),(.8,0),(1,.23),(.93,.68),(.62,1),(-.62,1),(-.93,.68),(-1,.23)]] for y,w,l,h in frames],m,par,b)
shell('Keel',[(-1.48,.46,.115,.22),(-1.06,.62,.09,.38),(0,.72,.09,.4),(.85,.63,.1,.4),(1.4,.61,.12,.28)],black)
shell('Cowl',[(-1.47,.40,.19,.4),(-1.22,.57,.16,.57),(-.58,.59,.22,.805),(-.38,.57,.25,.78)],navy)
shell('Engine cover',[(.46,.57,.25,.69),(.86,.64,.20,.85),(1.23,.69,.19,.73),(1.35,.49,.21,.6)],navy)
box((0,-1.45,.29),(.62,.10,.2),black,b=.035)
for i in range(-5,6):
    box((i*.048,-1.506,.287),(.013,.015,.151),alloy,b=.002,rot=(0,.21,0))
for s in (-1,1):
    for x,w,m in [(.219,.062,cream),(.278,.018,orange)]:
        for y1,h1,y2,h2 in [(-1.46,.408,-1.22,.577),(-1.22,.577,-.58,.812)]:
            panel('Flash',[(s*(x-w/2),y1,h1),(s*(x+w/2),y1,h1),(s*(x+w/2),y2,h2),(s*(x-w/2),y2,h2)],(0,0,-.005),m,b=.001)
    loft('Arrow intake', [[(s*(x+w*u),y,z+h*v) for u,v in [(0,0),(.76,0),(1,.45),(.85,.85),(.3,1),(-.1,.72)]] for y,x,w,z,h in [(-1.44,.32,.26,.23,.21),(-1.19,.38,.31,.2,.39),(-.62,.45,.26,.31,.45),(-.39,.46,.18,.38,.34)]],petrol,b=.016)
    panel('DRL socket',[(s*x,y,z) for x,y,z in [(.32,-1.46,.43),(.566,-1.42,.39),(.65,-1.25,.515),(.44,-1.37,.495)]],(0,-.019,0),black)
    tube((s*.371,-1.481,.441),(s*.578,-1.418,.421),.015,light)
    tube((s*.578,-1.418,.421),(s*.632,-1.308,.497),.013,light)
    box((s*.44,-1.42,.143),(.54,.19,.067),black,rot=(0,0,s*.14))
    box((s*.54,-1.497,.146),(.27,.025,.023),orange,rot=(0,0,s*.14))
    loft('Sidepod', [[(s*x,y,z) for x,z in [(.345,.2),(w-.06,.16),(w,.33),(w-.065,z1-.06),(.50,z1),(.39,z1-.07)]] for y,w,z1 in [(-.58,.59,.66),(-.38,.78,.62),(.36,.79,.73),(.73,.65,.82),(1.21,.695,.67)]],aqua,b=.022)
    panel('Side blade',[(s*x,y,z) for x,y,z in [(.77,-.395,.35),(.78,.365,.36),(.7,.47,.65),(.698,-.365,.565)]],(s*.026,0,0),navy)
    for i in range(4):
        box((s*.795,.04+i*.076,.462),(.023,.031,.168),alloy,b=.003,rot=(.32,0,0))
    tube((s*.68,-.46,.586),(s*.66,.64,.757),.028,petrol)
    tube((s*.59,.54,.69),(s*.47,.65,1.15),.041,alloy)
    tube((s*.47,.65,1.15),(s*.32,.65,1.26),.041,alloy)
    # Twin exhausts with concentric turbine lips
    for y,r,m in [(1.37,.168,black),(1.407,.144,rim),(1.423,.112,alloy),(1.433,.1,black),(1.445,.061,light)]:
        tube((s*.215,1.20,.372),(s*.215,y,.372),r,m,n=32,b=.006)
    ring((s*.215,1.44,.372),.092,.009,ember,rot=(pi/2,0,0))
    box((s*.493,1.29,.544),(.32,.13,.105),black,rot=(0,s*.09,0))
    box((s*.493,1.362,.546),(.259,.024,.041),stop,rot=(0,s*.09,0),name='Stop')
    tube((s*.43,.89,.73),(s*.46,1.184,.936),.034,alloy)
    for j in range(3):
        box((s*(.08+j*.16),1.25,.154),(.033,.38,.17),black,rot=(.18,0,0))
tube((-.32,.65,1.26),(.32,.65,1.26),.041,alloy)
mark('27',(0,-.895,.704),.36,cream,(.352,0,0))
box((0,1.105,.95),(1.66,.35,.075),black,rot=(.1,0,0))
panel('Airbrake',[(x,1.32,z) for x,z in [(-.875,1.098),(-.535,.774),(.535,.774),(.875,1.098)]],(0,-.07,0),navy)
for x,w,m in [(-.37,.143,petrol),(-.21,.08,cream),(-.096,.034,orange),(.025,.037,petrol)]:
    panel('Slash',[(x,1.328,.782),(x+w,1.328,.782),(x+w-.21,1.328,1.092),(x-.21,1.328,1.092)],(0,.005,0),m,b=.001)
mark('27',(.306,1.345,.94),.32,cream,(pi/2,0,pi))
star((-.693,1.336,1.003),.063,rim)
mark('COMET R',(0,1.449,.163),.083,cream,(pi/2,0,pi))
box((0,1.426,.159),(.49,.04,.109),black)
# Steering knuckles, axle centres, brakes, dampers, helical coil and radial grooves.
wheels=[]
for s in (-1,1):
    for front in (False,True):
        y=-.934 if front else .94
        x=s*(.88 if front else .914)
        r=.348 if front else .394
        w=.154 if front else .194
        tag=('F' if front else 'B')+('L' if s<0 else 'R')
        for z in (.209,.366):
            for d in (-.175,.175):
                tube((s*.39,y+d,z+.025),(x,y,r+z-.29),.032,alloy)
        p0=Vector((s*.515,y,.641))
        p1=Vector((x-s*.065,y,.215))
        tube(p0,p1,.04,alloy)
        tube(p0,p0.lerp(p1,.32),.068,rim)
        for i in range(7):
            ring(p0.lerp(p1,.3+i*.069),.058,.014,petrol,rot=(0,-s*.59,0),seg=12,k=6)
        axle=joint('Corner'+tag,(x,y,r),root)
        turn=joint('Tyre'+tag,par=axle)
        wheels.append((axle,turn,s,front))
        profile=[(-1,.57),(-1,.88),(-.932,.967),(-.78,1),(-.43,1),(-.405,.981),(-.35,.981),(-.32,1),(.32,1),(.35,.981),(.405,.981),(.43,1),(.78,1),(.932,.967),(1,.88),(1,.57)]
        N=48
        v=[(u*w,h*r*cos(j*2*pi/N),h*r*sin(j*2*pi/N)) for u,h in profile for j in range(N)]
        f=[(i*N+j,i*N+(j+1)%N,((i+1)%len(profile))*N+(j+1)%N,((i+1)%len(profile))*N+j) for i in range(len(profile)) for j in range(N)]
        tyre=mesh('Grooved slick',v,f,rubber,turn,0)
        for face in tyre.data.polygons: face.use_smooth=True
        for j in range(30):
            t=j*pi/15
            for sign in (-1,1):
                box((w*.599*sign,r*.993*cos(t),r*.993*sin(t)),(w*.392,.009,.051),tread,turn,0,(t,.36*sign,0))
        def hub(at,depth,radius,mat):
            tube((s*(at-depth),0,0),(s*at,0,0),radius,mat,turn,32,.003)
        hub(w*.68,w*1.6,r*.622,black)
        hub(w*.72,.024,r*.48,alloy)
        hub(w*.76,.025,r*.388,black)
        for rr,t,m in [(.586,.021,rim),(.531,.009,alloy),(.77,.004,tread),(.88,.003,tread)]:
            ring((s*w,0,0),r*rr,t,m,turn,(0,pi/2,0))
        for j in range(7):
            t=j*2*pi/7
            box((s*w*.905,r*.344*cos(t),r*.344*sin(t)),(.042,r*.433,.037),rim,turn,.004,(t+.193,0,0))
            tube((s*w,.05*cos(t),.05*sin(t)),(s*(w+.014),.05*cos(t),.05*sin(t)),.008,alloy,turn,8,0)
        hub(w+.002,.065,.068,rim)
        hub(w+.018,.025,.037,black)
        hub(w+.022,.011,.022,petrol)
# Empty competition seat. The original Lumo stays under Godot's animation adapter.
box((0,.48,.75),(.72,.19,.95),black,b=.08,rot=(-.17,0,0))
for s in (-1,1):
    tube((s*.19,.28,1.14),(s*.155,.24,.70),.046,orange)
    box((s*.29,.276,.84),(.123,.27,.54),navy,b=.049,rot=(-.14,0,0))
mark('R  /  27',(0,.345,1.053),.09,cream,(pi/2,0,0))
steer=joint('Yoke',(0,-.366,.877),body)
ring((0,0,0),.21,.027,black,steer,(pi/2,0,0))
tube((0,-.019,0),(0,.021,0),.064,alloy,steer,24)
box((0,0,.202),(.033,.055,.049),orange,steer)
box((0,-.515,.846),(.292,.077,.124),black)
box((0,-.472,.86),(.238,.015,.062),light)
for s in (-1,1):
    tube((0,0,0),(s*.198,0,.037),.026,alloy,steer)
# Telescopic spars, swept panels and working hinge pins. Stow along the sidepod.
wings=[]
for s in (-1,1):
    tag='L' if s<0 else 'R'
    hinge=joint('Hinge'+tag,(s*.562,.469,.723),body)
    spar=joint('Spar'+tag,(s*.07,0,0),hinge)
    leaf=joint('Foil'+tag,(s*.791,.102,0),spar)
    wings.append((s,hinge,spar,leaf))
    for j in (-1,1):
        tube((0,.098*j,0),(s*.396,.098*j,0),.045,alloy,hinge)
        tube((0,.098*j,0),(s*.489,.098*j,0),.028,rim,spar)
    for x,par in [(0,hinge),(.784,spar)]:
        tube((s*x,0,-.066),(s*x,0,.068),.094,black,par,20)
        tube((s*x,0,.061),(s*x,0,.082),.064,rim,par,20)
        tube((s*x,0,.082),(s*x,0,.09),.029,alloy,par,8)
    def blade(par,x1,x2,width,z,m,offset=0):
        points=[(s*x,x*.201+v+offset,z) for x,v in [(x1,-width),(x2,-width*.88),(x2,width*.81),(x1,width)]]
        panel('Vane',points,(0,0,-.053),m,par,.009)
    blade(spar,.11,.764,.161,.044,navy)
    blade(spar,.25,.34,.165,.053,cream)
    blade(spar,.37,.681,.06,.008,petrol,.233)
    blade(leaf,.046,.832,.151,.049,navy)
    blade(leaf,.15,.25,.152,.058,cream)
    blade(leaf,.27,.31,.152,.058,petrol)
    blade(leaf,.807,.973,.128,.05,orange)
    blade(leaf,.096,.718,.044,.033,petrol,.201)
    tube((s*.094,.257,.012),(s*.717,.374,.012),.013,light,leaf)
    box((s*.929,.183,.076),(.053,.221,.143),orange,leaf,rot=(0,s*.31,0))
    for frame,phase in [(1,0),(19,0),(30,.52),(44,1),(82,1),(96,0)]:
        hinge.rotation_euler=(0,-s*phase*.11,s*(-1.56+phase*1.61))
        hinge.location.z=.723+phase*.19
        spar.location.x=s*(.07+.319*phase)
        leaf.rotation_euler.y=-s*(pi*(1-phase))
        for o in (hinge,spar,leaf):
            o.keyframe_insert('rotation_euler',frame=frame)
            o.keyframe_insert('location',frame=frame)
for frame,state in [(1,0),(19,0),(42,1),(83,1),(96,0)]:
    for axle,turn,s,front in wheels:
        axle.rotation_euler.y=s*state*.55
        axle.location.z=(.348 if front else .394)+state*.155
        axle.keyframe_insert('rotation_euler',frame=frame)
        axle.keyframe_insert('location',frame=frame)
sc.frame_set(1)
def export_model():
    # Flatten static geometry per joint. The .blend keeps every bevel and decal editable.
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    groups={}
    for o in list(sc.objects):
        if o.type not in ['MESH','FONT']: continue
        ev=o.evaluated_get(deps)
        me=bpy.data.meshes.new_from_object(ev)
        me.transform(o.matrix_local)
        baked=obj('Part',me,(0,0,0),parent=o.parent)
        groups.setdefault(o.parent,[]).append(baked)
        o.hide_set(True)
    for par,objects in groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objects: o.select_set(True)
        bpy.context.view_layer.objects.active=objects[0]
        if len(objects)>1: bpy.ops.object.join()
        objects[0].name='Skin'+par.name
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(a.out/'comet_r.glb'),export_format='GLB',use_selection=True,
        export_animation_mode='SCENE',export_force_sampling=True,export_yup=True)
    for par,objects in groups.items(): bpy.data.objects.remove(objects[0],do_unlink=True)
    for o in list(sc.objects): o.hide_set(False)
if a.export: export_model()
studio=joint('Pit 27')
floor=finish('Epoxy','273453',.5,.32,texture=150)
box((0,0,-.32),(36,36,.25),floor,studio)
tube((0,0,-.199),(0,0,-.02),2.1,black,studio,96,.024)
tube((0,0,-.035),(0,0,-.002),2.04,floor,studio,96,.007)
for radius,z,t,m in [(2.097,-.098,.013,light),(2.066,-.03,.012,alloy),(1.94,.0,.004,petrol),(1.84,.0,.008,alloy),(1.78,0,.005,orange)]:
    ring((0,0,z),radius,t,m,studio,seg=128)
for j in range(72):
    t=j*pi/36
    box((1.879*cos(t),1.879*sin(t),.001),(.064 if j%3==0 else .03,.009,.002),cream if j%3 else orange,studio,0,(0,0,t))
for s in (-1,1):
    for j in range(-4,5):
        x=j*1.72
        box((x,5*s,1.9),(1.695,.17,4.2),navy,studio,.016)
        box((x-.81,4.84*s,1.9),(.089,.12,4.2),alloy,studio)
        for z in (.21,1.29,3.43): box((x,4.86*s,z),(1.53,.1,.029),petrol if z>1 else light,studio)
        box((x,4.781*s,.512),(1.588,.425,1.34),black,studio,.028)
        for k in range(5): box((x,4.543*s,.18+k*.186),(1.43,.035,.038),alloy,studio)
        if j%3==0:
            box((x,4.768*s,2.29),(1.59,.18,.98),black,studio)
            mark('LUMO   /   27',(x,4.658*s,2.34),.263,cream,(pi/2,0,0 if s==1 else pi),studio)
            box((x,4.653*s,2.082),(1.24,.028,.021),orange,studio)
        else:
            for k in range(9): box((x+.05*k,4.695*s,1.6+.175*k),(.613,.13,.033),aqua,studio)
        if j%2: box((x-.732,4.69*s,2.47),(.036,.122,2.08),light,studio)
    box((5*s,0,1.86),(.16,14,4.2),black,studio)
    for j in range(-4,5):
        box((4.8*s,j*1.098,1.8),(.23,.26,4.2),navy,studio)
        box((4.674*s,j*1.098,1.83),(.07,.046,3.36),ember if j%4==0 else light,studio)
    for j in range(-2,3): box((3*s,j*1.23,-.187),(1.44,.023,.008),orange,studio)
def aim(o,target): o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
def lamp(name,at,watts,size,rgb,w):
    d=bpy.data.lights.new(name,'AREA')
    d.energy=watts
    d.shape='RECTANGLE'
    d.size=size
    d.size_y=w
    d.color=rgb
    o=obj(name,d,at)
    aim(o,(0,0,.47))
lamp('Silk',(-2,-3.3,5.23),670,5,(.95,.965,1),2.6)
lamp('Pool',(3.7,-1,2.9),465,4,(.45,.76,1),1)
lamp('Sunset',(-3,2.72,2.36),630,3,(1,.36,.115),.79)
lamp('Overhead',(0,1,5),550,4,(.84,.92,1),1.1)
lamp('Backlight',(1,4,2.6),344,3,(.25,.78,1),.6)
cam=obj('Dolly',bpy.data.cameras.new('Dolly'),(0,0,0))
sc.camera=cam
cam.data.dof.use_dof=True
cam.data.dof.aperture_fstop=1.6
for f in range(1,97):
    t=(f-1)/95
    angle=radians(34+360*t)
    phase=min(1,max(0,(f-15)/27),max(0,(96-f)/13))
    phase=phase*phase*(3-2*phase)
    radius=7.32+phase*2.39
    cam.location=(sin(angle)*radius,-cos(angle)*radius,2.29+phase*1.75+.4*sin(t*4*pi))
    target=Vector((0,0,.628))
    cam.data.clip_start=radius-3.23
    cam.data.keyframe_insert("clip_start",frame=f)
    aim(cam,target)
    cam.data.lens=50-phase*5
    cam.data.dof.focus_distance=(cam.location-target).length-.52
    cam.keyframe_insert('location',frame=f)
    cam.keyframe_insert('rotation_euler',frame=f)
    cam.data.keyframe_insert('lens',frame=f)
    cam.data.keyframe_insert('dof.focus_distance',frame=f)
sc.frame_set(1)
if a.export:
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(a.out/'Comet_R_27.blend'),compress=True)
for f in a.render:
    sc.frame_set(f)
    sc.render.filepath=str(a.out/f'Comet_{f:03d}.png')
    bpy.ops.render.render(write_still=True)
if a.movie:
    sc.render.filepath=str(a.out/'rot'/'frame_')
    bpy.ops.render.render(animation=True)
