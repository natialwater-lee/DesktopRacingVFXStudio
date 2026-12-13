extends SceneTree
# LED tail lights driving.tail_lights (VFX batch 1; reworked 2026-12-14 by 지훈's review). Run:
#   godot --headless --path <studio> --script res://tools/tail_lights_preset_generator.gd
# Always-on tail lights for every car, the same on NPC and player cars. The Game starts the effect only at night, in rain
# or in snow (clear daytime costs nothing) and stops it when the weather clears in daytime. No brake light, no input.
# Source px (car canvas 256 x 512, +Y = rear bumper at y 256; at race size about 11 source px = 1 screen px).
#   LED x2 (CORE, over the car): fx.tail_led_short (a third of the old bar, both rounded ends) near each rear corner,
#     drawn 2.2x tall so the LED reads at race size.
#   end dots x2 (CORE, over the car): point light at the outer end of each LED.
#   red road glow (DETAIL, under the car): faint, about the car width.
# Only START (0.15 s) has modulation (fade in); LOOP and END are plain sprites, so a running tail light costs only its
# sprite nodes.
const OUT := "res://presets/examples/driving.tail_lights.vfx.json"
const VfxPresetPipelineModel := preload("res://src/app/vfx_preset_pipeline.gd")
const LED_Y := 240.0
const LED_X := 66.0
const DOT_X := 98.0


func _init() -> void:
	var preset := {
		"schema_version": 1.0,
		"preset_id": "driving.tail_lights",
		"display_name": "LED Tail Lights",
		"category": "UTILITY",
		"lifecycle": {"mode": "START_LOOP_END"},
		"default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["intensity"],
		"runtime_modulation_sources": [
			{"id": "start.fade", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / 0.15},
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
	for side in [["l", -1.0], ["r", 1.0]]:
		out.append(_sprite("%s.led_%s" % [phase, side[0]], "CORE", "OVER_VEHICLE", "fx.tail_led_short",
			Vector2(LED_X * side[1], LED_Y), Vector2(1.0, 2.2), 0.7, 2, fade_in))
	for side in [["l", -1.0], ["r", 1.0]]:
		out.append(_sprite("%s.dot_%s" % [phase, side[0]], "CORE", "OVER_VEHICLE", "fx.tail_led_dot",
			Vector2(DOT_X * side[1], LED_Y), Vector2(1.4, 1.4), 0.6, 3, fade_in))
	out.append(_sprite(phase + ".road_glow", "DETAIL", "UNDER_VEHICLE", "fx.tail_road_glow",
		Vector2(0.0, 356.0), Vector2(1.3, 1.6), 0.7, -1, fade_in))
	return out


func _sprite(id: String, importance: String, plane: String, texture: String, offset: Vector2, scale: Vector2, opacity: float, sort_order: int, fade_in: bool) -> Dictionary:
	var layer := {
		"id": id, "type": "TEXTURED_SPRITE", "importance": importance, "blend_mode": "ADDITIVE",
		"render_plane": plane, "anchors": ["CENTER"], "enabled": true, "sort_order": float(sort_order),
		"transform": {"offset": [offset.x, offset.y], "rotation_degrees": 0.0, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity},
	}
	if fade_in:
		layer["modulations"] = [{"id": id + ".fade", "target": "VISUAL_OPACITY_MULTIPLIER", "operation": "MULTIPLY",
			"source": {"type": "PRESET_SOURCE", "source_id": "start.fade"},
			"mapping": {"type": "LINEAR_RANGE", "input_min": 0.0, "input_max": 1.0, "output_min": 0.0, "output_max": 1.0}}]
	return layer


func _write(preset: Dictionary) -> void:
	var result: VfxResult = VfxPresetPipelineModel.new().build_document_from_value(preset)
	print("driving.tail_lights -> %s" % ["VALID" if result.success else "INVALID"])
	for issue in result.issues:
		print("  ", issue.code, " ", issue.message, " ", issue.json_pointer)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(preset, "  ", true) + "\n")
	file.close()
