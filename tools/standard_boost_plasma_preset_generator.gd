extends SceneTree
# Standard boost "plasma ignition" (VFX batch 1, 2026-12-13, 지훈 approved step 1; reworked 2026-12-14). Run:
#   godot --headless --path <studio> --script res://tools/standard_boost_plasma_preset_generator.gd [-- A|B]
# Every layer is the same on NPC and player cars (no HERO). Ignition variant (지훈 picks after captures, default A):
#   A ember burst: at ignition 12 plasma embers spray back from the jet roots in a narrow fan, gone within 0.3 s.
#   B shock diamonds: 3 bright nodes per jet (12) pushed back along each jet and fading during 0.25 s.
# Reads the frozen v2 preset (tools/data/driving.standard_boost.v2_base.vfx.json, = Game package before this change) and
# writes res://presets/examples/driving.standard_boost.vfx.json, printing VALID/INVALID.
# Source px (car canvas 256x512, +Y = rear; ~11 source px = 1 game px). Every new wobble is 8 Hz or less (NPC
# modulation runs at 30 Hz on a 60 Hz screen).
#   START 0.20 s: the 4 nozzle flares become one white-hot flash (CORE, 2.2 x 1.0 of the flare = 282 px, under 1.2 car
#     widths; peaks at 0.08 s, then 0.6); jet length 0 -> 1.2 (0.14 s) -> 1.0 (0.20 s); + the ignition variant (DETAIL,
#     particle bursts that outlive START). Outer jets 1 and 4 use the magenta plasma jet. (The rear ring is gone: 12-14.)
#   LOOP: the 4 jets (outer magenta) + white-hot core (CORE, 6.3 + 7.7 Hz flicker) + nozzles as before + orange road glow
#     (DETAIL, nozzle flare 1.9 x 1.4 = 243 x 179 px, under the car width) + plasma ember trail on the road (world trail
#     particle, 0.25 s, DETAIL): one layer for every car, spawned across the full width of the 4 jets (BOX).
#   END 0.25 s: jets and nozzles as before (outer magenta) + 3 warm haze puffs (DETAIL, rotor lift mist).
const BASE := "res://tools/data/driving.standard_boost.v2_base.vfx.json"
const OUT := "res://presets/examples/driving.standard_boost.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const NOZZLE_Y := 262.0
const JET_ROOT_Y := 208.0 # base jet: offset y 314.8 with pivot -178 at scale_y 0.6
const OUTER_JETS := ["jet_1", "jet_4"]
const JET_X := [-66.0, -22.0, 22.0, 66.0]
const TRAIL_RATE := 40.0 # embers per second per car (지훈: between 20/6 and 60/18; set by the load measurement)
const TRAIL_MAX := 12.0
var variant := "A"


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg in ["A", "B"]: variant = arg
	var preset: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE))
	var sources: Array = preset["runtime_modulation_sources"]
	sources.append({"id": "start.ignite", "type": "LINEAR_PHASE", "frequency_hz": 5.0}) # 0..1 over the 0.2 s START
	sources.append({"id": "core.flicker_a", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 6.3, "phase_degrees": 0.0})
	sources.append({"id": "core.flicker_b", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 7.7, "phase_degrees": 140.0})
	sources.append({"id": "glow.flicker", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 5.1, "phase_degrees": 60.0})
	var phases: Dictionary = preset["phases"]
	phases["start"]["duration_seconds"] = 0.2
	phases["end"]["duration_seconds"] = 0.25
	phases["start"]["layers"] = _start_layers(phases["start"]["layers"])
	phases["loop"]["layers"] = _loop_layers(phases["loop"]["layers"])
	phases["end"]["layers"] = _end_layers(phases["end"]["layers"])
	_write(preset)
	quit(0)


func _start_layers(base: Array) -> Array:
	var out: Array = []
	for layer in base:
		if not str(layer["id"]).begins_with("start.jet_"):
			continue # the 4 flares become one flash
		_outer_texture(layer)
		var kept: Array = []
		for modulation in layer["modulations"]:
			if modulation["target"] == "TRANSFORM_SCALE_Y":
				continue
			modulation["source"]["source_id"] = "start.ignite" # width / alpha ramps keep their ranges over the 0.2 s
			kept.append(modulation)
		# length 0 -> 1.2 at 0.14 s -> 1.0 at 0.2 s (LINEAR_RANGE clamps its input, so two ramps multiply).
		kept.append(_mod(layer["id"] + ".len_up", "start.ignite", "TRANSFORM_SCALE_Y", "MULTIPLY", 0.0, 0.7, 0.02, 1.2))
		kept.append(_mod(layer["id"] + ".len_settle", "start.ignite", "TRANSFORM_SCALE_Y", "MULTIPLY", 0.7, 1.0, 1.0, 1.0 / 1.2))
		layer["modulations"] = kept
		out.append(layer)
	out.append(_sprite("start.flash", "CORE", "fx.booster_nozzle_flare", Vector2(0.0, NOZZLE_Y), Vector2(2.2, 1.0), 1.0, 2, [
		_mod("start.flash.rise", "start.ignite", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 0.4, 0.0, 1.0),
		_mod("start.flash.fall", "start.ignite", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.4, 1.0, 1.0, 0.6),
		_mod("start.flash.grow_x", "start.ignite", "TRANSFORM_SCALE_X", "MULTIPLY", 0.0, 0.4, 0.7, 1.0),
		_mod("start.flash.grow_y", "start.ignite", "TRANSFORM_SCALE_Y", "MULTIPLY", 0.0, 0.4, 0.7, 1.0),
	]))
	if variant == "A":
		# 12 embers from the jet roots, narrow 30 deg fan backwards, 300-480 px in 0.3 s (alpha 1 -> 0).
		out.append(_burst("start.ignite_embers", 12.0, Vector2(0.0, NOZZLE_Y + 20.0), {"shape": "BOX", "size": [150.0, 16.0]},
			30.0, 1000.0, 1600.0, 0.3, 0.3, 130.0, 50.0))
	else:
		# Shock diamonds: per jet 3 nodes spread along the jet, pushed back and fading over 0.25 s.
		for i in JET_X.size():
			out.append(_burst("start.diamonds_%d" % (i + 1), 3.0, Vector2(JET_X[i], JET_ROOT_Y + 150.0), {"shape": "BOX", "size": [6.0, 220.0]},
				0.0, 420.0, 520.0, 0.25, 0.25, 80.0, 46.0))
	return out


