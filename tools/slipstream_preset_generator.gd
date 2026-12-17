extends SceneTree
# Slipstream tunnel driving.slipstream + slingshot driving.slipstream_slingshot (VFX batch 5 "driving texture",
# 2026-12-17). Run:
#   godot --headless --path <studio> --script res://tools/slipstream_preset_generator.gd
# Design: art_inbox/vfx-batch5/design.md 4-2. Every car in a live slipstream (NPC = player), not during a Chain Bind tow.
# Started on the rear car with link_target_car = the car in front (LINK_STRIP: rear car FRONT -> front car REAR_CENTER).
# - Tunnel: a soft near-white air band between the two cars (fx.slipstream_band, TILE: rims glow, middle clear) and a
#   wider, fainter halo of the same band stretched once (no repeat), breathing slowly (< 2 Hz). Band 0.65 / halo 0.3:
#   at 0.42 / 0.2 the band could hardly be read at 1x in the first race clips (2026-12-17). No sag, no hard edge,
#   so it does not read as the Chain Bind chain. Air flecks (fx.energy_mist_a) flow from the front car to the rear car.
# - Slingshot: START only (empty LOOP / END; the Game stops it after START): the band flashes and fades, and a few air
#   puffs (fx.drive_air_puff) burst forward off the rear car's nose.
# Cost per pair: tunnel LOOP 3 layers (Line2D 4 + flecks <= 4 Sprite2D), START 1 layer (reveal), END 1 layer (retract).
const OUT_DIR := "res://presets/examples/"
const BAND_WIDTH := 230.0      # source px (car ~200 px wide)
const HALO_WIDTH := 330.0
const START_SEC := 0.22
const END_SEC := 0.3
const SLINGSHOT_SEC := 0.45
const SOURCE_OFFSET := [0.0, -15.0]   # from the rear car's FRONT: just ahead of its nose
const TARGET_OFFSET := [0.0, 25.0]    # from the front car's REAR_CENTER: just behind its tail
const AIR := [0.9, 0.95, 1.0, 1.0]


func _init() -> void:
	_write("driving.slipstream", _tunnel())
	_write("driving.slipstream_slingshot", _slingshot())
	quit(0)


func _tunnel() -> Dictionary:
	return _preset("driving.slipstream", "Slipstream Tunnel",
		[{"id": "slipstream.breathe", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.1, "phase_degrees": 0.0},
		{"id": "slipstream.halo", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 0.7, "phase_degrees": 120.0}],
		{"start": {"duration_seconds": START_SEC, "layers": [
			_band("start.band", "TILE", BAND_WIDTH, 0.65, 1, {"reveal_seconds": START_SEC}, []),
		]},
		"loop": {"layers": [
			_band("loop.halo", "STRETCH", HALO_WIDTH, 0.3, 0, {}, [
				_mod("loop.halo.breathe", "slipstream.halo", -1.0, 1.0, 0.6, 1.0, "VISUAL_OPACITY_MULTIPLIER")]),
			_band("loop.band", "TILE", BAND_WIDTH, 0.65, 1, {}, [
				_mod("loop.band.breathe", "slipstream.breathe", -1.0, 1.0, 0.75, 1.0, "VISUAL_OPACITY_MULTIPLIER")]),
			_flecks(),
		]},
		"end": {"duration_seconds": END_SEC, "layers": [
			_band("end.band", "TILE", BAND_WIDTH, 0.45, 1, {"retract_seconds": END_SEC}, []),
		]}})


