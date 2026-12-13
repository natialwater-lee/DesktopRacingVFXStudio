extends RefCounted
# VFX batch 1 (2026-12-13): shipped driving.standard_boost "plasma ignition".
# - Valid, START_LOOP_END, and built on the v2 base: every START / LOOP jet keeps the v2 offset (Engineer nozzle rings and
#   Energy Conversion depend on the nozzle line) and END is the v2 END plus the haze.
# - New sources that flicker stay at or below 8 Hz (지훈 12-13).
# - HERO (player car only) is exactly the START compression ring and the extra LOOP ember trail.
# - The LOOP particles are only the ember road trail (VEHICLE_FOLLOW_WORLD_TRAIL).

const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const SHIPPED := "res://presets/examples/driving.standard_boost.vfx.json"
const BASE := "res://tools/data/driving.standard_boost.v2_base.vfx.json"
const NEW_FLICKER_SOURCES := ["core.flicker_a", "core.flicker_b", "glow.flicker"]


static func run(tests: TestAssert) -> void:
	var shipped := _data(SHIPPED)
	var base := _data(BASE)
	tests.expect_true(not shipped.is_empty() and not base.is_empty(), "Plasma boost: shipped preset and v2 base are valid")
	if shipped.is_empty() or base.is_empty():
		return
	var offsets_kept := true
	for phase_name in ["start", "loop"]:
		var base_jets := _by_id(base.phases[phase_name].layers, phase_name + ".jet_")
		var jets := _by_id(shipped.phases[phase_name].layers, phase_name + ".jet_")
		offsets_kept = offsets_kept and jets.size() == 4 and base_jets.size() == 4
		for id in base_jets:
			offsets_kept = offsets_kept and jets.has(id) and jets[id].transform.offset == base_jets[id].transform.offset
	tests.expect_true(offsets_kept, "Plasma boost: START and LOOP jets keep the v2 nozzle offsets")
	var end_ids := []
	for layer in shipped.phases.end.layers: end_ids.append(str(layer.id))
	var base_end_ids := []
	for layer in base.phases.end.layers: base_end_ids.append(str(layer.id))
	tests.expect_true(end_ids == base_end_ids + ["end.haze"], "Plasma boost: END is the v2 END plus the haze %s" % [end_ids])
	var slow := true
	for source in shipped.get("runtime_modulation_sources", []):
		if str(source.id) in NEW_FLICKER_SOURCES:
			slow = slow and float(source.frequency_hz) <= 8.0
	tests.expect_true(slow, "Plasma boost: new flicker sources stay at or below 8 Hz")
	var hero := []
	var loop_particles_ok := true
	for phase_name in ["start", "loop", "end"]:
		for layer in shipped.phases[phase_name].layers:
			if str(layer.importance) == "HERO": hero.append(str(layer.id))
			if phase_name == "loop" and str(layer.type) == "PARTICLE":
				loop_particles_ok = loop_particles_ok and str(layer.get("space_mode", "")) == "VEHICLE_FOLLOW_WORLD_TRAIL" \
					and str(layer.parameters.get("sprite_asset_ref", "")) == "fx.booster_plasma_ember"
	hero.sort()
	tests.expect_true(hero == ["loop.plasma_trail_hero", "start.compress_ring"], "Plasma boost: HERO layers are the compression ring and the extra ember trail %s" % [hero])
	tests.expect_true(loop_particles_ok, "Plasma boost: LOOP particles are only the ember road trail")


static func _data(path: String) -> Dictionary:
	var result: VfxResult = VfxPresetPipelineModel.new().load_and_validate(path)
	return result.value.normalized_data if result.success else {}


static func _by_id(layers: Array, prefix: String) -> Dictionary:
	var out := {}
	for layer in layers:
		if str(layer.get("id", "")).begins_with(prefix): out[str(layer.id)] = layer
	return out
