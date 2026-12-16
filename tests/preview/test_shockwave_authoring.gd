extends RefCounted

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const SOURCE_PATH = "res://presets/examples/talent.shockwave.vfx.json"
const IMPACT_PATH = "res://presets/examples/talent.shockwave_impact.vfx.json"
const ASSETS := {"fx.shockwave_ring": Vector2i(512, 512), "fx.shockwave_ground_rings": Vector2i(512, 512), "fx.road_glow_blue": Vector2i(256, 256)}


static func run(t: TestAssert) -> void:
	_check_assets(t)
	var source: VfxResult = Pipeline.new().load_and_validate(SOURCE_PATH)
	var impact: VfxResult = Pipeline.new().load_and_validate(IMPACT_PATH)
	if not source.success or not impact.success:
		t.expect_true(false, "Shockwave requires valid source and impact Presets")
		return
	_check_source(t, source.value.normalized_data)
	_check_impact(t, impact.value.normalized_data)
	_check_export_plans(t)


static func _check_assets(t: TestAssert) -> void:
	var resolver := AssetResolver.new(AssetRegistry.new())
	var ok := true
	for asset_id in ASSETS:
		var resolved: VfxResult = resolver.resolve(asset_id)
		var texture: Texture2D = resolved.value.get("texture") as Texture2D if resolved.success else null
		ok = ok and resolved.success and not resolved.value.get("is_fallback", true) \
			and texture != null and Vector2i(texture.get_size()) == ASSETS[asset_id]
	t.expect_true(ok, "Shockwave resolves its ring and glow textures without fallback")


static func _check_source(t: TestAssert, d: Dictionary) -> void:
	var layers: Array = d.phases.start.layers
	t.expect_true(d.get("runtime_inputs", []).is_empty() and d.phases.loop.layers.is_empty() and d.phases.end.layers.is_empty() and layers.size() == 9 \
		and layers.all(func(l: Dictionary) -> bool: return l.parameters.emission_mode == "BURST" and (l.id == "start.embers" or l.space_mode == "VEHICLE_LOCAL")),
		"Shockwave rings go along with the car, once, with no LOOP")
	var reach: Dictionary = _by_id(layers)["start.reach"].parameters
	t.expect_true(reach.size_start > 230.0 and reach.lifetime_seconds <= 0.5, "The outer ring starts wider than the car and gets there quickly")
	t.expect_true(is_equal_approx(reach.size_end * 231.0 / 256.0, 1250.0), "The outer ring reaches the gameplay radius (100 on the road)")


static func _check_impact(t: TestAssert, d: Dictionary) -> void:
	var loop := _by_id(d.phases.loop.layers)
	var pictures := {}
	var flashes := 0.0
	for id in loop:
		if id.begins_with("loop.arc_") and not id.begins_with("loop.arc_light"):
			pictures[loop[id].parameters.sprite_asset_ref] = true
			flashes += loop[id].parameters.emission_rate_per_second
	t.expect_true(d.get("runtime_inputs", []).is_empty() and pictures.size() == 5 and flashes <= 8.0, "Shockwave impact flashes five blue arcs, together at most 8 a second (%.1f)" % flashes)
	t.expect_true(loop["loop.body"].modulations.size() == 4, "Shockwave impact glow flickers with three waves")
	var smoke: Dictionary = _by_id(d.phases.start.layers)["start.smoke"]
	t.expect_true(smoke.space_mode == "VEHICLE_FOLLOW_WORLD_TRAIL" and smoke.blend_mode == "ALPHA", "Shockwave impact smoke stays on the road")


static func _check_export_plans(t: TestAssert) -> void:
	t.expect_true(Export.new().validate_saved_source(SOURCE_PATH).success and Export.new().validate_saved_source(IMPACT_PATH).success, "Shockwave presets compile to packages")


static func _by_id(layers: Array) -> Dictionary:
	var result: Dictionary = {}
	for layer in layers:
		if layer is Dictionary:
			result[str(layer.get("id", ""))] = layer
	return result
