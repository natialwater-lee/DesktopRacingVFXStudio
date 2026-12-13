extends SceneTree
# Talent activation impact talent.activation_impact (VFX batch 1, 2026-12-13, 지훈 approved step 1). Run:
#   godot --headless --path <studio> --script res://tools/talent_activation_impact_preset_generator.gd
# One package for every talent: drawn white / grey and coloured by the Game start option tint_rgb (each talent's
# race_ability_defs visual.impact_color). Plays once for 0.5 s around the car; the Game stops it with
# normal_stop_after_seconds, so LOOP and END are empty. No screen shake, no full-screen flash.
# Source px (car canvas 256 x 512; at race size about 11 source px = 1 screen px). t = start.t, 0 -> 1 over the 0.5 s.
#   center flash  CORE  ember sprite x6 over the car (~35 screen px), up in 0.02 s, gone by 0.12 s
#   impact ring   CORE  RING radius 110 -> 605 (10 -> 55 screen px), 0.4 s, alpha 0.9 -> 0
#   hex ring      DETAIL hex sprite scale 0.8 -> 1.6, turns 20 deg, fades by 0.45 s
#   sparks        DETAIL BURST 10 embers outward
#   scan line     DETAIL sweeps from the nose to the tail in 0.3 s
const OUT := "res://presets/examples/talent.activation_impact.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const DURATION := 0.5


func _init() -> void:
	var preset := {
		"schema_version": 1.0,
		"preset_id": "talent.activation_impact",
		"display_name": "Talent Activation Impact",
		"category": "UTILITY",
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["intensity"],
		"runtime_modulation_sources": [
			{"id": "start.t", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / DURATION},
		],
		"phases": {
			"start": {"duration_seconds": DURATION, "layers": _start_layers()},
			"loop": {"layers": []},
			"end": {"duration_seconds": 0.05, "layers": []},
		},
	}
	_write(preset)
	quit(0)


# t of a time in seconds inside START.
func _t(seconds: float) -> float:
	return seconds / DURATION


func _start_layers() -> Array:
	var out: Array = []
	out.append(_sprite("start.flash", "CORE", "OVER_VEHICLE", "fx.talent_impact_ember", Vector2.ZERO, Vector2(6.0, 6.0), 0.75, 0, [
		_t_mod("start.flash.rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, _t(0.02), 0.0, 1.0),
		_t_mod("start.flash.fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.02), _t(0.12), 1.0, 0.0),
		_t_mod("start.flash.grow_x", "TRANSFORM_SCALE_X", 0.0, _t(0.12), 0.6, 1.2),
		_t_mod("start.flash.grow_y", "TRANSFORM_SCALE_Y", 0.0, _t(0.12), 0.6, 1.2),
	]))
	out.append({
		"id": "start.ring", "type": "RING", "importance": "CORE", "blend_mode": "ADDITIVE",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 1.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"radius_start": 110.0, "radius_end": 605.0, "width": 34.0, "duration_seconds": 0.4,
			"alpha_start": 0.9, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0], "repeat_interval_seconds": 0.0},
	})
	out.append(_sprite("start.hex", "DETAIL", "UNDER_VEHICLE", "fx.talent_impact_hex_ring", Vector2.ZERO, Vector2(1.0, 1.0), 1.0, 2, [
		_t_mod("start.hex.grow_x", "TRANSFORM_SCALE_X", 0.0, _t(0.45), 0.8, 1.6),
		_t_mod("start.hex.grow_y", "TRANSFORM_SCALE_Y", 0.0, _t(0.45), 0.8, 1.6),
		_t_mod("start.hex.turn", "TRANSFORM_ROTATION_DEGREES", 0.0, 1.0, 0.0, 20.0, "ADD"),
		_t_mod("start.hex.rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, _t(0.05), 0.0, 1.0),
		_t_mod("start.hex.fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.15), _t(0.45), 1.0, 0.0),
	]))
	out.append({
		"id": "start.sparks", "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ADDITIVE",
		"render_plane": "OVER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 3.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": 10, "emitter": {"shape": "CIRCLE", "radius": 90.0},
			"sprite_asset_ref": "fx.talent_impact_ember", "lifetime_seconds": 0.4, "direction_degrees": 0.0,
			"spread_degrees": 360.0, "speed_min": 500.0, "speed_max": 900.0, "acceleration": [0.0, 0.0],
			"size_start": 130.0, "size_end": 40.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 0.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
	})
	out.append(_sprite("start.scan", "DETAIL", "OVER_VEHICLE", "fx.talent_impact_scan_line", Vector2(0.0, -300.0), Vector2(0.62, 1.0), 0.8, 4, [
		_t_mod("start.scan.sweep", "TRANSFORM_OFFSET_Y", _t(0.03), _t(0.33), 0.0, 600.0, "ADD"),
		_t_mod("start.scan.rise", "VISUAL_OPACITY_MULTIPLIER", _t(0.03), _t(0.08), 0.0, 1.0),
		_t_mod("start.scan.fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.25), _t(0.33), 1.0, 0.0),
	]))
	return out


func _sprite(id: String, importance: String, plane: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, modulations: Array) -> Dictionary:
	return {
		"id": id, "type": "TEXTURED_SPRITE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": plane, "anchors": ["CENTER"], "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
		"modulations": modulations,
	}


func _t_mod(id: String, target: String, in_min: float, in_max: float, out_min: float, out_max: float, operation := "MULTIPLY") -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": "start.t"},
		"mapping": {"type": "LINEAR_RANGE", "input_min": in_min, "input_max": in_max, "output_min": out_min, "output_max": out_max}}


func _write(preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("talent.activation_impact -> %s" % ["VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
