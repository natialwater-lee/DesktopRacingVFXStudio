extends SceneTree
# High-speed wind v2 driving.high_speed_wind (VFX batch 5 "driving texture", 2026-12-17). Run:
#   godot --headless --path <studio> --script res://tools/high_speed_wind_v2_preset_generator.gd
# Always on above 70% speed, every car (NPC = player). Design: art_inbox/vfx-batch5/design.md 4-1.
# - Two wide, soft, half-clear air sheets (fx.drive_air_sheet_a left, _b right) beside the car flow backwards
#   (LINEAR_PHASE travel, different beat per side) and fade at both ends. Near-white ALPHA, low opacity, nothing on the
#   road. Strength and length follow speed_normalized (0 below about 64%) and boost_active.
# - One particle layer of short rounded air puffs (fx.drive_air_puff) leaves the car's rear.
# - Slipstream (2026-12-18, no layer of its own): slipstream_draft = ramp x (0.5 + 0.5 x closeness) from the Game.
#   0.5..1 -> sheets x1..1.5 opacity and x1..1.2 length (near drafts strongest); 0..0.5 changes nothing (the ramp-in of
#   the Game). No front shape: variants that split the sheets ahead of the nose (B / C) were compared and dropped.
# - START / END have no layers: the Game keeps the effect alive for the race and only suspends / resumes it at the 70%
#   threshold, so nothing is created again when a car hovers around it. The speed fade hides the sheets on the way.
# Cost against v1 (per car, LOOP): layers 7 -> 3, Sprite2D 12 -> 6 (2 sheets + 4 puffs), modulations 32 -> 12,
# START / END layers 2 + 2 -> 0.
# 2026-12-18 (design.md 15): the sheets breathe on their own beats and the Game starts each car at its own point of the
# beat (HighSpeedWindVfxIntegrationController.phase_spread): the two sides no longer swell together. They flow back 1.3 x
# as fast (left 1.6 -> 2.08 Hz, right 2.2 -> 2.86 Hz, same travel) and no longer grow with speed (a long trail stayed
# behind). The rear-centre air puffs are 1.43 x as long (1.3 x 1.1), 1.2 x as dense and born 1.2 x as often (up to 4 at
# once), as far behind the car as before.
# 2026-12-18 (design.md 15-6, flash fix): longer sheet fade ramps (fade window below); the Game fades the whole effect in /
# out over 0.25 s at the speed threshold and fades each puff in over 0.1 s (start options of the wind controller).
# Slipstream (design.md 14): while a car receives one the Game keeps its wind awake at any speed (wind_awake_while_receiving)
# and the speed fade has a floor of 0.25 (speed 0.71..0.92 -> 0.25..1, the same line as 0.64..0.92 -> 0..1 above 0.71).
# Diagnosis / comparison options (defaults = the shipped package): -- --flow=1.3 --puff-length=1.43 --puff-alpha=1.2
# --puff-rate=1.2 (max_particles follows: ceil(6 x rate x life)) --fade-window=-0.95:0.55 --speed_floor=0.25
# --zero (every layer at opacity 0: a "no wind" reference picture of the same scene).
## Sheet fade window over its SINE beat (-1..1 -> opacity 0..1). 2026-12-18: -0.75..0.35 -> -0.95..0.55, the same peak
## (0.5) and mean opacity (0.284 -> 0.287) with longer ramps: at the 1.3 x flow a sheet changed up to 0.27 opacity per 30 fps
## frame (stage 1 at 2.2 Hz: 0.21), now 0.20 (left 0.14). The travel wrap still falls where the sheet is at 0.
var fade_in_min := -0.95
var fade_in_max := 0.55
const OUT := "res://presets/examples/driving.high_speed_wind.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")


var flow := 1.3 # sheets' backward flow speed x (frequency; travel range unchanged)
var puff_length := 1.43 # rear puffs' length x (layer scale y; their speed and emitter depth are divided by it)
var puff_alpha := 1.2 # rear puffs' opacity x (of 0.34)
var puff_rate := 1.2 # rear puffs' birth rate x (of 6 / s)
var speed_floor := 0.25 # sheets' speed fade never below this (seen only while a slipstream keeps the wind awake)
var zero := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--flow="):
			flow = float(arg.trim_prefix("--flow="))
		elif arg.begins_with("--puff-length="):
			puff_length = float(arg.trim_prefix("--puff-length="))
		elif arg.begins_with("--puff-alpha="):
			puff_alpha = float(arg.trim_prefix("--puff-alpha="))
		elif arg.begins_with("--puff-rate="):
			puff_rate = float(arg.trim_prefix("--puff-rate="))
		elif arg.begins_with("--fade-window="): # min:max, e.g. -0.75:0.35 (before 2026-12-18)
			fade_in_min = float(arg.trim_prefix("--fade-window=").get_slice(":", 0))
			fade_in_max = float(arg.trim_prefix("--fade-window=").get_slice(":", 1))
		elif arg.begins_with("--speed_floor="):
			speed_floor = float(arg.trim_prefix("--speed_floor="))
		elif arg == "--zero":
			zero = true
	var layers: Array = [
		_sheet("loop.sheet_l", "sheet_l", "fx.drive_air_sheet_a", Vector2(-118.0, 70.0), -3.0, Vector2(1.15, 2.3)),
		_sheet("loop.sheet_r", "sheet_r", "fx.drive_air_sheet_b", Vector2(118.0, 70.0), 3.0, Vector2(1.15, 1.9)),
		_puffs(),
	]
	var preset := {
		"schema_version": 1.0,
		"preset_id": "driving.high_speed_wind",
		"display_name": "High Speed Wind",
		"category": "UTILITY",
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["speed_normalized", "boost_active", "slipstream_draft"],
		"runtime_modulation_sources": [
			{"id": "sheet_l.travel", "type": "LINEAR_PHASE", "frequency_hz": 1.6 * flow},
			{"id": "sheet_l.fade", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.6 * flow, "phase_degrees": -90.0},
			{"id": "sheet_r.travel", "type": "LINEAR_PHASE", "frequency_hz": 2.2 * flow},
			{"id": "sheet_r.fade", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 2.2 * flow, "phase_degrees": -90.0},
		],
		"phases": {
			"start": {"duration_seconds": 0.05, "layers": []},
			"loop": {"layers": layers},
			"end": {"duration_seconds": 0.05, "layers": []},
		},
	}
	_write(preset)
	quit(0)


