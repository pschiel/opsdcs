"""Starbase Pad A: launch tower (Mechazilla) and orbital launch mount.

Run in a fresh Blender 4.5 with the official EDM exporter and OPSDCS_ROOT set, e.g.
    blender -b --python Mods/aircraft/spacex/Shapes/Sources/build_mechazilla.py
Writes Shapes/Mechazilla_Tower.edm (collection EXPORT/TOWER) and Shapes/Mechazilla_Pad.edm
(EXPORT/PAD, mount centred on its origin). Both have a detailed LOD up to 1600 m and a
simple one up to 40 km; the collision shells TOWER_BODY and PAD_DECK are in the detailed LOD.
Tower arguments: 0 lift (-1 = 24.35 m, 0 = 124.35 m ship stacking pose, +1 = 136.35 m),
1 arms open (0 parallel, 1 = 28 deg out), 2 ship quick disconnect (0 stowed, 1 servicing).

Optional preview: with MECHAZILLA_PREVIEW set to a .blend path (outside the repository),
the script also saves an "Operate_Tower" scene there with slider controls and the booster
and ship linked from SUPERHEAVY_SOURCE (see README.md) for fit checks.
"""
import math, os, sys
from pathlib import Path
import bpy
from mathutils import Vector, Quaternion
MOD = Path(os.environ["OPSDCS_ROOT"]) / "Mods/aircraft/spacex"
assert not bpy.data.filepath, 'Build in a fresh Blender process'
sys.path.insert(0, str(MOD.parents[2] / "skills/dcs-edm/scripts/blender"))
import edm_snippets as edm
from math import sin, cos, pi
s=bpy.data.scenes.new('Starbase_Pad_A')
bpy.context.window.scene=s
def collection(name, parent):
    c=bpy.data.collections.new(name); parent.children.link(c); return c
export=collection('EXPORT',s.collection)
colors=[('Frame',(.085,.102,.116)),('Bracing',(.15,.166,.177)),('Sheathing',(.39,.42,.42)),('Concrete',(.32,.30,.27)),('Pipes',(.64,.65,.61)),('Cable',(.032,.039,.043)),('Safety',(.63,.32,.055)),('Seal',(.15,.117,.093))]
mats=[]
for name,c in colors:
    m=bpy.data.materials[edm.create_constant_material('MZ_'+name,(*c,1))['name']]
    m.diffuse_color=(*c,1); mats.append(m)
V=Vector
verts=[]; faces=[]; mids=[]
def skin(a,b,m,cap=True):
    k=len(verts); n=len(a); verts.extend(a); verts.extend(b)
    for j in range(n):
        t=(j+1)%n; faces.append((k+j,k+t,k+n+t,k+n+j)); mids.append(m)
    if cap: faces.extend([tuple(range(k+n-1,k-1,-1)),tuple(range(k+n,k+2*n))]); mids.extend([m,m])
def beam(a,b,w,h=None,m=0,n=4):
    a,b=V(a),V(b); d=(b-a).normalized()
    u=V((0,0,1)).cross(d) if abs(d.z)<.999 else V((1,0,0))
    u.normalize(); v=d.cross(u); h=w if h is None else h
    if n==4: offsets=[u*(w*x/2)+v*(h*y/2) for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))]
    else: offsets=[(u*cos(2*pi*j/n)*w+v*sin(2*pi*j/n)*h)/2 for j in range(n)]
    skin([a+o for o in offsets],[b+o for o in offsets],m)
def box(x,y,z,w,d,h,m=0): beam((x,y,z),(x,y,z+h),w,d,m)
def pipe(a,b,diam,m=4,n=10): beam(a,b,diam,diam,m,n)
def ring(x,y,z,r,inner,h,m,n=64):
    # Four continuous surface strips, open through the centre.
    k=len(verts)
    for rr,zz in ((r,z),(r,z+h),(inner,z+h),(inner,z)):
        verts.extend([(x+rr*cos(j*2*pi/n),y+rr*sin(j*2*pi/n),zz) for j in range(n)])
    for i in range(4):
        for j in range(n):
            a=k+i*n+j; b=k+i*n+(j+1)%n; c=k+((i+1)%4)*n
            faces.append((a,b,c+(j+1)%n,c+j)); mids.append(m)
