"""Reusable Blender helpers for the official Eagle Dynamics EDM exporter."""

from .audit_animation import audit_animation
from .audit_collision import audit_collision
from .audit_custom_normals import audit_custom_normals
from .audit_damage import audit_damage_setup
from .audit_materials import audit_materials
from .audit_rotation_axis import audit_connector_axes, audit_rigid_rotation_axis, audit_rotation_axis_parent_states
from .audit_source_format import audit_source_format
from .audit_textures import audit_textures
from .bone_hierarchy import (apply_bone_hierarchy_transfer, audit_bone_hierarchy_motion,
                             compose_action_neutral_pose, fit_bone_hierarchy_interpolation,
                             plan_bone_hierarchy_transfer)
from .constant_material import create_constant_material
from .convert_materials import apply_edm_material_conversion, plan_edm_material_conversion
from .edm_api import create_material_node, find_edm_nodes, inspect_exporter, is_edm_material
from .legacy_source import capture_rig_pose
from .legacy_connectors import plan_legacy_connector_orientations
from .legacy_visibility import apply_legacy_visibility_transfer, plan_legacy_visibility_transfer
from .legacy_uv_shift import apply_legacy_diffuse_shift, plan_legacy_diffuse_shift
from .overwing_vapor import plan_overwing_vapor, read_overwing_vapor, write_overwing_vapor
from .material_graph import (
    apply_edm_texture_assignments,
    apply_prune_inactive_material_nodes,
    plan_edm_texture_assignments,
    plan_prune_inactive_material_nodes,
)
from .preflight_export import preflight_export, smoke_test_export
from .relink_textures import apply_relink, plan_relink, restore_relink
from .scaffold_argument import argument_frame, key_argument, scaffold_argument
from .scaffold_bounds import plan_swept_bounds, scaffold_bounds
from .scaffold_clickable import scaffold_clickable
from .scaffold_collision import scaffold_collision_box, scaffold_collision_line
from .static_snapshot import apply_evaluated_export_snapshot, plan_evaluated_export_snapshot

__all__ = [
    "apply_edm_material_conversion",
    "apply_edm_texture_assignments",
    "apply_evaluated_export_snapshot",
    "apply_legacy_diffuse_shift",
    "apply_legacy_visibility_transfer",
    "apply_bone_hierarchy_transfer",
    "apply_prune_inactive_material_nodes",
    "apply_relink",
    "argument_frame",
    "audit_animation",
    "audit_bone_hierarchy_motion",
    "audit_collision",
    "audit_connector_axes",
    "audit_custom_normals",
    "audit_damage_setup",
    "audit_materials",
    "audit_rigid_rotation_axis",
    "audit_rotation_axis_parent_states",
    "audit_source_format",
    "audit_textures",
    "capture_rig_pose",
    "create_constant_material",
    "create_material_node",
    "compose_action_neutral_pose",
    "find_edm_nodes",
    "fit_bone_hierarchy_interpolation",
    "inspect_exporter",
    "is_edm_material",
    "key_argument",
    "plan_edm_material_conversion",
    "plan_edm_texture_assignments",
    "plan_evaluated_export_snapshot",
    "plan_legacy_connector_orientations",
    "plan_legacy_visibility_transfer",
    "plan_overwing_vapor",
    "plan_bone_hierarchy_transfer",
    "plan_legacy_diffuse_shift",
    "plan_prune_inactive_material_nodes",
    "plan_relink",
    "plan_swept_bounds",
    "preflight_export",
    "read_overwing_vapor",
    "restore_relink",
    "scaffold_argument",
    "scaffold_bounds",
    "scaffold_clickable",
    "scaffold_collision_box",
    "scaffold_collision_line",
    "smoke_test_export",
    "write_overwing_vapor",
]
