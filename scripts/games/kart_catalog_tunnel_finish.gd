extends RefCounted
## Finishes two observed, untextured adventure vaults without adding geometry,
## light sources or drawing passes. The original vertex palette is preserved.
const SURFACE = preload("res://assets/shaders/kart_catalog_tunnel_surface.gdshader")
const REVISION: String = "20261129-tunnel-surface1"
const META: StringName = &"catalog_tunnel_finish"
const PROFILES: Dictionary = {
	"jungle_temple": {"masonry": true, "relief_metres": 0.026, "roughness": 0.88},
	"crystal_canyon": {"masonry": false, "relief_metres": 0.021, "roughness": 0.86},
}


static func apply(vault: MeshInstance3D, track_id: String, low_detail: bool) -> bool:
	if not PROFILES.has(track_id):
		return false
	if vault == null or vault.mesh == null or str(vault.name) != "ContinuousInnerVault":
		push_error("Catalog tunnel finish requires the existing ContinuousInnerVault.")
		return false
	var profile: Dictionary = PROFILES[track_id]
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("masonry", bool(profile.masonry))
	material.set_shader_parameter("fine_detail", not low_detail)
	material.set_shader_parameter("relief_metres", float(profile.relief_metres))
	material.set_shader_parameter("surface_roughness", float(profile.roughness))
	vault.material_override = material
	vault.set_meta(META, {"revision": REVISION, "track": track_id,
		"uv_unit": "road and vault metres", "profile": profile.duplicate(true),
		"low_detail": low_detail, "geometry_changed": false,
		"warning_materials_changed": false, "additional_draw_passes": 0,
		"status": "RENDER_REVIEW_PENDING"})
	return true
