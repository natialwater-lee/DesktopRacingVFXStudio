extends SceneTree
# LED tail lights driving.tail_lights (VFX batch 1, 2026-12-13, 지훈 approved step 1). Run:
#   godot --headless --path <studio> --script res://tools/tail_lights_preset_generator.gd
# One package for every car, all race. Inputs: intensity (given at start: 0 day / 1 night or rain; the Game restarts the
# effect when the weather changes) and brake_active (Game: _brake_command > 0.05, rise 0.05 s / fall 0.25 s).
# Source px (car canvas 256 x 512, +Y = rear bumper at y 256).
# At race size ~11 source px = 1 screen px, so the bar is drawn 2.2x tall (about 7 screen px with its glow).
#   LED bar (CORE, over the car): base 0.45 x intensity + brake bar 0.9 x brake (two additive layers)
#   end dots x2 (CORE, over the car): (0.3..1 by brake) x (0.35..1 by intensity)
#   red road glow (DETAIL, under the car, about car width): intensity x (0.45..1 by brake)
#   light tails x2 (HERO, under the car): night / rain only (x intensity), longer and brighter with speed.
#     The brief asked for a road-left particle tail; Game particle layers take no opacity modulation, so a particle tail
#     would also show by day. The tail is a vehicle-attached streak instead (one package kept, no CPU particle pool).
# START 0.15 s fades in (LINEAR_PHASE from the effect start); END 0.15 s keeps the LOOP look (sprites cannot fade in END).
const OUT := "res://presets/examples/driving.tail_lights.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const BAR_Y := 240.0
const DOT_X := 98.0


func _init() -> void:
	var preset := {
		"schema_version": 1.0,
		"preset_id": "driving.tail_lights",
		"display_name": "LED Tail Lights",
		"category": "UTILITY",
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["intensity", "brake_active", "speed_normalized"],
		"runtime_modulation_sources": [
			{"id": "start.fade", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / 0.15},
			{"id": "glow.breath", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.3, "phase_degrees": 0.0},
		],
		"phases": {
			"start": {"duration_seconds": 0.15, "layers": _layers("start", true)},
			"loop": {"layers": _layers("loop", false)},
			"end": {"duration_seconds": 0.15, "layers": _layers("end", false)},
		},
	}
	_write(preset)
	quit(0)


func _layers(phase: String, fade_in: bool) -> Array:
	var out: Array = []
	# Opacity modulation only multiplies, so "base + brake" is two additive layers on the same spot.
	out.append(_sprite(phase + ".bar", "CORE", "OVER_VEHICLE", "fx.tail_led_bar", Vector2(0.0, BAR_Y), Vector2(1.0, 2.2), 0.45, 2, [
		_input_mod(phase + ".bar.night", "intensity", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.0, 1.0),
	], fade_in))
	out.append(_sprite(phase + ".brake_bar", "CORE", "OVER_VEHICLE", "fx.tail_led_bar", Vector2(0.0, BAR_Y), Vector2(1.0, 2.2), 0.9, 2, [
		_input_mod(phase + ".brake_bar.brake", "brake_active", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.0, 1.0),
	], fade_in))
	# End dots: brighter with braking and at night (day idle 0.08, day brake 0.28, night idle 0.24, night brake 0.8).
	for side in [["l", -1.0], ["r", 1.0]]:
		out.append(_sprite("%s.dot_%s" % [phase, side[0]], "CORE", "OVER_VEHICLE", "fx.tail_led_dot", Vector2(DOT_X * side[1], BAR_Y), Vector2(1.6, 1.6), 1.0, 3, [
			_input_mod("%s.dot_%s.brake" % [phase, side[0]], "brake_active", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.3, 1.0),
			_input_mod("%s.dot_%s.night" % [phase, side[0]], "intensity", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.35, 1.0),
		], fade_in))
	out.append(_sprite(phase + ".road_glow", "DETAIL", "UNDER_VEHICLE", "fx.tail_road_glow", Vector2(0.0, 256.0 + 100.0), Vector2(1.3, 1.6), 1.0, -1, [
		_input_mod(phase + ".road_glow.night", "intensity", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.0, 1.0),
		_input_mod(phase + ".road_glow.brake", "brake_active", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.45, 1.0),
		_preset_mod(phase + ".road_glow.breath", "glow.breath", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", -1.0, 1.0, 0.9, 1.0),
	], fade_in))
	for side in [["l", -1.0], ["r", 1.0]]:
		var scale_y := 2.2
		var tail := _sprite("%s.tail_%s" % [phase, side[0]], "HERO", "UNDER_VEHICLE", "fx.tail_light_streak",
			Vector2(DOT_X * side[1], 250.0 + (64.0 - 8.0) * scale_y), Vector2(1.4, scale_y), 1.0, 0, [
			_input_mod("%s.tail_%s.night" % [phase, side[0]], "intensity", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.0, 1.0),
			_input_mod("%s.tail_%s.speed" % [phase, side[0]], "speed_normalized", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.1, 0.6, 0.2, 1.0),
			_input_mod("%s.tail_%s.len" % [phase, side[0]], "speed_normalized", "TRANSFORM_SCALE_Y", "MULTIPLY", 0.0, 1.0, 0.5, 1.0),
		], fade_in)
		tail["transform"]["modulation_pivot_local"] = [0.0, -56.0]
		out.append(tail)
	return out


func _sprite(id: String, importance: String, plane: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array, fade_in: bool) -> Dictionary:
	if fade_in:
		modulations.append(_preset_mod(id + ".fade", "start.fade", "VISUAL_OPACITY_MULTIPLIER", "MULTIPLY", 0.0, 1.0, 0.0, 1.0))
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": plane, "anchors": ["CENTER"], "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
		"modulations": modulations,
	}


func _input_mod(id: String, input_name: String, target: String, operation: String, in_min: float, in_max: float, out_min: float, out_max: float) -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "RUNTIME_INPUT", "input": input_name},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _preset_mod(id: String, source_id: String, target: String, operation: String, in_min: float, in_max: float, out_min: float, out_max: float) -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": source_id},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("driving.tail_lights -> %s" % ["VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
