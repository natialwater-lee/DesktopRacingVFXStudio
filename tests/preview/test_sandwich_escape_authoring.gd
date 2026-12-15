extends RefCounted

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const PATH = "res://presets/examples/talent.sandwich_escape.vfx.json"
const ASSETS := {"fx.wake_arm_l": Vector2i(384, 384), "fx.wake_arm_r": Vector2i(384, 384), "fx.light_beam": Vector2i(128, 512), "fx.air_wave_a": Vector2i(192, 384), "fx.road_glow_yellow": Vector2i(256, 256)}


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
	t.expect_true(ok, "Sandwich Escape resolves its bow wave, beam, push and glow textures without fallback")


static func _check_structure(t: TestAssert, d: Dictionary) -> void:
	var phases: Dictionary = d.get("phases", {})
	var loop := _by_id(phases.loop.layers)
	var start := _by_id(phases.start.layers)
	t.expect_true(d.get("category") == "RACE_TALENT" and d.get("runtime_inputs", []).is_empty() and start.size() == 13 and loop.size() == 8 and phases.end.layers.size() == 3,
		"Sandwich Escape has its own START, LOOP and END")
	var arms: Array = [loop.get("loop.wave_l", {}), loop.get("loop.wave_r", {})]
	t.expect_true(arms.all(func(l: Dictionary) -> bool: return l.get("space_mode") == "VEHICLE_FOLLOW_WORLD_TRAIL") \
		and arms[0].parameters.emission_rate_per_second == arms[1].parameters.emission_rate_per_second \
		and is_equal_approx(arms[0].parameters.direction_degrees + arms[1].parameters.direction_degrees, 360.0), "Sandwich Escape opens a V left on the road, both arms together")
	t.expect_true(["loop.sweep_l", "loop.sweep_r"].all(func(id: String) -> bool:
		return loop.get(id, {}).get("render_plane") == "OVER_VEHICLE" and loop[id].parameters.direction_degrees == 180.0), "Light brushes over the body from nose to tail")


static func _check_export_plan(t: TestAssert) -> void:
	var plan: VfxResult = Export.new().validate_saved_source(PATH)
	var manifest: Dictionary = plan.value.manifest_data() if plan.success else {}
	var ids: Array = manifest.get("asset_dependencies", []).map(func(dependency: Dictionary) -> String: return str(dependency.get("logical_id", "")))
	ids.sort()
	t.expect_true(
		plan.success and ids.size() == 7 and ASSETS.keys().all(func(id: String) -> bool: return id in ids),
		"Sandwich Escape compiles to a package that depends only on its seven textures"
	)


static func _by_id(layers: Array) -> Dictionary:
	var result: Dictionary = {}
	for layer in layers:
		if layer is Dictionary:
			result[str(layer.get("id", ""))] = layer
	return result