func _slingshot() -> Dictionary:
	var fade := "slingshot.fade"
	return _preset("driving.slipstream_slingshot", "Slipstream Slingshot",
		[{"id": fade, "type": "LINEAR_PHASE", "frequency_hz": 1.0 / SLINGSHOT_SEC}],
		{"start": {"duration_seconds": SLINGSHOT_SEC, "layers": [
			_band("start.flash", "TILE", BAND_WIDTH * 1.15, 0.85, 1, {}, [
				_mod("start.flash.fade", fade, 0.0, 1.0, 1.0, 0.0, "VISUAL_OPACITY_MULTIPLIER"),
				_mod("start.flash.width", fade, 0.0, 1.0, 1.0, 1.3, "TRANSFORM_SCALE_X")]),
			_particle("start.push", "fx.drive_air_puff", [0.0, -30.0], {
				"emission_mode": "BURST", "burst_count": 4.0,
				"emitter": {"shape": "BOX", "size": [160.0, 30.0]},
				"lifetime_seconds": 0.4, "direction_degrees": 0.0, "spread_degrees": 22.0,
				"speed_min": 420.0, "speed_max": 600.0, "size_start": 70.0, "size_end": 150.0,
				"size_multiplier_min": 0.8, "size_multiplier_max": 1.2, "alpha_start": 0.5, "alpha_end": 0.0,
				"rotation_min_degrees": -12.0, "rotation_max_degrees": 12.0}),
		]},
		"loop": {"layers": []},
		"end": {"duration_seconds": 0.05, "layers": []}})


func _flecks() -> Dictionary:
	# Rear-car local: born ahead of its nose, flowing back toward it (direction 180 = +Y, the car's rear).
	return _particle("loop.flecks", "fx.energy_mist_a", [0.0, -260.0], {
		"emission_mode": "CONTINUOUS", "emission_rate_per_second": 7.0, "max_particles": 4.0,
		"emitter": {"shape": "BOX", "size": [110.0, 220.0]},
		"lifetime_seconds": 0.45, "direction_degrees": 180.0, "spread_degrees": 4.0,
		"speed_min": 480.0, "speed_max": 620.0, "size_start": 30.0, "size_end": 20.0,
		"size_multiplier_min": 0.8, "size_multiplier_max": 1.2, "alpha_start": 0.55, "alpha_end": 0.0})


func _preset(id: String, name: String, sources: Array, phases: Dictionary) -> Dictionary:
	return {"schema_version": 1, "preset_id": id, "display_name": name, "category": "UTILITY",
		"default_space_mode": "VEHICLE_LOCAL", "lifecycle": {"mode": "START_LOOP_END"}, "runtime_inputs": [],
		"runtime_modulation_sources": sources, "phases": phases,
		"link_target": {"source_anchor": "FRONT", "target_anchor": "REAR_CENTER", "target_offset": TARGET_OFFSET}}


func _band(id: String, mode: String, width: float, opacity: float, sort: int, extra: Dictionary, mods: Array) -> Dictionary:
	var params := {"texture_asset_ref": "fx.slipstream_band", "texture_mode": mode, "width_source_px": width,
		"opacity": opacity, "sag_source_px": 0.0, "segments": 2, "color_rgba": AIR}
	params.merge(extra, true)
	return {"id": id, "type": "LINK_STRIP", "enabled": true, "importance": "CORE", "anchors": ["FRONT"],
		"blend_mode": "ALPHA", "render_plane": "UNDER_VEHICLE", "sort_order": sort, "modulations": mods, "parameters": params,
		"transform": {"offset": SOURCE_OFFSET, "rotation_degrees": 0.0, "scale": [1.0, 1.0]}}


func _particle(id: String, tex: String, offset: Array, p: Dictionary) -> Dictionary:
	var params := {"acceleration": [0.0, 0.0], "angular_velocity_min_degrees_per_second": 0.0,
		"angular_velocity_max_degrees_per_second": 0.0, "color_rgba": AIR, "rotation_min_degrees": 0.0,
		"rotation_max_degrees": 0.0, "sprite_asset_ref": tex}
	params.merge(p, true)
	return {"id": id, "type": "PARTICLE", "enabled": true, "importance": "DETAIL", "anchors": ["FRONT"],
		"blend_mode": "ALPHA", "render_plane": "UNDER_VEHICLE", "sort_order": 2, "parameters": params,
		"transform": {"offset": offset, "rotation_degrees": 0.0, "scale": [1.0, 1.0]}}


func _mod(id: String, source_id: String, in_min: float, in_max: float, out_min: float, out_max: float, target: String) -> Dictionary:
	return {"id": id, "operation": "MULTIPLY", "target": target,
		"source": {"type": "PRESET_SOURCE", "source_id": source_id},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(id: String, preset: Dictionary) -> void:
	var result: VfxResult = preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(preset)
	print("%s -> %s" % [id, "VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT_DIR + id + ".vfx.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