func _sheet(id: String, source: String, texture: String, offset: Vector2, rotation: float, scale: Vector2) -> Dictionary:
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": "CORE", "blend_mode": "ALPHA",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 0.0,
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": rotation, "scale": [scale.x, scale.y],
			"modulation_pivot_local": [0.0, 0.0]},
		"parameters": {"texture_asset_ref": texture, "opacity": 0.0 if zero else 0.5},
		"modulations": [
			_mod(id + ".travel", "TRANSFORM_OFFSET_Y", _preset(source + ".travel"), 0.0, 1.0, -220.0, 220.0),
			_mod(id + ".fade", "VISUAL_OPACITY_MULTIPLIER", _preset(source + ".fade"), fade_in_min, fade_in_max, 0.0, 1.0),
			_speed_fade(id),
			_mod(id + ".boost", "VISUAL_OPACITY_MULTIPLIER", _input("boost_active"), 0.0, 1.0, 1.0, 1.25),
			_mod(id + ".draft", "VISUAL_OPACITY_MULTIPLIER", _input("slipstream_draft"), 0.5, 1.0, 1.0, 1.5),
			_mod(id + ".draft_length", "TRANSFORM_SCALE_Y", _input("slipstream_draft"), 0.5, 1.0, 1.0, 1.2),
		],
	}


## speed_normalized 0.64..0.92 -> 0..1; with a floor f the same line from the speed where it reaches f.
func _speed_fade(id: String) -> Dictionary:
	if speed_floor <= 0.0:
		return _mod(id + ".speed", "VISUAL_OPACITY_MULTIPLIER", _input("speed_normalized"), 0.64, 0.92, 0.0, 1.0)
	return _mod(id + ".speed", "VISUAL_OPACITY_MULTIPLIER", _input("speed_normalized"), 0.64 + 0.28 * speed_floor, 0.92, speed_floor, 1.0)


func _puffs() -> Dictionary:
	return {
		"id": "loop.air_puffs", "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ALPHA",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 0.0,
		"transform": {"offset": [0.0, 220.0], "rotation_degrees": 0.0, "scale": [0.75, puff_length]},
		"parameters": {
			"emission_mode": "CONTINUOUS", "emission_rate_per_second": 6.0 * puff_rate, "max_particles": ceilf(6.0 * puff_rate * 0.42),
			"emitter": {"shape": "BOX", "size": [300.0, 60.0 / puff_length]},
			"lifetime_seconds": 0.42, "direction_degrees": 180.0, "spread_degrees": 8.0,
			"speed_min": 360.0 / puff_length, "speed_max": 470.0 / puff_length, "acceleration": [0.0, 0.0],
			"rotation_min_degrees": -6.0, "rotation_max_degrees": 6.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0,
			"size_start": 120.0, "size_end": 170.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
			"alpha_start": 0.0 if zero else 0.34 * puff_alpha, "alpha_end": 0.0, "color_rgba": [0.92, 0.96, 1.0, 1.0],
			"sprite_asset_ref": "fx.drive_air_puff",
		},
	}


func _preset(source_id: String) -> Dictionary:
	return {"type": "PRESET_SOURCE", "source_id": source_id}


func _input(name: String) -> Dictionary:
	return {"type": "RUNTIME_INPUT", "input": name}


func _mod(id: String, target: String, source: Dictionary, in_min: float, in_max: float, out_min: float, out_max: float) -> Dictionary:
	return {"id": id, "target": target, "operation": "ADD" if target.begins_with("TRANSFORM_OFFSET") else "MULTIPLY",
		"source": source,
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("driving.high_speed_wind flow %.2f puff length %.2f alpha %.2f rate %.2f floor %.2f%s -> %s" % [flow, puff_length,
		puff_alpha, puff_rate, speed_floor, " zero" if zero else "", "VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