def flush(name,pivot=(0,0,0)):
    mesh=bpy.data.meshes.new(name); p=V(pivot)
    mesh.from_pydata([V(v)-p for v in verts],[],faces); mesh.update()
    used=sorted(set(mids))
    for i in used: mesh.materials.append(mats[i])
    mesh.polygons.foreach_set('material_index',[used.index(i) for i in mids])
    uv=mesh.uv_layers.new(); values=[]
    for f in mesh.polygons:
        axis=max(range(3),key=lambda i:abs(f.normal[i]))
        for j in f.vertices:
            co=mesh.vertices[j].co; values.extend((co[(axis+1)%3]/8,co[(axis+2)%3]/8))
    uv.data.foreach_set('uv',values)
    ob=bpy.data.objects.new(name,mesh); col.objects.link(ob); ob.location=p
    verts.clear(); faces.clear(); mids.clear(); return ob
def railing(a,b):
    a,b=V(a),V(b); h=V((0,0,1)); count=math.ceil((b-a).length/2)
    for j in range(count+1):
        p=a.lerp(b,j/count); beam(p,p+h,.055,m=1)
    for z in (.53,1): beam(a+h*z,b+h*z,.06,m=1)
def build(detail):
    # Pad grade is z=0. Working vehicle origin is (28,0,20).
    box(0,0,0,15,15,.75,3); box(0,0,.75,13.6,13.6,8.75,2)
    box(-8,0,0,4.2,10,5.3,2)
    if detail:
        for side in (-1,1):
            for j in range(-5,6): box(j,side*6.82,1,.05,.08,8.3,1)
        for y in (-3.4,3.4): box(6.83,y,.75,.08,2.7,4.1,5)
    flush('Base')
    corners=[(-6,-6),(6,-6),(6,6),(-6,6)]
    for x,y in corners: box(x,y,9.5,1.12,1.12,132,0)
    for k in range(18):
        z=9.5+k*7.15
        for i,(x,y) in enumerate(corners):
            X,Y=corners[(i+1)%4]; mid=((x+X)/2,(y+Y)/2,z+.25)
            beam((x,y,z),(X,Y,z),.45,.55,1)
            for P in [(x,y,z+7.15),(X,Y,z+7.15)]: beam(mid,P,.43,.58,1)
    for x,y in corners:
        if x>0 or y<0: box(x+.57,y,9,.18,.55,129,2)
    flush('Tower_Truss')
    # Landings and switchback staircase visible through the open faces.
    for k in range(36):
        z=9.5+k*3.575; lr=(-1)**k
        box(-2.4,lr*2.8,z,2.8,1.3,.15,1)
        xx=-2.4+lr*.68
        for off in (-.6,.6):
            beam((xx+off,lr*2.8,z),(xx+off,-lr*2.8,z+3.575),.12,.20,1)
        if detail:
            for j in range(18): box(xx,lr*(2.8-5.6*j/18),z+j*3.575/18,1.24,.32,.09,2)
            railing((xx+.6,lr*2.8,z),(xx+.6,-lr*2.8,z+3.575))
    box(-4.5,3.6,9,1.65,1.6,128,1)
    for j,d in enumerate((.88,.59,.39,.22)): pipe((-4+j*1.35,-4,8),(-4+j*1.35,-4,95-j*1.2),d,4)
    flush('Access_and_Services')
    for x,y in corners:
        for z in (138.2,142.3):
            X,Y=corners[(corners.index((x,y))+1)%4]; beam((x,y,z),(X,Y,z),.7,.95)
            if detail and z>140: railing((x,y,z+.5),(X,Y,z+.5))
    for y in (-5,-2,2,5): beam((-6,y,139),(8.5,y,139),.55,1)
    for j in range(5):
        y=-1.8+j*.85; pipe((7,y,140),(7,y+.58,140),2.8,1,16)
    pipe((0,0,142.7),(0,0,146),.12,4)
    flush('Crown_and_Hoist')
    for j in range(5):
        y=-1.8+j*.85
        pipe((7.95,y,139.8),(7.95,y,82),.10,5,6)
    ropes=flush('Hoist_Falls',(7.95,0,139.8))
    for z in (71,82):
        for a,b in [((-6.9,-6.9),(7.3,-6.9)),((7.3,-6.9),(7.3,6.9)),((7.3,6.9),(-6.9,6.9))]:
            beam((*a,z),(*b,z),.9,1.1)
        for x,y in ((-6.6,-6.6),(6.6,-6.6),(6.6,6.6)):
            box(x,y,z-.7,1.65,1.65,1.8,1)
    for y in (-7,7):
        beam((7,y,71),(7,y,82),.9)
        beam((-6.8,y,82),(7,y,71),.65)
        beam((7,y,71),(9,0,82),.75)
    for side in (-1,1):
        for z in (71,82):
            beam((7.3,side*6.9,z),(8.5,side*5.95-.165,z),.85,1.1)
    carriage=flush('Carriage',(7,0,71))
    prefix=f'L{idx}_'
    lift=prefix+'Lift'
    # Neutral/default = stacked ship handling pose, all units metres.
    carriage.location.z+=42
    bpy.context.view_layer.update()
    def control(name,arg,prop,keys,pivot,obj,parent=None):
        edm.scaffold_argument(col,prefix+name,arg,prefix+name,prop,keys,
            pivot_world=pivot,children=[obj],parent=parent,
            rotation_space='PARENT' if parent and prop=='rotation_quaternion' else 'ABSOLUTE')
        return bpy.data.objects[prefix+name]
    hoist=control('Lift',0,'location',{-1:(0,0,-100),0:(0,0,0),1:(0,0,12)},(7,0,113),carriage)
    ropes.scale.z=(139.8-124)/57.8
    bpy.context.view_layer.update()
    control('Rope_Length',0,'scale',{v:(1,1,(139.8-z)/(139.8-124)) for v,z in [(-1,24),(0,124),(1,136)]},(7.95,0,139.8),ropes)
    for side in (-1,1):
        def A(t,w,z): return (8.5+t,side*(5.95+w)-.165,z+42)
        for z in (77,82):
            for w in (-.65,.65): pipe(A(0,w,z),A(35,w,z),.40,0)
        for j in range(7):
            t=j*5
            for w in (-.65,.65):
                pipe(A(t,w,77 if j%2==0 else 82),A(t+5,w,82 if j%2==0 else 77),.31,1)
            beam(A(t,-.65,82),A(t,.65,82),.22)
        for w in (-.65,.65):
            pipe(A(0,w,71),A(13,w,77),.56); pipe(A(35,w,77),A(35,w,82),.36)
        beam(A(7,0,82.35),A(34,0,82.35),.83,.48,2)
        for t in (10,29): beam(A(t,0,82.63),A(t+1.6,0,82.63),.9,.35,7)
        pipe(A(0,0,70.8),A(0,0,83),1.25,1)
        # Inboard saddle pads below the forward flaps. Locally stepped rail
        # ends keep the rest of the arm outside the vehicle skin.
        beam(A(17,-.85,82.25),A(22,-.85,82.25),.7,.50,2)
        beam(A(18.6,-1.22,82.45),A(20.8,-1.22,82.45),.24,.5,7)
        for t in (1,3,5,7,9,11,13,15,17,19,21,23,25,27,29,31,33):
            beam(A(t,.65,82.2),A(t,.65,83.15),.06,m=1)
        beam(A(1,.65,83.15),A(33,.65,83.15),.065,m=1)
        arm=flush('Chopstick_'+('L' if side>0 else 'R'),A(0,0,77))
        name='Grip_'+('L' if side>0 else 'R')
        control(name,1,'rotation_quaternion',{v:tuple(Quaternion((0,0,1),math.radians(side*28*v))) for v in (0,1)},A(0,0,77),arm,hoist)
    # Independent QD at the base of the ship, above the carriage in this pose.
    for y in (-2.3,.1):
        for z in (90.3,93): beam((6.5,y,z),(23,y,z),.36,.43)
        for j in range(5):
            beam((6.5+j*3.3,y,90.3 if j%2==0 else 93),(9.8+j*3.3,y,93 if j%2==0 else 90.3),.24)
        beam((6.5,y,85),(16,y,90.3),.56)
    box(14.7,-1.1,92.9,16.5,2.55,.2,1)
    for y in (-1.8,-.8): pipe((6,y,93.6),(23,y,93.6),.48,4)
    box(23.15,-1.1,92.4,.6,2.1,2.1,2)
    if detail: railing((6.6,.1,93.1),(23,.1,93.1))
    # Rotating yokes connect both sides of the boom to its vertical kingpin.
    for z in (85,90.3,93):
        beam((6.5,-2.3,z),(6.5,.1,z),.68,.55,1)
    pipe((6.5,-1.1,84.3),(6.5,-1.1,93.65),.84,2,16)
    qd=flush('Ship_QD',(6.5,-1.1,90))
    # Offset the root to the mount-side corner, but keep the head in place.
    for v in qd.data.vertices:
        v.co.y-=7.5*max(0,min(1,1-v.co.x/16.65))
        v.co.y+=7.5
    qd.location.y-=7.5
    bpy.context.view_layer.update()
    # arg 0 (what DCS shows on the ground unit) = stowed, so the arm stays clear of a catch; 1 = servicing.
    control('QD_Swing',2,'rotation_quaternion',{v:tuple(Quaternion((0,0,1),math.radians(-98*(1-v)))) for v in (0,1)},qd.location,qd)
    # Fixed outboard bearing brackets. Anchor the short cantilevers in the
    # corner column and tie back into the adjacent horizontal truss.
    for h in (84.6,91.75):
        box(6,-6,h-1.6,1.4,1.4,2.05,0)
        beam((6,-6,h),(6.5,-8.6,h),.74,.58,0)
        beam((6,-6,h-1.55),(6.5,-8.6,h),.48,.52,1)
        beam((3,-6,h),(6.5,-8.6,h),.38,.4,1)
        beam((3,-6,h),(6,-6,h),.48,.48,0)
        ring(6.5,-8.6,h-.28,.74,.43,.56,2,20)
    flush('QD_Tower_Bearing_Frame')
    for j in range(6):
        a=j*pi/3; x,y=cos(a),sin(a)
        box(28+8.3*x,8.3*y,0,3.6,3.6,.7,3)
        pipe((28+8.3*x,8.3*y,.65),(28+6.6*x,6.6*y,17),2.4,2,16)
    ring(28,0,16.5,8.7,5,3.5,2); ring(28,0,16.8,8.83,8.55,.24,0)
    ring(28,0,18.6,8.82,8.55,.16,1)
    if detail:
        for j in range(48):
            a=j*pi/24; pipe((28+8.70*cos(a),8.70*sin(a),17),(28+8.70*cos(a),8.70*sin(a),20),.12,1,6)
        for j in range(20):
            a=j*pi/10; beam((28+4.85*cos(a),4.85*sin(a),19.86),(28+5.85*cos(a),5.85*sin(a),19.86),.45,.25,0)
    flush('Orbital_Launch_Mount',(28,0,0))
