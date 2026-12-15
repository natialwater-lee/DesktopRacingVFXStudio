extends RefCounted

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const Export = preload("res://src/export/vfx_export_service.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const SOURCE_PATH = "res://presets/examples/talent.shockwave.vfx.json"
const IMPACT_PATH = "res://presets/examples/talent.shockwave_impact.vfx.json"
const ASSETS := {
	"fx.shockwave_ring": Vector2i(512, 512),
	"fx.shockwave_ground_rings": Vector2i(512, 512),
	"fx.shockwave_broken_ring_a": Vector2i(512, 512),
}
# Bright core radius of the ring texture (texels); the wave scale is effect_radius / this.
const RING_REFERENCE_RADIUS := 231.0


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
	t.expect_true(ok, "Shockwave resolves its ring, ground ring and broken ring textures without fallback")


static func _check_source(t: TestAssert, d: Dictionary) -> void:
	var phases: Dictionary = d.get("phases", {})
	var start := _by_id(phases.get("start", {}).get("layers", []))
	var loop := _by_id(phases.get("loop", {}).get("layers", []))
	var wave: Dictionary = start.get("start.wave", {})
	# The wave reaches exactly the gameplay radius: scale = effect_radius / ring reference, unclamped.
	var radius_axes := 0
	for binding in wave.get("modulations", []):
		var mapping: Dictionary = binding.get("mapping", {})
		if binding.get("source", {}).get("input") == "effect_radius" and binding.get("operation") == "MULTIPLY":
			if is_equal_approx(float(mapping.get("input_max", 0.0)), RING_REFERENCE_RADIUS) \
				and is_equal_approx(float(mapping.get("output_max", 0.0)), 1.0) \
				and is_equal_approx(float(mapping.get("input_min", -1.0)), 0.0) \
				and is_equal_approx(float(mapping.get("output_min", -1.0)), 0.0):
				radius_axes += 1
	var clamped: bool = wave.get("modulation_clamps", []).any(func(clamp: Dictionary) -> bool: return str(clamp.get("target", "")).begins_with("TRANSFORM_SCALE"))
	# LOOP is length-agnostic (Game owns it): sprites or continuous emission, never a burst.
	var loop_continuous := loop.has("loop.rings") and loop.values().all(func(layer: Dictionary) -> bool: return layer.get("parameters", {}).get("emission_mode") != "BURST")
	t.expect_true(
		d.get("preset_id") == "talent.shockwave" and d.get("runtime_inputs", []) == ["effect_radius"] \
		and wave.get("type") == "TEXTURED_SPRITE" and radius_axes == 2 and not clamped and loop_continuous \
		and float(phases.get("end", {}).get("duration_seconds", 0.0)) > 0.0,
		"Shockwave source wave scales to the supplied gameplay radius without clamps and its LOOP is length-agnostic"
	)


static func _check_impact(t: TestAssert, d: Dictionary) -> void:
	# Batch 4-A (2026-12-15): a broken ring around the hit car (two break patterns in turn over a dark edge) + white smoke.
	var loop := _by_id(d.get("phases", {}).get("loop", {}).get("layers", []))
	var order: Array = loop.keys()
	t.expect_true(
		d.get("preset_id") == "talent.shockwave_impact" and d.get("runtime_inputs", []).is_empty() \
		and order == ["loop.shade", "loop.ring_a", "loop.ring_b", "loop.smoke"] \
		and loop["loop.shade"].get("blend_mode") == "ALPHA" and loop["loop.smoke"].get("blend_mode") == "ALPHA" \
		and loop.values().all(func(layer: Dictionary) -> bool: return layer.get("type") == "TEXTURED_SPRITE" and layer.get("render_plane") == "UNDER_VEHICLE"),
		"Shockwave impact holds a broken ring with a dark edge and white smoke, four sprites and no particles"
	)


static func _check_export_plans(t: TestAssert) -> void:
	var source_plan: VfxResult = Export.new().validate_saved_source(SOURCE_PATH)
	var impact_plan: VfxResult = Export.new().validate_saved_source(IMPACT_PATH)
	var source_manifest: Dictionary = source_plan.value.manifest_data() if source_plan.success else {}
	var impact_manifest: Dictionary = impact_plan.value.manifest_data() if impact_plan.success else {}
	var impact_ids: Array = impact_manifest.get("asset_dependencies", []).map(func(dependency: Dictionary) -> String: return str(dependency.get("logical_id", "")))
	impact_ids.sort()
	t.expect_true(
		source_plan.success and impact_plan.success \
		and source_manifest.get("requirements", {}).get("runtime_inputs", []) == ["effect_radius"] \
		and int(source_manifest.get("runtime_definition", {}).get("version", 0)) == 2 \
		and impact_ids == ["fx.flow_glint", "fx.race_road_smoke_trail", "fx.shockwave_broken_ring_a", "fx.shockwave_broken_ring_b", "fx.shockwave_broken_ring_shade"],
		"Shockwave compiles to a Runtime v2 source package with effect_radius and an impact package with its broken ring, glint and smoke textures"
	)


static func _by_id(layers: Array) -> Dictionary:
	var result: Dictionary = {}
	for layer in layers:
		if layer is Dictionary:
			result[str(layer.get("id", ""))] = layer
	return result
