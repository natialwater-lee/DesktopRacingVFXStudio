extends SceneTree
# Talent activation impact, batch 4-A drafts (2026-12-15, stage 0: four looks to pick from; none is final). Run:
#   godot --headless --path <studio> --script res://tools/talent_spark_variants_generator.gd -- A|B|C|D
# Writes presets/examples/talent.activation_impact.vfx.json (the Game id, so a draft can stand in for the current package).
# A glint star at the nose / B light blades slashing across the car / C a spark running round the outline / D = B + a small star.
# No ring, no hex, no aura round the car (the old look read as a shield). All of it is over in ~0.4 s, in START only:
# the talent's own START shows after it. White art, tinted per talent by the Game. Source px: 11 = 1 screen px, front -Y.
const OUT := "res://presets/examples/talent.activation_impact.vfx.json"
const START_SECONDS := 0.42
const PERIOD := 0.5 # LINEAR_PHASE period (longer than START, so it never wraps)


func _init() -> void:
	var variant: String = (OS.get_cmdline_user_args() + PackedStringArray(["D"]))[0]
	var layers: Array = {"A": _star_look, "B": _blades, "C": _outline_run, "D": _mixed}[variant].call()
	var preset := {"schema_version": 1.0, "preset_id": "talent.activation_impact", "display_name": "Talent Activation Impact",
		"category": "UTILITY", "lifecycle": {"mode": "START_LOOP_END"}, "default_space_mode": "VEHICLE_LOCAL",
		"runtime_inputs": ["intensity"],
		"runtime_modulation_sources": [{"id": "start.t", "type": "LINEAR_PHASE", "frequency_hz": 1.0 / PERIOD}],
		"phases": {"start": {"duration_seconds": START_SECONDS, "layers": layers}, "loop": {"layers": []},
			"end": {"duration_seconds": 0.05, "layers": []}}}
	var result: VfxResult = preload("res://src/app/vfx_preset_pipeline.gd").new().build_document_from_value(preset)
	print("talent.activation_impact %s layers=%d -> %s" % [variant, layers.size(), "VALID" if result.success else "INVALID"])
	for issue in result.issues: print("  ", issue.code, " ", issue.message)
	FileAccess.open(OUT, FileAccess.WRITE).store_string(JSON.stringify(preset, "  ", true) + "\n")
	quit(0 if result.success else 1)


# --- looks

func _star_look() -> Array:
	return _star("start.star", Vector2(48.0, -190.0), 4.2, 0.0) + [_glow("start.afterglow", Vector2(20.0, -120.0), 2.4, 0.10, 0.42)]


func _blades() -> Array:
	var out: Array = []
	# [rear-left start x, y, length scale, width scale, delay, opacity]
	for b in [[-130.0, 190.0, 1.6, 5.2, 0.0, 1.0], [30.0, 300.0, 1.2, 3.6, 0.05, 1.0], [-280.0, 110.0, 1.1, 3.4, 0.09, 1.0]]:
		for core in [false, true]: # coloured blade + a thin copy that turns its middle white
			out.append(_blade("start.blade_%d" % out.size(), Vector2(b[0], b[1]), b[2] * (0.85 if core else 1.0), b[3] * (0.45 if core else 1.0), b[4], b[5]))
	out.append(_glow("start.afterglow", Vector2(0.0, -20.0), 2.3, 0.08, 0.38))
	return out


func _outline_run() -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		for i in 3: # head + two fading copies behind it
			out.append(_runner("start.run_%s%d" % ["l" if side < 0.0 else "r", i], side, 0.03 * i, [1.0, 0.8, 0.5][i]))
	out.append(_sprite("start.outline", "UNDER_VEHICLE", "fx.talent_spark_outline", Vector2.ZERO, Vector2(1.6, 1.8), 0.0, 1.0, 1, [
		_op("start.outline.rise", 0.05, 0.26, 0.0, 1.0), _op("start.outline.fall", 0.29, 0.41, 1.0, 0.0)]))
	out += _star("start.star", Vector2(0.0, -225.0), 3.0, 0.22)
	return out


func _mixed() -> Array:
	var out := _blades()
	out.pop_back()
	out += _star("start.star", Vector2(62.0, -180.0), 3.3, 0.15)
	out.append(_glow("start.afterglow", Vector2(20.0, -80.0), 2.2, 0.10, 0.40))
	return out


# --- parts

