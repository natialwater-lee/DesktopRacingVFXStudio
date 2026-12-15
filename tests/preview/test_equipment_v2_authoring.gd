extends RefCounted
# Special equipment of VFX batch 4-B (tools/equipment_v2_preset_generator.gd): the Super Booster grades, Downforce Wing and Tire Barrier (Rotor Lift: its own file).

const Pipeline = preload("res://src/app/vfx_preset_pipeline.gd")
const AssetRegistry = preload("res://src/preview/rendering/vfx_preview_asset_registry.gd")
const AssetResolver = preload("res://src/preview/rendering/vfx_preview_asset_resolver.gd")
const EquipmentCatalog = preload("res://src/preview/equipment/vfx_preview_equipment_catalog.gd")
# preset id -> nozzle y under REAR_CENTER, fire layer -> nozzle x (Game flame sockets)
const BOOSTERS := {
	"equipment.super_booster": [83.1, {"loop.core_l": 0.0}],
	"equipment.super_booster.dual": [74.67, {"loop.core_l": -74.66, "loop.core_r": 72.88}],
	"equipment.super_booster.mk4": [86.67, {"loop.core_l": -72.0, "loop.core_r": 70.22}],
}
const ART := {"fx.booster_flame_a": Vector2i(128, 320), "fx.booster_flame_b": Vector2i(128, 320), "fx.booster_blast_ring_a": Vector2i(320, 176), "fx.booster_blast_ring_b": Vector2i(320, 176)}
const WORLD := "VEHICLE_FOLLOW_WORLD_TRAIL"


static func run(t: TestAssert) -> void:
	var resolver := AssetResolver.new(AssetRegistry.new())
	var art_ok := true
	for id in ART:
		var resolved: VfxResult = resolver.resolve(id)
		art_ok = art_ok and resolved.success and not resolved.value.get("is_fallback", true) and Vector2i(resolved.value.get("texture").get_size()) == ART[id]
	t.expect_true(art_ok, "Super Booster resolves its flame and ring pictures without fallback")
	var last_rate := 0.0
	for id in BOOSTERS:
		last_rate = _test_booster(t, id, last_rate)
	_test_single_fire(t)
	_test_wing(t)
	_test_barrier(t)
	var catalog := EquipmentCatalog.new()
	t.expect_true(["super_booster", "rotor_lift", "downforce_wing", "forcefield_tire"].all(func(type: String) -> bool: return catalog.vfx_starts_at_deploy(type)), "The preview starts every equipment effect with the unfolding, as the Game does")


# One look in three sizes: the same checks for every grade, and more rings with each grade.
static func _test_booster(t: TestAssert, id: String, last_rate: float) -> float:
	var phases := _phases(t, id)
	if phases.is_empty(): return last_rate
	var start := _by_id(phases.start.layers)
	var loop := _by_id(phases.loop.layers)
	var all: Array = phases.start.layers + phases.loop.layers + phases.end.layers
	t.expect_true(is_equal_approx(float(phases.start.duration_seconds), 0.5) and all.all(func(layer: Dictionary) -> bool: return layer.anchors == ["REAR_CENTER"] and layer.blend_mode == "ADDITIVE"), "%s charges for the 0.5 s in which the machine unfolds" % id)
	# every charge piece ends in the nozzles: speed x lifetime covers the distance, never overshoots (11 px = 1 on screen)
	var inhaled := true
	for layer_id in start:
		if not (layer_id.begins_with("start.ray") or layer_id.begins_with("start.grain")): continue
		var layer: Dictionary = start[layer_id]
		var away := Vector2(layer.transform.offset[0], layer.transform.offset[1]) - Vector2(0.0, BOOSTERS[id][0])
		var travel := Vector2.from_angle(deg_to_rad(float(layer.parameters.direction_degrees) - 90.0)) * float(layer.parameters.speed_max) * float(layer.parameters.lifetime_seconds)
		inhaled = inhaled and (away + travel).length() < 7.0 and layer.parameters.alpha_end > layer.parameters.alpha_start
	t.expect_true(inhaled, "%s charge rays and grains fly from all sides into the nozzles and get brighter" % id)
	var rate := 0.0
	var rings := true
	# every nozzle shoots its own rings, all in the same rhythm
	var tags: Array = ["_l", "_r"] if BOOSTERS[id][1].size() == 2 else [""]
	for ring in ["loop.rings" + tags[0], "loop.rings_big" + tags[0]]: rate += float(loop[ring].parameters.emission_rate_per_second)
	for tag in tags: for ring in ["loop.rings" + tag, "loop.rings_big" + tag]:
		rings = rings and is_equal_approx(loop[ring].transform.offset[0], loop["loop.core" + (tag if tag != "" else "_l")].transform.offset[0])
		rings = rings and loop[ring].parameters.emission_rate_per_second == loop[ring.trim_suffix(tag) + tags[0]].parameters.emission_rate_per_second
		rings = rings and loop[ring].space_mode == WORLD and loop[ring].parameters.direction_degrees == 180.0 and loop[ring].parameters.size_end > 2.0 * loop[ring].parameters.size_start
	t.expect_true(rings and rate > last_rate and rate < 8.0, "%s shoots rings backwards over the road, growing, more than the grade below and under 8 a second" % id)
	var nozzles: Dictionary = BOOSTERS[id][1]
	var fire: bool = loop.has("loop.core_r") == nozzles.has("loop.core_r") and loop["loop.fire_l"].space_mode == WORLD
	for core in nozzles:
		fire = fire and is_equal_approx(loop[core].transform.offset[0], nozzles[core])
	t.expect_true(fire, "%s fire comes out of every nozzle" % id)
	return rate


