extends SceneTree
# Talent activation impact (VFX batch 4-A, 2026-12-15; draft E4 chosen by Jihoon: large, 0.8 s). Run:
#   godot --headless --path <studio> --script res://tools/talent_activation_impact_preset_generator.gd   (art: tools/talent_spark_prep.gd)
# A star flashes at the driver's seat, light runs from there along the car outline to the nose and the tail, the outline glows
# for a moment. No slanted blades, ring or hex (the old look read as a shield). START only. White art: the Game tints it per
# talent (tint_rgb) except start.star_core (untinted_layer_ids), so the middle of the star stays white on red talents too.
# Source px: 11 = 1 screen px, front -Y.
const OUT := "res://presets/examples/talent.activation_impact.vfx.json"
const PREP := preload("res://tools/talent_spark_prep.gd")
const PERIOD := 1.0 # LINEAR_PHASE period (longer than START, so it never wraps)
const FLASH := 0.15 # seconds: star, then the light running out, then the outline afterglow
const SWEEP := 0.45
const GLOW := 0.2
const STAR_SCALE := 3.0 # its visible cross is about two car widths
const CORE_SCALE := 1.8


func _init() -> void:
	var layers := _look(FLASH, SWEEP, GLOW)
	var preset := {"schema_version": 1.0, "preset_id": "talent.activation_impact", "display_name": "Talent Activation Impact",
		"category": "UTILITY", "lifecycle": {"mode": "START_LOOP_END"}, "default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["intensity"],
		"runtime_modulation_sources": [{"id": "start.t", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / PERIOD}],
		"phases": {"start": {"duration_seconds": FLASH + SWEEP + GLOW, "layers": layers}, "loop": {"layers": []},
			"end": {"duration_seconds": 0.05, "layers": []}}}
	var result: VfxResult = preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(preset)
	print("talent.activation_impact layers=%d -> %s" % [layers.size(), "VALID" if result.success else "INVALID"])
	for issue in result.issues: print("  ", issue.code, " ", issue.message)
	FileAccess.open(OUT, FileAccess.WRITE).store_string(JSON.stringify(preset, "  ", true) + "\n")
	quit(0 if result.success else 1)


# --- look

func _look(flash: float, sweep: float, glow: float) -> Array:
	var seat := Vector2(0.0, PREP.SEAT_Y)
	var total := flash + sweep + glow
	var start := flash * 0.6 # the light leaves while the star is still bright
	var last := flash + sweep
	var out: Array = []
	for part in [["", STAR_SCALE], ["_core", CORE_SCALE]]:
		var id: String = "start.star" + part[0]
		out.append(_sprite(id, "fx.talent_spark_star", seat, Vector2.ONE * part[1], 1.0, 8, [
			_op(id + ".in", 0.0, 0.03, 0.0, 1.0), _op(id + ".out", flash, flash + sweep * 0.35, 1.0, 0.0),
			_tm(id + ".gx", "TRANSFORM_SCALE_X", 0.0, flash * 0.6, 0.35, 1.0), _tm(id + ".gy", "TRANSFORM_SCALE_Y", 0.0, flash * 0.6, 0.35, 1.0),
			_tm(id + ".sx", "TRANSFORM_SCALE_X", flash, flash + sweep * 0.35, 1.0, 0.4)]))
	# light over the body, one band to the nose and one to the tail
	for way in [["front", -1.0, PREP.HALF.y + PREP.SEAT_Y, 0.0], ["rear", 1.0, PREP.HALF.y - PREP.SEAT_Y, 180.0]]:
		var id: String = "start.bar_" + way[0]
		out.append(_sprite(id, "fx.talent_spark_bar", seat, Vector2(1.75, 2.6), 0.8, 6, [
			_op(id + ".in", start, start + 0.05, 0.0, 1.0), _op(id + ".out", last - 0.06, last + 0.02, 1.0, 0.0),
			_tm(id + ".run", "TRANSFORM_OFFSET_Y", start, last, 0.0, way[1] * way[2], "ADD")], way[3]))
	# outline: four steps from the seat outwards, each flares as the light passes, then stays dimmer until the end
	for i in 4:
		var id := "start.sweep_%d" % (i + 1)
		var at := lerpf(start, last - 0.05, i / 3.0)
		out.append(_sprite(id, "fx.talent_spark_sweep_%d" % (i + 1), Vector2.ZERO, Vector2.ONE * PREP.SCALE, 1.0, 7, [
			_op(id + ".in", at - 0.03, at + 0.04, 0.0, 1.0), _op(id + ".dim", at + 0.07, at + 0.07 + sweep * 0.5, 1.0, 0.5),
			_op(id + ".out", total - glow * 0.8, total, 1.0, 0.0)]))
	return out


func _op(id: String, from: float, until: float, a: float, b: float) -> Dictionary:
	return _tm(id, "VISUAL_OPACITY_MULTIPLIER", from, until, a, b)


func _tm(id: String, target: String, from: float, until: float, a: float, b: float, operation := "MULTIPLY") -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": "start.t"},
		"mapping": {"type": "LINEAR_RANGE", "input_min": from / PERIOD, "input_max": until / PERIOD, "output_min": a, "output_max": b}}


func _sprite(id: String, texture: String, at: Vector2, scale: Vector2, opacity: float, order: int, mods: Array, rotation := 0.0) -> Dictionary:
	return {"id": id, "type": "TEXTURED_SPRITE", "importance": "CORE", "blend_mode": "ADDITIVE", "render_plane": "OVER_VEHICLE", "anchors": ["CENTER"],
		"enabled": true, "sort_order": float(order), "transform": {"offset": [at.x, at.y], "rotation_degrees": rotation, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity}, "modulations": mods}