for idx,dist in enumerate((1600,40000)):
    col=collection(f'LOD_{idx}_{dist}',export)
    s.frame_set(100)
    build(not idx)
bpy.context.view_layer.update()
stats={}
for c in export.children:
    vs=ts=0
    for ob in c.objects:
        if ob.type!='MESH': continue
        me=ob.data; me.calc_loop_triangles(); vs+=len(me.vertices); ts+=len(me.loop_triangles)
    stats[c.name]=(vs,ts)
assert sum(t for v,t in stats.values())<1000000
print('LOD (vertices, triangles):',stats)

# Steel RoughMet (R = AO, G = roughness, B = metallic): constant 4x4 maps in Textures/.
for name,finish in (('Frame','Gunmetal'),('Bracing','Gunmetal'),('Cable','Gunmetal'),('Pipes','BrightSteel'),('Sheathing','Galvanized')):
    m=bpy.data.materials['MZ_'+name]
    shader=next(n for n in m.node_tree.nodes if n.bl_idname=='EdmDefaultShaderNodeType')
    path=MOD/'Textures'/f'MZ_RM_{finish}.png'
    image=bpy.data.images.get(path.name) or bpy.data.images.load(str(path))
    image.colorspace_settings.name='Non-Color'
    node=m.node_tree.nodes.new('ShaderNodeTexImage'); node.name='EDM_RoughMet_Non_Color'; node.image=image
    m.node_tree.links.new(node.outputs['Color'],shader.inputs['RoughMet (Non-Color)'])

