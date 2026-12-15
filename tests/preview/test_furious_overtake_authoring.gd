extends RefCounted

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const PATH = "res://presets/examples/talent.furious_overtake.vfx.json"
const FLOW_PATH = "res://presets/examples/talent.furious_overtake_flow.vfx.json"
const ASSETS := {
	"fx.road_glow_red": Vector2i(256, 256),
	"fx.energy_streak_a": Vector2i(128, 512),
	"fx.energy_streak_b": Vector2i(128, 512),
	"fx.energy_streak_c": Vector2i(128, 512),
	"fx.energy_mist_a": Vector2i(256, 256),
}


static func run(t: TestAssert) -> void:
	_check_assets(t)
	var result: VfxResult = Pipeline.new().load_and_validate(PATH)
	if not result.success:
		t.expect_true(false, "Furious Overtake requires a valid Preset")
		return
	var d: Dictionary = result.value.normalized_data
	_check_structure(t, d)
	_check_flow(t)
	_check_export_plan(t)


static func _check_assets(t: TestAssert) -> void:
	var resolver := AssetResolver.new(AssetRegistry.new())
	var ok := true
	for asset_id in ASSETS:
		var resolved: VfxResult = resolver.resolve(asset_id)
		var texture: Texture2D = resolved.value.get("texture") as Texture2D if resolved.success else null
		ok = ok and resolved.success and not resolved.value.get("is_fallback", true) \
			and texture != null and Vector2i(texture.get_size()) == ASSETS[asset_id]
	t.expect_true(ok, "Furious Overtake resolves its streak, mist and glow textures without fallback")


static func _check_structure(t: TestAssert, d: Dictionary) -> void:
	var phases: Dictionary = d.get("phases", {})
	var loop := _by_id(phases.get("loop", {}).get("layers", []))
	t.expect_true(d.get("preset_id") == "talent.furious_overtake" and d.get("category") == "RACE_TALENT" and d.get("runtime_inputs", []).is_empty() \
		and phases.start.layers.size() == 8 and loop.size() == 15 and phases.end.layers.size() == 5, "Furious Overtake has its own START, LOOP and END")
	var on_road := ["loop.trail_a", "loop.trail_b", "loop.trail_c", "loop.mist", "loop.embers", "loop.road_arcs"].all(func(id: String) -> bool:
		return loop.get(id, {}).get("space_mode") == "VEHICLE_FOLLOW_WORLD_TRAIL")
	t.expect_true(on_road, "Furious Overtake leaves its streaks, mist and embers on the road")
	var pictures := {}
	for id in loop:
		if id.begins_with("loop.arc_") and not id.begins_with("loop.arc_light"): pictures[loop[id].parameters.sprite_asset_ref] = loop[id].parameters.emission_rate_per_second
	t.expect_true(pictures.size() == 5 and pictures.values().all(func(hz: float) -> bool: return hz <= 8.0), "Furious Overtake flashes five different arcs, each under 8 Hz")


static func _check_flow(t: TestAssert) -> void:
	var result: VfxResult = Pipeline.new().load_and_validate(FLOW_PATH)
	t.expect_true(result.success and result.value.normalized_data.phases.loop.layers.all(func(layer: Dictionary) -> bool:
		return layer.type == "CURVE_FLOW" and layer.parameters.halo_rgb[0] > 0.9 and layer.parameters.halo_rgb[1] < 0.3), "Furious Overtake flow is a red CURVE_FLOW ribbon")
	if not result.success: return
	var half: Dictionary = result.value.raw_data.duplicate(true)
	half.phases.loop.layers[0].parameters.erase("halo_rgb")
	t.expect_true(not preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(half).success, "CURVE_FLOW rejects one colour without the other")


static func _check_export_plan(t: TestAssert) -> void:
	var plan: VfxResult = Export.new().validate_saved_source(PATH)
	var manifest: Dictionary = plan.value.manifest_data() if plan.success else {}
	var ids: Array = manifest.get("asset_dependencies", []).map(func(dependency: Dictionary) -> String: return str(dependency.get("logical_id", "")))
	ids.sort()
	t.expect_true(
		plan.success and ids.size() == 12 and ASSETS.keys().all(func(id: String) -> bool: return id in ids),
		"Furious Overtake compiles to a package that depends only on its twelve textures, got %d" % ids.size()
	)


static func _by_id(layers: Array) -> Dictionary:
	var result: Dictionary = {}
	for layer in layers:
		if layer is Dictionary:
			result[str(layer.get("id", ""))] = layer
	return result
