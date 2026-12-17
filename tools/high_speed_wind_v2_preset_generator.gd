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
# Cost against v1 (per car, LOOP): layers 7 -> 3, Sprite2D 12 -> 5 (2 sheets + 3 puffs), modulations 32 -> 10,
# START / END layers 2 + 2 -> 0.
const OUT := "res://presets/examples/driving.high_speed_wind.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")


func _init() -> void:
	var preset := {
		"schema_version": 1.0,
		"preset_id": "driving.high_speed_wind",
		"display_name": "High Speed Wind",
		"category": "UTILITY",
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["speed_normalized", "boost_active", "slipstream_draft"],
		"runtime_modulation_sources": [
			{"id": "sheet_l.travel", "type": "LINEAR_PHASE", "frequency_hz": 1.6},
			{"id": "sheet_l.fade", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.6, "phase_degrees": -90.0},
			{"id": "sheet_r.travel", "type": "LINEAR_PHASE", "frequency_hz": 1.75},
			{"id": "sheet_r.fade", "type": "OSCILLATOR", "wave": "SINE", "frequency_hz": 1.75, "phase_degrees": -90.0},
		],
		"phases": {
			"start": {"duration_seconds": 0.05, "layers": []},
			"loop": {"layers": [
				_sheet("loop.sheet_l", "sheet_l", "fx.drive_air_sheet_a", Vector2(-118.0, 70.0), -3.0, Vector2(1.15, 2.3)),
				_sheet("loop.sheet_r", "sheet_r", "fx.drive_air_sheet_b", Vector2(118.0, 70.0), 3.0, Vector2(1.15, 1.9)),
				_puffs(),
			]},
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
		"parameters": {"texture_asset_ref": texture, "opacity": 0.5},
		"modulations": [
			_mod(id + ".travel", "TRANSFORM_OFFSET_Y", _preset(source + ".travel"), 0.0, 1.0, -220.0, 220.0),
			_mod(id + ".fade", "VISUAL_OPACITY_MULTIPLIER", _preset(source + ".fade"), -0.75, 0.35, 0.0, 1.0),
			_mod(id + ".speed", "VISUAL_OPACITY_MULTIPLIER", _input("speed_normalized"), 0.64, 0.92, 0.0, 1.0),
			_mod(id + ".boost", "VISUAL_OPACITY_MULTIPLIER", _input("boost_active"), 0.0, 1.0, 1.0, 1.25),
			_mod(id + ".draft", "VISUAL_OPACITY_MULTIPLIER", _input("slipstream_draft"), 0.5, 1.0, 1.0, 1.5),
			_mod(id + ".draft_length", "TRANSFORM_SCALE_Y", _input("slipstream_draft"), 0.5, 1.0, 1.0, 1.2),
			_mod(id + ".length", "TRANSFORM_SCALE_Y", _input("speed_normalized"), 0.7, 0.96, 0.85, 1.15),
		],
	}


func _puffs() -> Dictionary:
	return {
		"id": "loop.air_puffs", "type": "PARTICLE", "importance": "DETAIL", "blend_mode": "ALPHA",
		"render_plane": "UNDER_VEHICLE", "anchors": ["CENTER"], "enabled": true, "sort_order": 0.0,
		"transform": {"offset": [0.0, 220.0], "rotation_degrees": 0.0, "scale": [0.75, 1.0]},
		"parameters": {
			"emission_mode": "CONTINUOUS", "emission_rate_per_second": 6.0, "max_particles": 3.0,
			"emitter": {"shape": "BOX", "size": [300.0, 60.0]},
			"lifetime_seconds": 0.42, "direction_degrees": 180.0, "spread_degrees": 8.0,
			"speed_min": 360.0, "speed_max": 470.0, "acceleration": [0.0, 0.0],
			"rotation_min_degrees": -6.0, "rotation_max_degrees": 6.0,
			"angular_velocity_min_degrees_per_second": 0.0, "angular_velocity_max_degrees_per_second": 0.0,
			"size_start": 120.0, "size_end": 170.0, "size_multiplier_min": 0.8, "size_multiplier_max": 1.2,
			"alpha_start": 0.34, "alpha_end": 0.0, "color_rgba": [0.92, 0.96, 1.0, 1.0],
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
	print("driving.high_speed_wind -> %s" % ["VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