# Two EDMs: TOWER keeps the tower in pad coordinates; PAD gets the launch mount centred on
# its own origin (the mission places it 28 m from the tower). Each tower LOD hangs under one
# root empty; the collision shells are in the detailed LODs only.
tower=collection('TOWER',export); pad=collection('PAD',export)
for idx,dist in enumerate((1600,40000)):
    lod=bpy.data.collections[f'LOD_{idx}_{dist}']
    export.children.unlink(lod); tower.children.link(lod)
    pad_lod=collection(f'LOD_{10+idx}_{dist}',pad)
    mount=bpy.data.objects['Orbital_Launch_Mount'+('.001' if idx else '')]
    lod.objects.unlink(mount); pad_lod.objects.link(mount); mount.location=(0,0,0)
    root_empty=bpy.data.objects.new(f'Tower_Root_L{idx}',None); lod.objects.link(root_empty)
    for ob in list(lod.objects):
        if ob is not root_empty and ob.parent is None: ob.parent=root_empty
    if idx==0:
        edm.scaffold_collision_box(lod,'TOWER_BODY',(-6.8,-6.8,0),(6.8,6.8,143))
        # Arm shells (catch test): the arm body in the stacking pose (lift arg 0), without the inboard
        # saddle pads, parented to the grip control so they follow lift and grip.
        for side,tag in ((1,'L'),(-1,'R')):
            ys=sorted((side*(5.95-.85)-.165,side*(5.95+.85)-.165))
            edm.scaffold_collision_box(lod,'ARM_'+tag,(8.3,ys[0],118.6),(43.9,ys[1],124.59))  # top = rail top
            shell=bpy.data.objects['ARM_'+tag]; grip=bpy.data.objects['L0_Grip_'+tag]
            bpy.context.view_layer.update()
            shell.parent=grip; shell.matrix_parent_inverse=grip.matrix_world.inverted()
        # Deck of the mount: 24-sided disc, radius 8.7 m, z 19.4..20.
        n=24; r=8.7
        deck=[(r*cos(2*pi*j/n),r*sin(2*pi*j/n),z) for z in (19.4,20.0) for j in range(n)]+[(0,0,19.4),(0,0,20.0)]
        deck_faces=[]
        for j in range(n):
            k=(j+1)%n; deck_faces+=[(j,k,n+k,n+j),(2*n,k,j),(2*n+1,n+j,n+k)]
        me=bpy.data.meshes.new('PAD_DECK'); me.from_pydata(deck,[],deck_faces); me.update()
        shell=bpy.data.objects.new('PAD_DECK',me); pad_lod.objects.link(shell)
        shell.EDMProps.SPECIAL_TYPE='COLLISION_SHELL'
