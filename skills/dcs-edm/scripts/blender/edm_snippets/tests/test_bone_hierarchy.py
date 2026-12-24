"""Blender integration fixture for edm_snippets bone-local motion and nested arguments."""

import os
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(os.environ['OPSDCS_ROOT']) / 'skills/dcs-edm/scripts/blender'))
import edm_snippets as edm
from edm_snippets.legacy_source import set_frame, set_rig_pose

bpy.ops.wm.read_homefile(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
armature = bpy.data.armatures.new('Fixture_Bones')
rig = bpy.data.objects.new('Fixture_Rig', armature)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
root = armature.edit_bones.new('Root')
root.head, root.tail = (1.5, .2, .3), (1.5, .2, 1.3)
child = armature.edit_bones.new('Child')
child.head, child.tail = (2.1, .2, .6), (2.1, .2, 1.6)
child.parent = root
bpy.ops.object.mode_set(mode='OBJECT')
rig.select_set(False)

mesh = bpy.data.meshes.new('Fixture_Surface')
mesh.from_pydata([(0, -.15, -.15), (0, .15, -.15), (0, .15, .15), (0, -.15, .15),
                  (.5, -.15, -.15), (.5, .15, -.15), (.5, .15, .15), (.5, -.15, .15)],
                 [], [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1),
                      (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
mesh.uv_layers.new(name='UVMap')
edm.create_constant_material('Fixture_Material', (.7, .7, .7))
mesh.materials.append(bpy.data.materials['Fixture_Material'])
source = bpy.data.objects.new('Fixture_Panel', mesh)
scene.collection.objects.link(source)
source.parent = rig
source.parent_type = 'BONE'
source.parent_bone = 'Child'
source.location = (0, .1, .1)

root_pose = rig.pose.bones['Root']
child_pose = rig.pose.bones['Child']
root_pose.rotation_mode = child_pose.rotation_mode = 'QUATERNION'
for frame, angle in ((0, 0), (100, 0), (200, 90)):
    root_pose.rotation_quaternion = Quaternion((0, 1, 0), __import__('math').radians(angle))
    root_pose.keyframe_insert(data_path='rotation_quaternion', frame=frame)
rig.animation_data.action.name = 'Root_Rotation'
rig.animation_data.action.use_fake_user = True
rig.animation_data.action = None
for frame, distance in ((0, 0), (100, 0), (200, .8)):
    root_pose.location = (distance, 0, 0)
    root_pose.keyframe_insert(data_path='location', frame=frame)
rig.animation_data.action.name = 'Root_Extension'
rig.animation_data.action.use_fake_user = True
rig.animation_data.action = None
for frame, size in ((0, 0), (100, 0), (200, 1)):
    child_pose.scale = (size,) * 3
    child_pose.keyframe_insert(data_path='scale', frame=frame)
rig.animation_data.action.name = 'Child_Inflation'
rig.animation_data.action.use_fake_user = True
rig.animation_data.action = None
child_pose.scale = (1, 1, 1)
root_pose.location = (0, 0, 0)
root_pose.rotation_quaternion = (1, 0, 0, 0)
set_frame(100)

actions = {'Root_Rotation': 0, 'Root_Extension': 35, 'Child_Inflation': 35}
neutral = edm.compose_action_neutral_pose(
    rig, actions, base_pose=edm.capture_rig_pose(rig),
    reference_frames={'Child_Inflation': 200})
set_rig_pose(rig, neutral)
set_frame(100)
export = bpy.data.collections.new('EXPORT')
scene.collection.children.link(export)
snapshot = edm.plan_evaluated_export_snapshot([source], axis_matrix=Matrix.Identity(4),
                                              name_prefix='NEW_')
assert snapshot['counts'] == {'ready': 1, 'invalid': 0}, snapshot
edm.apply_evaluated_export_snapshot(snapshot, export)
plan = edm.plan_bone_hierarchy_transfer(
    rig, {'Fixture_Panel': 'NEW_Fixture_Panel'}, actions,
    neutral_pose=neutral, axis_matrix=Matrix.Identity(4),
    action_order={'Root': ('Root_Rotation', 'Root_Extension')},
    reference_frames={'Child_Inflation': 200},
    minimum_scales={'Child_Inflation': .001})
assert not plan['issues'] and plan['counts'] == {'bindings': 1, 'bones': 2, 'actions': 3}, plan
edm.apply_bone_hierarchy_transfer(plan, export)
fit = edm.fit_bone_hierarchy_interpolation(
    plan, neutral, axis_matrix=Matrix.Identity(4),
    frames=tuple(float(f) for f in range(0, 201, 2)), tolerance=.01)
assert fit['max_error_m'] <= .01, fit
comparison = edm.audit_bone_hierarchy_motion(
    plan, neutral, axis_matrix=Matrix.Identity(4),
    frames=(0, 25, 50, 75, 100, 125, 150, 175, 200), tolerance=.02)
assert comparison['ready'], comparison
assert bpy.data.objects['BONE_Child'].parent == bpy.data.objects['CTRL_35_Root_1']
assert bpy.data.objects['CTRL_35_Child_0'].parent == bpy.data.objects['BONE_Child']

# A parented roll keyed with an identity *absolute* quaternion would rotate
# its child at argument zero. Require the caller to preserve the parent basis.
scene.frame_set(100)
try:
    edm.scaffold_argument(
        export, 'CTRL_77_Invalid_Probe', 77, 'Invalid_Probe', 'rotation_quaternion',
        {-1: (0, 0, 1, 0), 0: (1, 0, 0, 0), 1: (0, 0, 1, 0)},
        pivot_world=(2.1, .2, .6), parent=bpy.data.objects['BONE_Root'],
        children=(bpy.data.objects['NEW_Fixture_Panel'],))
except ValueError as exc:
    assert 'Absolute neutral quaternion' in str(exc), str(exc)
else:
    raise AssertionError('Wrong parented neutral quaternion was not rejected')
probe = bpy.data.objects.new('Neutral_Geometry_Probe', None)
export.objects.link(probe)
probe.location = (2.3, .3, .7)
bpy.context.view_layer.update()  # matrix_world of a new object is stale
world = probe.matrix_world.copy()
roll = edm.scaffold_argument(
    export, 'CTRL_77_Parent_Offset_Probe', 77, 'Parent_Offset_Probe', 'rotation_quaternion',
    {-1: (0, 0, 1, 0), 0: (1, 0, 0, 0), 1: (0, 0, 1, 0)},
    pivot_world=(2.1, .2, .6), parent=bpy.data.objects['BONE_Root'],
    children=(probe,), rotation_space='PARENT')
scene.frame_set(100)
assert max(abs(probe.matrix_world[i][j] - world[i][j])
           for i in range(4) for j in range(4)) < 1e-4, roll
bpy.data.objects.remove(probe, do_unlink=True)
bpy.data.objects.remove(bpy.data.objects[roll['object']], do_unlink=True)

# Keep only converted geometry in the export view layer.
scene.frame_set(100)
scene.collection.objects.unlink(source)
scene.collection.objects.unlink(rig)
edm.scaffold_bounds(export, 'Fixture_Bounds',
                    edm.plan_swept_bounds([bpy.data.objects['NEW_Fixture_Panel']], (0, 100, 200), padding=.1))
destination = Path(tempfile.gettempdir()) / 'opencode/bone-hierarchy-fixture.edm'
try:
    bad = bpy.data.objects.new('Singular_Animated_Probe', None)
    export.objects.link(bad)
    for frame, size in ((100, 0), (200, 1)):
        bad.scale = (size,) * 3
        bad.keyframe_insert(data_path='scale', frame=frame)
    bad.animation_data.action.name = '99_Singular_Probe'
    scene.frame_set(100)
    blocked = edm.preflight_export(str(destination), overwrite=True)
    assert not blocked['ready'] and any(i['code'] == 'SINGULAR_ANIMATED_BASIS'
                                        for i in blocked['issues']), blocked
    bpy.data.objects.remove(bad, do_unlink=True)
    scene.frame_set(100)
    report = edm.smoke_test_export(str(destination), overwrite=True)
    assert report['result'] == 'FINISHED', report
    assert report['preflight']['audits']['animation']['counts']['error'] == 0, report
    assert any(i['code'] == 'NESTED_SAME_ARGUMENT_VERIFY_RUNTIME'
               for i in report['preflight']['issues']), report
    print('BONE_TREE_FIXTURE_OK', plan['counts'], fit['added'], comparison['max_error_m'], report['size'])
finally:
    destination.unlink(missing_ok=True)