# One-shot particle burst behind the car (vehicle-local; particles finish after START ends).
func _burst(id: String, count: float, offset: Vector2, emitter: Dictionary, spread: float, speed_min: float, speed_max: float,
		_life_min: float, life_max: float, size_start: float, size_end: float) -> Dictionary:
	return {
		"id": id, "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ADDITIVE",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 3.0,
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": count, "emitter": emitter,
			"sprite_asset_ref": "fx.booster_plasma_ember", "lifetime_seconds": life_max,
			"direction_degrees": 180.0, "spread_degrees": spread, "speed_min": speed_min, "speed_max": speed_max,
			"acceleration": [0.0, 0.0], "size_start": size_start, "size_end": size_end,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 0.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
	}


func _loop_layers(base: Array) -> Array:
	var out: Array = []
	for layer in base:
		_outer_texture(layer)
		out.append(layer)
	var core_scale_y := 0.75
	var core := _sprite("loop.core", "CORE", "fx.booster_plasma_core",
		Vector2(0.0, JET_ROOT_Y + (160.0 - 12.0) * core_scale_y), Vector2(1.0, core_scale_y), 0.9, 1, [
		_mod("loop.core.flicker_a", "core.flicker_a", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", -1.0, 1.0, 0.8, 1.0),
		_mod("loop.core.flicker_b", "core.flicker_b", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", -1.0, 1.0, 0.88, 1.0),
		_mod("loop.core.len", "core.flicker_a", "TRANSFORM_SCALE_Y", "MULTIPLY", -1.0, 1.0, 0.95, 1.03),
	])
	core["transform"]["modulation_pivot_local"] = [0.0, -148.0]
	out.append(core)
	out.append(_sprite("loop.road_glow", "DETAIL", "fx.booster_nozzle_flare", Vector2(0.0, 330.0), Vector2(1.9, 1.4), 0.35, -1, [
		_mod("loop.road_glow.flicker", "glow.flicker", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", -1.0, 1.0, 0.72, 1.0),
	]))
	out.append(_trail("loop.plasma_trail", "DETAIL", TRAIL_RATE, TRAIL_MAX, {"shape": "BOX", "size": [170.0, 24.0]}))
	return out


func _end_layers(base: Array) -> Array:
	var out: Array = []
	for layer in base:
		_outer_texture(layer)
		out.append(layer)
	out.append({
		"id": "end.haze", "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ALPHA",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": -1.0,
		"transform": {"offset": [0.0, 340.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": 3, "emitter": {"shape": "BOX", "size": [140.0, 40.0]},
			"sprite_asset_ref": "fx.rotor_lift_mist_puff", "lifetime_seconds": 0.25, "direction_degrees": 180.0,
			"spread_degrees": 50.0, "speed_min": 40.0, "speed_max": 90.0, "acceleration": [0.0, 0.0],
			"size_start": 120.0, "size_end": 220.0, "size_multiplier_min": 0.85, "size_multiplier_max": 1.15,
			"alpha_start": 0.28, "alpha_end": 0.0, "color_rgba": [1.0, 0.86, 0.8, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 360.0,
			"angular_velocity_min_degrees_per_second": -40.0, "angular_velocity_max_degrees_per_second": 40.0},
	})
	return out


func _outer_texture(layer: Dictionary) -> void:
	var suffix := str(layer["id"]).get_slice(".", 1)
	if not OUTER_JETS.has(suffix):
		return
	var params: Dictionary = layer["parameters"]
	for key in ["texture_asset_ref", "sprite_asset_ref"]:
		if params.get(key, "") == "fx.booster_jet":
			params[key] = "fx.booster_jet_plasma"


func _trail(id: String, importance: String, rate: float, max_particles: float, emitter: Dictionary) -> Dictionary:
	return {
		"id": id, "type": "PARTICLE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": "UNDER_VEHICLE", "space_mode": "VEHICLE_FOLLOW_WORLD_TRAIL", "anchors": ["CENTER"],
		"enabled": true, "sort_order": -1.0,
		"transform": {"offset": [0.0, 400.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "CONTINUOUS", "emission_rate_per_second": rate, "max_particles": max_particles,
			"emitter": emitter, "sprite_asset_ref": "fx.booster_plasma_ember", "lifetime_seconds": 0.25,
			"direction_degrees": 180.0, "spread_degrees": 0.0, "speed_min": 0.0, "speed_max": 0.0, "acceleration": [0.0, 0.0],
			"size_start": 100.0, "size_end": 70.0, "alpha_start": 0.85, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 0.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
	}


func _sprite(id: String, importance: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
		"modulations": modulations,
	}


func _mod(id: String, source_id: String, target: String, operation: String, in_min: float, in_max: float, out_min: float, out_max: float) -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": source_id},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("driving.standard_boost (%s) -> %s" % [variant, "VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