bpy.context.view_layer.update()

s.name='EDM_Export'
s['Vehicle placement']='Booster origin (28, 0, 20) m; B9/S25 interface Z=89.947 m'
s.frame_set(100)
parts=bpy.context.view_layer.layer_collection.children['EXPORT'].children
for part,file in (('TOWER','Mechazilla_Tower.edm'),('PAD','Mechazilla_Pad.edm')):
    for layer in parts: layer.exclude=layer.name!=part
    path=MOD/'Shapes'/file
    bpy.ops.edm.export(filepath=str(path),check_existing=False)
    assert path.stat().st_size>1024
    print('EXPORTED',path,path.stat().st_size)
for layer in parts: layer.exclude=False

preview_path=os.environ.get('MECHAZILLA_PREVIEW')
if not preview_path:
    raise SystemExit
# Preview (not exported): independent sliders in a separate scene, sharing tower mesh data
# with the export rig. The export scene keeps its native argument Actions.
for c in ('LOD_1_40000','LOD_11_40000'):
    for ob in bpy.data.collections[c].objects: ob.hide_set(True)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active; sp.clip_end=5000
            sp.region_3d.view_rotation=V((-.93,1.75,-.52)).to_track_quat('-Z','Y')
            sp.region_3d.view_location=(9,0,72); sp.region_3d.view_distance=235
            sp.shading.color_type=next(i.identifier for i in sp.shading.bl_rna.properties['color_type'].enum_items if i.identifier.lower()=='material')
            sp.overlay.show_floor=False; sp.overlay.show_axis_x=False; sp.overlay.show_axis_y=False
            sp.shading.show_cavity=True
