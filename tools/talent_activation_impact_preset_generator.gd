extends SceneTree
# Talent activation impact talent.activation_impact (VFX batch 1; redesigned 2026-12-14 by 지훈's review: the 0.5 s
# version was too quick and small to read). Run:
#   godot --headless --path <studio> --script res://tools/talent_activation_impact_preset_generator.gd
# One package for every talent: drawn white / grey and coloured by the Game start option tint_rgb (each talent's
# race_ability_defs visual.impact_color). The same on every car. Plays once for 1.0 s around the car: peak at 0.12 s,
# held to 0.5 s, gone at 1.0 s. The Game stops it with normal_stop_after_seconds 1.0, so END is empty.
# No screen shake, no full-screen flash; every pulse is under 8 Hz (the aura double pulse is about 2.6 Hz).
# Source px (car canvas 256 x 512; at race size about 11 source px = 1 screen px). t = start.t, 0 -> 1 over 1.0 s
# (LINEAR_PHASE runs on effect time, so LOOP layers keep the same curve as START).
#   aura          CORE  soft talent-coloured light wrapping the whole car (fx.talent_impact_aura, radius ~307 = 0.6 car
#                       lengths), opacity 0 -> 1 (0.12 s) -> 0.4 (0.3 s) -> 1 (0.5 s) -> 0 (1.0 s). This shows which car fired.
#   center flash  CORE  ember sprite x6 over the car, up in 0.02 s, gone by 0.12 s
#   impact rings  CORE  RING width 33 (3 screen px), radius 110 -> 440 (10 -> 40 screen px) in 0.45 s, two of them 0.15 s
#                       apart (repeat 0.15 s inside the 0.2 s START: one at 0 s, one at 0.15 s)
#   hex disc      DETAIL fx.talent_impact_hex_disc (thick lines ~2 screen px, cells ~9 screen px) filling the rings,
#                       radius 150 -> 400, turns 15 deg, gone by 0.6 s
#   sparks        DETAIL BURST 10 embers outward
#   scan line     DETAIL sweeps from the nose to the tail between 0.03 and 0.33 s
# START (0.2 s) holds the one-shot layers (flash, rings, sparks) plus the sprites that run the whole second (aura, hex,
# scan); LOOP repeats those sprites with the same curves so they carry on after START hands over.
const OUT := "res://presets/examples/talent.activation_impact.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const DURATION := 1.0
const START_SECONDS := 0.2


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
			"start": {"duration_seconds": START_SECONDS, "layers": _start_layers()},
			"loop": {"layers": _lasting_layers("loop")},
			"end": {"duration_seconds": 0.05, "layers": []},
		},
	}
	_write(preset)
	quit(0)


# t of a time in seconds.
func _t(seconds: float) -> float:
	return seconds / DURATION


func _start_layers() -> Array:
	var out: Array = _lasting_layers("start")
	out.append(_sprite("start.flash", "CORE", "OVER_VEHICLE", "fx.talent_impact_ember", Vector2.ZERO, Vector2(6.0, 6.0), 0.75, 5, [
		_t_mod("start.flash.rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, _t(0.02), 0.0, 1.0),
		_t_mod("start.flash.fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.02), _t(0.12), 1.0, 0.0),
		_t_mod("start.flash.grow_x", "TRANSFORM_SCALE_X", 0.0, _t(0.12), 0.6, 1.2),
		_t_mod("start.flash.grow_y", "TRANSFORM_SCALE_Y", 0.0, _t(0.12), 0.6, 1.2),
	]))
	out.append({
		"id": "start.ring", "type": "RING", "importance": "CORE", "blend_mode": "ADDITIVE",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 2.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"radius_start": 110.0, "radius_end": 440.0, "width": 33.0, "duration_seconds": 0.45,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0], "repeat_interval_seconds": 0.15},
	})
	out.append({
		"id": "start.sparks", "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ADDITIVE",
		"render_plane": "OVER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 4.0,
		"transform": {"offset": [0.0, 0.0], "rotation_degrees": 0.0, "scale": [1.0, 1.0]},
		"parameters": {"emission_mode": "BURST", "burst_count": 10, "emitter": {"shape": "CIRCLE", "radius": 90.0},
			"sprite_asset_ref": "fx.talent_impact_ember", "lifetime_seconds": 0.4, "direction_degrees": 0.0,
			"spread_degrees": 360.0, "speed_min": 500.0, "speed_max": 900.0, "acceleration": [0.0, 0.0],
			"size_start": 130.0, "size_end": 40.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
			"alpha_start": 1.0, "alpha_end": 0.0, "color_rgba": [1.0, 1.0, 1.0, 1.0],
			"rotation_min_degrees": 0.0, "rotation_max_degrees": 0.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0},
	})
	return out


# Sprites that run the whole second; the same curves in START and LOOP (effect time).
func _lasting_layers(phase: String) -> Array:
	var out: Array = []
	var aura := phase + ".aura"
	out.append(_sprite(aura, "CORE", "UNDER_VEHICLE", "fx.talent_impact_aura", Vector2.ZERO, Vector2(2.4, 2.4), 1.0, 0, [
		_t_mod(aura + ".rise", "VISUAL_OPACITY_MULTIPLIER", 0.0, _t(0.12), 0.0, 1.0),
		_t_mod(aura + ".dip", "VISUAL_OPACITY_MULTIPLIER", _t(0.12), _t(0.3), 1.0, 0.4),
		_t_mod(aura + ".pulse", "VISUAL_OPACITY_MULTIPLIER", _t(0.3), _t(0.5), 1.0, 2.5),
		_t_mod(aura + ".fade", "VISUAL_OPACITY_MULTIPLIER", _t(0.5), _t(1.0), 1.0, 0.0),
	]))
	var hex := phase + ".hex"
	out.append(_sprite(hex, "DETAIL", "UNDER_VEHICLE", "fx.talent_impact_hex_disc", Vector2.ZERO, Vector2(1.56, 1.56), 0.7, 1, [
		_t_mod(hex + ".grow_x", "TRANSFORM_SCALE_X", _t(0.03), _t(0.45), 0.375, 1.0),
		_t_mod(hex + ".grow_y", "TRANSFORM_SCALE_Y", _t(0.03), _t(0.45), 0.375, 1.0),
		_t_mod(hex + ".turn", "TRANSFORM_ROTATION_DEGREES", 0.0, _t(0.6), 0.0, 15.0, "ADD"),
		_t_mod(hex + ".rise", "VISUAL_OPACITY_MULTIPLIER", _t(0.03), _t(0.1), 0.0, 1.0),
		_t_mod(hex + ".fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.35), _t(0.6), 1.0, 0.0),
	]))
	var scan := phase + ".scan"
	out.append(_sprite(scan, "DETAIL", "OVER_VEHICLE", "fx.talent_impact_scan_line", Vector2(0.0, -300.0), Vector2(0.62, 1.0), 0.8, 6, [
		_t_mod(scan + ".sweep", "TRANSFORM_OFFSET_Y", _t(0.03), _t(0.33), 0.0, 600.0, "ADD"),
		_t_mod(scan + ".rise", "VISUAL_OPACITY_MULTIPLIER", _t(0.03), _t(0.08), 0.0, 1.0),
		_t_mod(scan + ".fall", "VISUAL_OPACITY_MULTIPLIER", _t(0.25), _t(0.33), 1.0, 0.0),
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