# All the power in one nozzle: one fire 1.4 x as thick as one side of Mk.IV, 0.9 x as long.
static func _test_single_fire(t: TestAssert) -> void:
	var one := _by_id(_phases(t, "equipment.super_booster").loop.layers)
	var side := _by_id(_phases(t, "equipment.super_booster.mk4").loop.layers)
	var fits := true
	for id in ["loop.core_l", "loop.fire_l", "loop.tail_l"]:
		var length: float = one[id].parameters.size_end / side[id].parameters.size_end
		fits = fits and absf(length - 0.9) < 0.01 and absf(length * one[id].transform.scale[0] / side[id].transform.scale[0] - 1.4) < 0.01
	t.expect_true(fits, "The single nozzle fire is thicker and a little shorter than one Mk.IV fire")


static func _test_wing(t: TestAssert) -> void:
	var phases := _phases(t, "equipment.downforce_wing.wind_streak")
	var vortex := _phases(t, "equipment.downforce_wing.vortex")
	if phases.is_empty() or vortex.is_empty(): return
	var loop := _by_id(phases.loop.layers)
	var corner := true
	for id in ["loop.corner_l", "loop.corner_r"]:
		corner = corner and loop[id].modulations.any(func(m: Dictionary) -> bool: return m.source.get("input", "") == "turn_rate_normalized")
	t.expect_true(corner, "Wing grip light under the car answers the corner")
	t.expect_true(loop["loop.coil_a_l"].space_mode == WORLD and absf(loop["loop.coil_a_l"].transform.offset[0]) > 280.0, "Wing whirls start at the wing tips and stay behind")
	t.expect_true(vortex.loop.layers.size() == 4 and vortex.loop.layers.all(func(layer: Dictionary) -> bool: return layer.type == "CURVE_FLOW") and vortex.start.layers.is_empty(), "Wing tip vortex: two twisted strands per side, ribbons only")


static func _test_barrier(t: TestAssert) -> void:
	var phases := _phases(t, "equipment.tire_barrier.grip_field")
	var caught := _phases(t, "equipment.tire_barrier.catch")
	if phases.is_empty() or caught.is_empty(): return
	var loop := _by_id(phases.loop.layers)
	var fields := true
	for wheel in ["fl", "fr", "rl", "rr"]:
		fields = fields and loop["loop.field_%s" % wheel].modulations.any(func(m: Dictionary) -> bool: return m.target == "TRANSFORM_ROTATION_DEGREES")
	t.expect_true(fields, "Tire Barrier turns one energy field over each wheel")
	t.expect_true(["loop.track_l", "loop.track_r"].all(func(id: String) -> bool: return loop[id].space_mode == WORLD and float(loop[id].parameters.lifetime_seconds) < 1.0), "Wheel tracks glow on the road for a short time")
	t.expect_true(caught.loop.layers.is_empty() and caught.start.layers.all(func(layer: Dictionary) -> bool: return layer.parameters.emission_mode == "BURST"), "Catching a slide is one flash")


static func _phases(t: TestAssert, id: String) -> Dictionary:
	var result: VfxResult = Pipeline.new().load_and_validate("res://presets/examples/%s.vfx.json" % id)
	t.expect_true(result.success, "%s is a valid Preset" % id)
	return result.value.normalized_data.phases if result.success else {}


static func _by_id(layers: Array) -> Dictionary:
	var found := {}
	for layer in layers: found[str(layer.id)] = layer
	return found