# Glint: snaps open in 0.03 s, holds, closes thin; a second smaller copy makes the core white under a strong tint.
func _star(id: String, at: Vector2, size: float, delay: float) -> Array:
	var out: Array = []
	for part in [["", 1.0, 1.0], ["_core", 0.55, 1.0]]:
		var lid: String = id + part[0]
		out.append(_sprite(lid, "OVER_VEHICLE", "fx.talent_spark_star", at, Vector2.ONE * size * part[1], 0.0, part[2], 8, [
			_op(lid + ".in", delay, delay + 0.03, 0.0, 1.0), _op(lid + ".out", delay + 0.11, delay + 0.2, 1.0, 0.0),
			_tm(lid + ".gx", "TRANSFORM_SCALE_X", delay, delay + 0.05, 0.4, 1.0), _tm(lid + ".gy", "TRANSFORM_SCALE_Y", delay, delay + 0.05, 0.4, 1.0),
			_tm(lid + ".sx", "TRANSFORM_SCALE_X", delay + 0.1, delay + 0.2, 1.0, 0.45),
			_tm(lid + ".turn", "TRANSFORM_ROTATION_DEGREES", delay, delay + 0.2, -8.0, 14.0, "ADD")]))
	return out


# Light blade: 34 deg off the travel direction, shoots forward-right across the car and thins out.
func _blade(id: String, from: Vector2, length: float, width: float, delay: float, opacity: float) -> Dictionary:
	var travel := Vector2(0.0, -470.0).rotated(deg_to_rad(34.0))
	return _sprite(id, "OVER_VEHICLE", "fx.talent_spark_blade", from, Vector2(width, length), 34.0, opacity, 6, [
		_op(id + ".in", delay, delay + 0.03, 0.0, 1.0), _op(id + ".out", delay + 0.18, delay + 0.31, 1.0, 0.0),
		_tm(id + ".mx", "TRANSFORM_OFFSET_X", delay, delay + 0.24, 0.0, travel.x, "ADD"), _tm(id + ".my", "TRANSFORM_OFFSET_Y", delay, delay + 0.24, 0.0, travel.y, "ADD"),
		_tm(id + ".thin", "TRANSFORM_SCALE_X", delay + 0.12, delay + 0.31, 1.0, 0.3)])


# Runs tail -> flank -> nose on one side in 0.27 s; both sides meet at the nose.
func _runner(id: String, side: float, delay: float, opacity: float) -> Dictionary:
	var points := [Vector2(0.0, 255.0), Vector2(120.0 * side, 180.0), Vector2(120.0 * side, -150.0), Vector2(0.0, -245.0)]
	var times := [0.0, 0.06, 0.20, 0.27]
	var mods := [_op(id + ".in", delay, delay + 0.02, 0.0, 1.0), _op(id + ".out", delay + 0.25, delay + 0.29, 1.0, 0.0)]
	var turn := [55.0 * side, 0.0, -50.0 * side]
	for i in 3:
		var step: Vector2 = points[i + 1] - points[i]
		if step.x != 0.0: mods.append(_tm("%s.x%d" % [id, i], "TRANSFORM_OFFSET_X", delay + times[i], delay + times[i + 1], 0.0, step.x, "ADD"))
		mods.append(_tm("%s.y%d" % [id, i], "TRANSFORM_OFFSET_Y", delay + times[i], delay + times[i + 1], 0.0, step.y, "ADD"))
		if i > 0: mods.append(_tm("%s.r%d" % [id, i], "TRANSFORM_ROTATION_DEGREES", delay + times[i] - 0.015, delay + times[i] + 0.015, 0.0, turn[i] - turn[i - 1], "ADD"))
	return _sprite(id, "OVER_VEHICLE", "fx.talent_spark_comet", points[0], Vector2(7.5, 1.15), turn[0], opacity, 6, mods)


# Talent-coloured light left on the car and the road for a moment (no edge, no ring).
func _glow(id: String, at: Vector2, size: float, from: float, until: float) -> Dictionary:
	return _sprite(id, "UNDER_VEHICLE", "fx.talent_impact_aura", at, Vector2.ONE * size, 0.0, 0.75, 0, [
		_op(id + ".in", from - 0.05, from + 0.03, 0.0, 1.0), _op(id + ".out", from + 0.06, until, 1.0, 0.0)])


func _op(id: String, from: float, until: float, a: float, b: float) -> Dictionary:
	return _tm(id, "VISUAL_OPACITY_MULTIPLIER", from, until, a, b)


func _tm(id: String, target: String, from: float, until: float, a: float, b: float, operation := "MULTIPLY") -> Dictionary:
	return {"id": id, "target": target, "operation": operation, "source": {"type": "PRESET_SOURCE", "source_id": "start.t"},
		"mapping": {"type": "LINEAR_RANGE", "input_min": from / PERIOD, "input_max": until / PERIOD, "output_min": a, "output_max": b}}


func _sprite(id: String, plane: String, texture: String, at: Vector2, scale: Vector2, rotation: float, opacity: float, order: int, mods: Array) -> Dictionary:
	return {"id": id, "type": "TEXTURED_SPRITE", "importance": "CORE", "blend_mode": "ADDITIVE", "render_plane": plane, "anchors": ["CENTER"],
		"enabled": true, "sort_order": float(order), "transform": {"offset": [at.x, at.y], "rotation_degrees": rotation, "scale": [scale.x, scale.y]},
		"parameters": {"texture_asset_ref": texture, "opacity": opacity}, "modulations": mods}
