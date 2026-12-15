extends RefCounted

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const PATH = "res://presets/examples/talent.sandwich_escape.vfx.json"
const ASSETS := {
	"fx.sandwich_escape_side_beam_l": Vector2i(128, 512),
	"fx.sandwich_escape_side_beam_r": Vector2i(128, 512),
	"fx.sandwich_escape_path": Vector2i(48, 192),
	"fx.flow_glint": Vector2i(64, 256),
}


static func run(t: TestAssert) -> void:
	_check_assets(t)
	var result: VfxResult = Pipeline.new().load_and_validate(PATH)
	if not result.success:
		t.expect_true(false, "Sandwich Escape requires a valid Preset")
		return
	var d: Dictionary = result.value.normalized_data
	_check_structure(t, d)
	_check_export_plan(t)


static func _check_assets(t: TestAssert) -> void:
	var resolver := AssetResolver.new(AssetRegistry.new())
	var ok := true
	for asset_id in ASSETS:
		var resolved: VfxResult = resolver.resolve(asset_id)
		var texture: Texture2D = resolved.value.get("texture") as Texture2D if resolved.success else null
		ok = ok and resolved.success and not resolved.value.get("is_fallback", true) \
			and texture != null and Vector2i(texture.get_size()) == ASSETS[asset_id]
	t.expect_true(ok, "Sandwich Escape resolves its beam, path and glint textures without fallback")


static func _check_structure(t: TestAssert, d: Dictionary) -> void:
	# Batch 4-A (2026-12-15): two yellow beams run forward along the car sides, mirrored; glints flow along them.
	var phases: Dictionary = d.get("phases", {})
	var ok: bool = d.get("preset_id") == "talent.sandwich_escape" and d.get("category") == "RACE_TALENT" \
		and d.get("lifecycle", {}).get("mode") == "START_LOOP_END" and d.get("runtime_inputs", []).is_empty()
	for phase in ["start", "loop", "end"]:
		var layers: Array = phases.get(phase, {}).get("layers", [])
		var by_id := _by_id(layers)
		ok = ok and layers.size() == 4 and layers.all(func(layer: Dictionary) -> bool:
			return layer.get("blend_mode") == "ADDITIVE" and layer.get("render_plane") == "UNDER_VEHICLE")
		if not (by_id.has(phase + ".beam_l") and by_id.has(phase + ".beam_r")):
			ok = false
			continue
		var left: Array = by_id[phase + ".beam_l"]["transform"]["offset"]
		var right: Array = by_id[phase + ".beam_r"]["transform"]["offset"]
		ok = ok and float(left[0]) < 0.0 and float(left[1]) < 0.0 \
			and is_equal_approx(float(left[0]), -float(right[0])) and is_equal_approx(float(left[1]), float(right[1]))
	t.expect_true(ok, "Sandwich Escape keeps two mirrored forward beams in START, LOOP and END")


static func _check_export_plan(t: TestAssert) -> void:
	var plan: VfxResult = Export.new().validate_saved_source(PATH)
	var manifest: Dictionary = plan.value.manifest_data() if plan.success else {}
	var ids: Array = manifest.get("asset_dependencies", []).map(func(dependency: Dictionary) -> String: return str(dependency.get("logical_id", "")))
	ids.sort()
	t.expect_true(
		plan.success and ids == ["fx.flow_glint", "fx.sandwich_escape_path", "fx.sandwich_escape_side_beam_l", "fx.sandwich_escape_side_beam_r", "fx.talent_impact_aura"],
		"Sandwich Escape compiles to a package that depends only on its beam, path, glint and glow textures"
	)


static func _by_id(layers: Array) -> Dictionary:
	var result: Dictionary = {}
	for layer in layers:
		if layer is Dictionary:
			result[str(layer.get("id", ""))] = layer
	return result
