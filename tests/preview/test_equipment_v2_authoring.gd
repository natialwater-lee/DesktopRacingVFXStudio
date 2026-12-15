extends RefCounted
# Special equipment of VFX batch 4-B (tools/equipment_v2_preset_generator.gd): Super Booster Mk.IV.

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const PATH = "res://presets/examples/equipment.super_booster.mk4.vfx.json"
const ART := {"fx.booster_jet_long": Vector2i(128, 256), "fx.booster_heat_mark": Vector2i(16, 128), "fx.booster_flame_a": Vector2i(128, 320), "fx.booster_flame_b": Vector2i(128, 320), "fx.booster_blast_ring_a": Vector2i(320, 176), "fx.booster_blast_ring_b": Vector2i(320, 176)}
const WORLD := "VEHICLE_FOLLOW_WORLD_TRAIL"


static func run(t: TestAssert) -> void:
	var resolver := AssetResolver.new(AssetRegistry.new())
	var art_ok := true
	for id in ART:
		var resolved: VfxResult = resolver.resolve(id)
		art_ok = art_ok and resolved.success and not resolved.value.get("is_fallback", true) and Vector2i(resolved.value.get("texture").get_size()) == ART[id]
	t.expect_true(art_ok, "Super Booster Mk.IV resolves its flame and ring pictures without fallback")
	var result: VfxResult = Pipeline.new().load_and_validate(PATH)
	if not result.success:
		t.expect_true(false, "Super Booster Mk.IV requires a valid Preset")
		return
	var phases: Dictionary = result.value.normalized_data.phases
	var start := _by_id(phases.start.layers)
	var loop := _by_id(phases.loop.layers)
	var all: Array = phases.start.layers + phases.loop.layers + phases.end.layers
	t.expect_true(is_equal_approx(float(phases.start.duration_seconds), 0.5) and all.all(func(layer: Dictionary) -> bool: return layer.anchors == ["REAR_CENTER"]), "Mk.IV charges for the 0.5 s in which the machine unfolds")
	# every charge piece ends in the nozzles: speed x lifetime covers the distance, never overshoots
	var inhaled := true
	for id in start:
		if not (id.begins_with("start.ray") or id.begins_with("start.grain")): continue
		var layer: Dictionary = start[id]
		var away := Vector2(layer.transform.offset[0], layer.transform.offset[1]) - Vector2(0.0, 86.67)
		var travel := Vector2.from_angle(deg_to_rad(float(layer.parameters.direction_degrees) - 90.0)) * float(layer.parameters.speed_max) * float(layer.parameters.lifetime_seconds)
		inhaled = inhaled and (away + travel).length() < 2.0 and layer.parameters.alpha_end > layer.parameters.alpha_start
	t.expect_true(inhaled, "Charge rays and grains fly from all sides into the nozzles and get brighter")
	var rate := 0.0
	var rings := true
	for id in ["loop.rings", "loop.rings_big"]:
		rate += float(loop[id].parameters.emission_rate_per_second)
		rings = rings and loop[id].space_mode == WORLD and loop[id].parameters.direction_degrees == 180.0 and loop[id].parameters.size_end > 2.0 * loop[id].parameters.size_start
	t.expect_true(rings and rate > 5.0 and rate < 8.0 and is_equal_approx(loop["loop.rings"].parameters.emission_rate_per_second * 0.5, 3.0), "Rings are shot backwards over the road, growing, under 8 a second in all")
	var jet: Dictionary = loop["loop.jet_l"]
	var beats: Array = jet.modulations.filter(func(m: Dictionary) -> bool: return m.source.get("source_id", "") == "source.beat")
	t.expect_true(beats.size() == 2 and beats.all(func(m: Dictionary) -> bool: return m.mapping.output_min > m.mapping.output_max) and jet.visual_bend.start_ratio > 0.0
		and result.value.normalized_data.runtime_modulation_sources.any(func(source: Dictionary) -> bool: return source.id == "source.beat" and is_equal_approx(source.frequency_hz, loop["loop.rings"].parameters.emission_rate_per_second)), "The jets kick on the beat of the rings, leave the nozzle straight and swing only their tail")
	t.expect_true(is_equal_approx(loop["loop.core_l"].transform.offset[0], -72.0) and is_equal_approx(loop["loop.core_r"].transform.offset[0], 70.22) and loop["loop.heat_l"].space_mode == WORLD, "Fire comes out of both nozzles and leaves a glowing line on the road")


static func _by_id(layers: Array) -> Dictionary:
	var found := {}
	for layer in layers: found[str(layer.id)] = layer
	return found
