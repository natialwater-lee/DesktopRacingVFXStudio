extends RefCounted

# High-Speed Wind v2 (VFX batch 5, 2026-12-18): two wide air sheets that drift back and fade (CORE TEXTURED_SPRITE) plus
# rear air puffs (DETAIL PARTICLE, max 4), only from 71% speed (speed fade floor 0.25), stronger while receiving a
# slipstream. The v1 checks (three streak bands, flank streamlines) went with the v1 shape.

const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const VfxPreviewAssetRegistryModel := preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const VfxPreviewAssetResolverModel := preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")

const TEXTURE_SIZES := {
	"fx.drive_air_sheet_a": Vector2i(64, 153),
	"fx.drive_air_sheet_b": Vector2i(64, 189),
	"fx.drive_air_puff": Vector2i(64, 114),
}


static func run(tests: TestAssert) -> void:
	_test_v2_textures_resolve_without_fallback(tests)
	_test_v2_layer_structure(tests)
	_test_sheets_fade_in_with_speed_and_follow_slipstream(tests)


static func _test_v2_textures_resolve_without_fallback(tests: TestAssert) -> void:
	var all_ok := true
	for asset_id in TEXTURE_SIZES:
		var result: VfxResult = VfxPreviewAssetResolverModel.new(VfxPreviewAssetRegistryModel.new()).resolve(asset_id)
		var texture: Texture2D = result.value.get("texture") as Texture2D if result.success else null
		var image: Image = texture.get_image() if texture != null else null
		all_ok = all_ok and result.success and result.issues.is_empty() \
			and result.value.get("source") == "TEXTURE" and not result.value.get("is_fallback", true) \
			and image != null and image.get_size() == TEXTURE_SIZES[asset_id] \
			and _has_transparent_pixel(image) and _has_visible_pixel(image)
	tests.expect_true(all_ok, "High-Speed Wind v2 resolves both air sheet PNGs and the air puff PNG through the Production Preview catalog without fallback")


static func _test_v2_layer_structure(tests: TestAssert) -> void:
	var data := _preset_data()
	if data.is_empty():
		tests.expect_true(false, "High-Speed Wind v2 structure check requires a contract-valid Preset")
		return
	var phases: Dictionary = data.get("phases", {})
	var loop := _layers_by_id(phases.get("loop", {}).get("layers", []))
	var sheet_l: Dictionary = loop.get("loop.sheet_l", {})
	var sheet_r: Dictionary = loop.get("loop.sheet_r", {})
	var puffs: Dictionary = loop.get("loop.air_puffs", {})
	var puff_parameters: Dictionary = puffs.get("parameters", {})
	tests.expect_true(
		loop.size() == 3
		and phases.get("start", {}).get("layers", []).is_empty()
		and phases.get("end", {}).get("layers", []).is_empty()
		and sheet_l.get("type") == "TEXTURED_SPRITE" and sheet_l.get("importance") == "CORE"
		and sheet_l.get("parameters", {}).get("texture_asset_ref") == "fx.drive_air_sheet_a"
		and sheet_r.get("type") == "TEXTURED_SPRITE" and sheet_r.get("importance") == "CORE"
		and str(sheet_r.get("parameters", {}).get("texture_asset_ref", "")).begins_with("fx.drive_air_sheet_")
		and puffs.get("type") == "PARTICLE" and puffs.get("importance") == "DETAIL"
		and puff_parameters.get("sprite_asset_ref") == "fx.drive_air_puff"
		and int(puff_parameters.get("max_particles", 0)) == 4
		and is_equal_approx(float(puff_parameters.get("emission_rate_per_second", 0.0)), 7.2)
		and float(puff_parameters.get("alpha_end", 1.0)) == 0.0,
		"High-Speed Wind v2 LOOP is two CORE air sheets plus DETAIL air puffs (7.2/s, max 4, fading to 0); START and END draw nothing"
	)


static func _test_sheets_fade_in_with_speed_and_follow_slipstream(tests: TestAssert) -> void:
	var data := _preset_data()
	if data.is_empty():
		tests.expect_true(false, "High-Speed Wind v2 modulation check requires a contract-valid Preset")
		return
	var inputs: Array = data.get("runtime_inputs", [])
	var sources: Array = data.get("runtime_modulation_sources", [])
	var loop := _layers_by_id(data.get("phases", {}).get("loop", {}).get("layers", []))
	var all_ok := inputs.has("speed_normalized") and inputs.has("boost_active") and inputs.has("slipstream_draft") and sources.size() == 4
	for side in ["l", "r"]:
		var modulations := {}
		for modulation in loop.get("loop.sheet_" + side, {}).get("modulations", []):
			modulations[str(modulation.get("id", ""))] = modulation
		var speed: Dictionary = modulations.get("loop.sheet_%s.speed" % side, {})
		var mapping: Dictionary = speed.get("mapping", {})
		all_ok = all_ok and speed.get("target") == "VISUAL_OPACITY_MULTIPLIER" \
			and speed.get("source", {}).get("input") == "speed_normalized" \
			and is_equal_approx(float(mapping.get("input_min", 0.0)), 0.71) and is_equal_approx(float(mapping.get("input_max", 0.0)), 0.92) \
			and is_equal_approx(float(mapping.get("output_min", 0.0)), 0.25) and is_equal_approx(float(mapping.get("output_max", 0.0)), 1.0) \
			and modulations.has("loop.sheet_%s.travel" % side) and modulations.has("loop.sheet_%s.fade" % side) \
			and modulations.get("loop.sheet_%s.draft" % side, {}).get("source", {}).get("input") == "slipstream_draft"
	tests.expect_true(all_ok, "High-Speed Wind v2 air sheets drift back and fade on their own sources, fade in from 71% to 92% speed with a 0.25 floor, and grow with slipstream_draft")


static func _preset_data() -> Dictionary:
	var result: VfxResult = VfxPresetPipelineModel.new().load_and_validate("res://presets/examples/driving.high_speed_wind.vfx.json")
	return result.value.normalized_data if result.success else {}


static func _layers_by_id(layers: Array) -> Dictionary:
	var out := {}
	for layer in layers:
		if layer is Dictionary:
			out[str(layer.get("id", ""))] = layer
	return out


static func _has_transparent_pixel(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a < 1.0:
				return true
	return false


static func _has_visible_pixel(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0:
				return true
	return false