preview=bpy.data.scenes.new('Operate_Tower')
bpy.context.window.scene=preview
rig=bpy.data.objects.new('Tower_Controls',None)
preview.collection.objects.link(rig); rig.location=(0,0,115)
for key,lo,hi,desc in [('Lift',-1,1,'-1 low; 0 Ship 25 stacking pose; 1 high'),('Open',0,1,'0 parallel; 1 fully open'),('QD_Stow',0,1,'0 servicing; 1 clear for transit')]:
    rig[key]=0.; rig.id_properties_ui(key).update(min=lo,max=hi,description=desc)
def drive(ob,path,i,key,expr):
    d=ob.driver_add(path,i).driver; var=d.variables.new(); var.name='u'
    var.targets[0].id=rig; var.targets[0].data_path='["'+key+'"]'; d.expression=expr
copy={}
for ob in list(bpy.data.collections['LOD_0_1600'].objects)+list(bpy.data.collections['LOD_10_1600'].objects):
    if ob.type=='MESH' and ob.EDMProps.SPECIAL_TYPE=='COLLISION_SHELL': continue
    du=ob.copy(); du.animation_data_clear(); du.name='Preview_'+ob.name
    preview.collection.objects.link(du); copy[ob]=du
    if ob.name=='Orbital_Launch_Mount': du.location=(28,0,0)
for ob,du in copy.items():
    if ob.parent in copy: du.parent=copy[ob.parent]
    if ob.name=='L0_Lift': drive(du,'location',2,'Lift','113+min(u,0)*100+max(u,0)*12')
    if ob.name=='L0_Rope_Length': drive(du,'scale',2,'Lift','1-(min(u,0)*100+max(u,0)*12)/15.8')
    for name,angle,key in [('L0_Grip_L',28,'Open'),('L0_Grip_R',-28,'Open'),('L0_QD_Swing',-98,'QD_Stow')]:
        if ob.name==name:
            du.rotation_mode='XYZ'; drive(du,'rotation_euler',2,key,f'u*{math.radians(angle)}')
# Link (do not copy or export) booster and ship from the download, in their shared
# authoring coordinates, split by name as in build_booster_9.py (the rest is the ship).
# One instance per stage applies the same nonuniform unit conversion as the vehicle builds.
source=os.environ.get('SUPERHEAVY_SOURCE') or 'D:/Blender/Aircraft/SpaceX Starship Ship S25 & Booster 9/source/Starship S25 B9 V4.blend'
if source:
    with bpy.data.libraries.load(source,link=True) as (data,out):
        out.objects=list(data.objects)
    meshes=[o for o in out.objects if o and o.type=='MESH']
    booster={'Superheavy V4'}|{'Gridfin'+(f'.{i:03d}' if i else '') for i in range(4)}|{f'Raptor 2 Engine.{i:03d}' for i in range(3,16)}
    for stage in ('B9','S25'):
        group=bpy.data.collections.new(stage+'_Source')
        for o in meshes:
            if (o.name in booster)==(stage=='B9'): group.objects.link(o)
        refs=collection(stage+'_Fit_Reference',preview.collection)
        inst=bpy.data.objects.new(stage+'_Gauge',None); refs.objects.link(inst)
        inst.instance_type='COLLECTION'; inst.instance_collection=group
        inst.scale=(5,5,70/13.27); inst.location=(28,0,20+.60*70/13.27)
        if stage=='S25':
            rig['Lift_Ship']=False
            rig.id_properties_ui('Lift_Ship').update(description='Carry the reference ship when lifting from the stacking pose')
            drive(inst,'location',2,'Lift',f'{inst.location.z}+carry*(min(u,0)*100+max(u,0)*12)')
            var=inst.animation_data.drivers[0].driver.variables.new();var.name='carry';var.targets[0].id=rig;var.targets[0].data_path='["Lift_Ship"]'
bpy.context.view_layer.objects.active=rig; rig.select_set(True)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D': area.spaces.active.overlay.show_extras=False
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=preview_path,compress=True)
print('PREVIEW',preview_path)
